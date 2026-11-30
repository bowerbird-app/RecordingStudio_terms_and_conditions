# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class TermsAdminHtmlRolesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @previous_actor = Current.actor
    @admin = User.create!(
      email: "html-admin-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @editor = User.create!(
      email: "html-edit-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @viewer = User.create!(
      email: "html-view-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @admin
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root, actor: recording_write_actor)
    ensure_held_admin_on!(@admin_recording, held_access_admin)
    grant!(@admin_recording, @admin, :admin, held_access_admin)
    grant!(@admin_recording, @editor, :edit, held_access_admin)
    grant!(@admin_recording, @viewer, :view, held_access_admin)
    seed_document!
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "view and edit are refused on draft reads, writes, and release. admin is allowed" do
    routes = recording_studio_terms_and_conditions
    read_requests(routes).each { |request| assert_html_role_matrix(request) }
    write_names.each { |name| assert_html_role_matrix(write_request(routes, name), mutate: true) }

    [ @viewer, @editor ].each do |actor|
      become(actor)
      get "/admin/screens/recording_studio_terms"
      assert_response :success, response.body
      get routes.admin_terms_path
      assert_redirected_to "/admin/screens/recording_studio_terms"
      get routes.admin_term_users_path(@recording)
      assert_html_role_refusal
    end
  end

  test "a user with no access is refused with the role message" do
    stranger = User.create!(
      email: "html-none-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    routes = recording_studio_terms_and_conditions
    sign_in stranger

    get routes.admin_terms_path
    assert_html_role_refusal
    get routes.admin_term_path(@recording)
    assert_html_role_refusal
    get routes.admin_term_users_path(@recording)
    assert_html_role_refusal
    get "/admin/screens/recording_studio_terms"
    assert_response :forbidden, response.body
  end

  test "people page, who-agreed show, and edit GET refuse view and edit" do
    routes = recording_studio_terms_and_conditions
    become(@admin)
    publish_terms!(@recording, slug: "booth-agreed-#{SecureRandom.hex(4)}", actor: @admin)
    @recording.reload
    RecordingStudioTermsAndConditions.accept!(@viewer, @recording, { "source" => "clickwrap" })

    [ @viewer, @editor ].each do |actor|
      become(actor)
      get "/admin/screens/recording_studio_terms_acceptances"
      assert_response :success, response.body
      get RecordingStudioTermsAndConditions.admin_person_path("User", @viewer.id)
      assert_html_role_refusal
      get routes.admin_term_users_path(@recording)
      assert_html_role_refusal
      get routes.admin_term_user_path(@recording, @recording.recordable_id)
      assert_html_role_refusal
      get routes.edit_admin_term_path(@recording)
      assert_html_role_refusal
    end

    become(@admin)
    get "/admin/screens/recording_studio_terms_acceptances"
    assert_response :success, response.body
    get RecordingStudioTermsAndConditions.admin_person_path("User", @viewer.id)
    assert_response :success, response.body
    get routes.admin_term_users_path(@recording)
    assert_response :success, response.body
    get routes.admin_term_user_path(@recording, @recording.recordable_id)
    assert_response :success, response.body
    get routes.edit_admin_term_path(@recording)
    assert_redirected_to routes.admin_term_path(@recording)
  end

  test "an admin switched to another workspace is refused on draft screens" do
    workspace = Workspace.create!(name: "Other #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    ensure_held_admin_on!(other_root, held_access_admin)
    grant!(other_root, @admin, :admin, held_access_admin)
    routes = recording_studio_terms_and_conditions

    sign_in @admin
    switch_to_workspace(workspace)
    get routes.admin_term_path(@recording)
    assert_html_role_refusal
    get routes.edit_admin_term_path(@recording)
    assert_html_role_refusal
    post routes.release_admin_term_path(@recording)
    assert_html_role_refusal
  end

  test "admin HTML keeps rename, unchanged, and empty-section refusals" do
    routes = recording_studio_terms_and_conditions
    become(@admin)

    patch routes.admin_term_path(@recording), params: { terms: { title: "Renamed" } }
    assert_redirected_to routes.admin_term_path(@recording)
    follow_redirect!
    assert_includes response.body, "Edit a section or a clause, then release."

    post routes.release_admin_term_path(@recording)
    post routes.release_admin_term_path(@recording)
    assert_redirected_to routes.admin_term_path(@recording)
    follow_redirect!
    assert_includes response.body, "No changes to release"

    post routes.admin_term_sections_path(@recording), params: { section: { heading: "Gear" } }
    assert_response :redirect
    post routes.release_admin_term_path(@recording)
    assert_redirected_to routes.admin_term_path(@recording)
    follow_redirect!
    assert_includes response.body, "These sections have no clauses: Gear"
    headings = RecordingStudioTermsAndConditions::Outline.sections(@recording.reload).map(&:heading)
    assert_includes headings, "Gear"
  end

  test "listing and released public pages stay open without staff admin" do
    become(@admin)
    publish_terms!(@recording, slug: "booth-rules-#{SecureRandom.hex(4)}", actor: @admin)
    @recording.reload
    publishable = @recording.publishable_child_recording
    slug = publishable.recordable.slug

    sign_out @admin
    get "/terms/#{publishable.id}/#{slug}"
    assert_response :success, response.body
    assert_includes response.body, "Booth rules"
  end

  private

  def assert_html_role_matrix(request, mutate: false)
    [ @viewer, @editor ].each do |actor|
      become(actor)
      send_request(request)
      assert_html_role_refusal
    end

    become(@admin)
    send_request(request)
    assert_admin_allowed(request)
    seed_document! if mutate
  end

  def assert_html_role_refusal
    assert_response :forbidden, response.body
    assert_equal RecordingStudioTermsAndConditions::Copy.t("errors.not_allowed"), response.body
  end

  def assert_admin_allowed(request)
    if request[:success] == :redirect
      assert_response :redirect, response.body
    else
      assert_response :success, response.body
    end
  end

  def send_request(request)
    kwargs = { params: request[:params] }
    kwargs[:as] = request[:as] if request[:as]
    if kwargs[:params]
      send(request[:verb], request[:path], **kwargs)
    else
      send(request[:verb], request[:path])
    end
  end

  def become(actor)
    sign_in actor
    switch_to_workspace(@admin_root)
  end

  def read_requests(routes)
    [
      { verb: :get, path: routes.admin_term_path(@recording) },
      { verb: :get, path: routes.edit_admin_term_path(@recording), success: :redirect },
      { verb: :get, path: routes.admin_term_sections_path(@recording) },
      { verb: :get, path: routes.admin_term_section_path(@recording, @section) },
      { verb: :get, path: routes.admin_term_clause_path(@recording, @clause) },
      { verb: :get, path: routes.changes_admin_term_path(@recording) },
      { verb: :get, path: routes.preview_admin_term_path(@recording) },
      { verb: :get, path: routes.text_admin_term_path(@recording) },
      { verb: :get, path: routes.text_admin_term_path(@recording, version: "next") },
      { verb: :get, path: routes.new_admin_term_path },
      { verb: :get, path: routes.new_admin_term_section_path(@recording) },
      { verb: :get, path: routes.edit_admin_term_section_path(@recording, @section) },
      { verb: :get, path: routes.new_admin_term_section_clause_path(@recording, @section) },
      { verb: :get, path: routes.edit_admin_term_clause_path(@recording, @clause) }
    ]
  end

  def write_names
    %i[
      create update add_section edit_section move_section remove_section
      add_clause edit_clause move_clause remove_clause release
    ]
  end

  def write_request(routes, name)
    kind = RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    case name
    when :create
      { verb: :post, path: routes.admin_terms_path,
        params: { terms: { title: "Nope", kind: kind, body: "No." } }, success: :redirect }
    when :update
      { verb: :patch, path: routes.admin_term_path(@recording),
        params: { terms: { title: "Renamed" } }, success: :redirect }
    when :add_section
      { verb: :post, path: routes.admin_term_sections_path(@recording),
        params: { section: { heading: "Temp" } }, success: :redirect }
    when :edit_section
      { verb: :patch, path: routes.admin_term_section_path(@recording, @section),
        params: { section: { heading: "House rules" } }, success: :redirect }
    when :move_section
      { verb: :patch, path: routes.admin_term_section_order_path(@recording),
        params: { moving_recording_id: @extra_section.id, target_position: 1 }, as: :json }
    when :remove_section
      { verb: :delete, path: routes.admin_term_section_path(@recording, @extra_section), success: :redirect }
    when :add_clause
      { verb: :post, path: routes.admin_term_section_clauses_path(@recording, @section),
        params: { clause: { body: "A spare line." } }, success: :redirect }
    when :edit_clause
      { verb: :patch, path: routes.admin_term_clause_path(@recording, @clause),
        params: { clause: { body: "Be kind." } }, success: :redirect }
    when :move_clause
      { verb: :patch, path: routes.admin_term_section_clause_order_path(@recording, @extra_section),
        params: { moving_recording_id: @extra_clause.id, target_position: 1 }, as: :json }
    when :remove_clause
      { verb: :delete, path: routes.admin_term_clause_path(@recording, @extra_clause), success: :redirect }
    when :release
      { verb: :post, path: routes.release_admin_term_path(@recording), success: :redirect }
    end
  end

  def seed_document!
    Current.actor = @admin
    [
      RecordingStudioTermsAndConditions::Terms::DEFAULT_KIND,
      RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    ].each do |kind|
      RecordingStudioTermsAndConditions::KindPresence.recordings_for(kind: kind).each do |recording|
        recording.update_columns(trashed_at: Time.current)
      end
    end

    @recording = RecordingStudioTermsAndConditions::TermsCreate.call(
      actor: @admin,
      title: "Booth rules",
      kind: RecordingStudioTermsAndConditions::Terms::DEFAULT_KIND,
      body: "Be kind."
    )
    @section = RecordingStudioTermsAndConditions::Outline.sections(@recording).first.recording
    @clause = RecordingStudioTermsAndConditions::Outline.sections(@recording).first.clauses.first.recording
    @extra_section = RecordingStudioTermsAndConditions::Outline.add_section(
      @recording, heading: "Spare", actor: @admin
    )
    @extra_clause = RecordingStudioTermsAndConditions::Outline.add_clause(
      @extra_section, body: "Park the leads.", actor: @admin
    )
  end
end
