# frozen_string_literal: true

require "test_helper"

class TermsAdminAuthoringRolesTest < ActionDispatch::IntegrationTest
  OPERATIONS = "/recording_studio_api/apis/operations/v1"
  AUTHORING_READS = %i[terms_outline terms_section terms_clause terms_changes terms_preview].freeze
  AUTHORING_WRITES = %i[
    terms_add_section terms_edit_section terms_move_section terms_remove_section
    terms_add_clause terms_edit_clause terms_move_clause terms_remove_clause terms_release
    terms_update_publishing
  ].freeze

  setup do
    @previous_actor = Current.actor
    @owner = User.create!(
      email: "authoring-roles-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @owner
    @admin_root = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Admin"), actor: recording_write_actor)
    ensure_held_admin_on!(@admin_root, held_access_admin)
    grant!(@admin_root, @owner, :admin, held_access_admin)
    @admin_token, = token_for(@admin_root, role: :admin, api: :operations)
    @edit_token, = token_for(@admin_root, role: :edit, api: :operations)
    @view_token, = token_for(@admin_root, role: :view, api: :operations)
    @terms_id, @section_id, @clause_id, @extra_section_id, @extra_clause_id = seed_document!
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "view and edit are refused with the role message. admin can read and write" do
    AUTHORING_READS.each { |name| assert_role_matrix(name, :get, read_params(name)) }
    AUTHORING_WRITES.each { |name| assert_role_matrix(name, :post, write_params(name), mutate: true) }
    assert_update_role_matrix
    assert_create_role_matrix

    call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_documents", @view_token)
    assert_response :success, response.body
    call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_documents", @edit_token)
    assert_response :success, response.body
  end

  test "release names each empty section and does not drop it" do
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", @admin_token, {
           terms_id: @terms_id, heading: "Gear"
         })
    assert_response :success, response.body
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", @admin_token, {
           terms_id: @terms_id, heading: "Rooms"
         })
    assert_response :success, response.body

    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_release", @admin_token, { terms_id: @terms_id })
    assert_response :unprocessable_entity, response.body
    assert_equal "invalid_input", json.dig("error", "code")
    assert_equal "These sections have no clauses: Gear, Rooms", json.dig("error", "message")

    outline = call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_outline", @admin_token, { terms_id: @terms_id })
    headings = outline.dig("outline", "sections").map { |section| section["heading"] }
    assert_includes headings, "Gear"
    assert_includes headings, "Rooms"
    gear = outline.dig("outline", "sections").find { |section| section["heading"] == "Gear" }
    assert_empty gear.fetch("clauses")
  end

  test "an admin token is refused when its owner is view or edit" do
    token, = token_for(@admin_root, role: :admin, api: :operations)

    %i[view edit].each do |owner_role|
      set_access_role!(@admin_root, @owner, owner_role)
      call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_outline", token, { terms_id: @terms_id })
      assert_role_refusal
      call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", token, {
             terms_id: @terms_id, heading: "Denied"
           })
      assert_role_refusal
    end
  end

  test "an admin token is refused when its owner has no access" do
    token, = token_for(@admin_root, role: :admin, api: :operations)
    revoke_actor_access!(@admin_root, @owner)

    call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_outline", token, { terms_id: @terms_id })
    assert_out_of_scope
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", token, {
           terms_id: @terms_id, heading: "Denied"
         })
    assert_out_of_scope
  end

  test "an admin token on another workspace cannot author on the admin root" do
    workspace = Workspace.create!(name: "Other #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    ensure_held_admin_on!(other_root, held_access_admin)
    grant!(other_root, @owner, :admin, held_access_admin)
    token, = token_for(other_root, role: :admin, api: :operations)

    call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_outline", token, { terms_id: @terms_id })
    assert_out_of_scope
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", token, {
           terms_id: @terms_id, heading: "Denied"
         })
    assert_out_of_scope
  end

  private

  def assert_role_matrix(name, verb, params, mutate: false)
    [@view_token, @edit_token].each do |token|
      call(verb, "#{OPERATIONS}#{admin_root_path}/actions/#{name}", token, params)
      assert_role_refusal
    end

    call(verb, "#{OPERATIONS}#{admin_root_path}/actions/#{name}", @admin_token, params)
    assert_response :success, response.body
    seed_document! if mutate
  end

  def assert_create_role_matrix
    kind = free_kind!
    params = { title: "Nope", kind: kind, body: "No." }
    [@view_token, @edit_token].each do |token|
      call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_create", token, params)
      assert_role_refusal
    end

    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_create", @admin_token, { title: "No body", kind: kind })
    assert_response :unprocessable_entity, response.body
    assert_equal "invalid_input", json.dig("error", "code")

    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_create", @admin_token, {
           title: "Booth rules two", kind: kind, body: "Keep the door shut."
         })
    assert_response :success, response.body

    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_create", @admin_token, {
           title: "Second", kind: kind, body: "Two."
         })
    assert_response :unprocessable_entity, response.body
    assert_equal "invalid_input", json.dig("error", "code")
    assert_includes json.dig("error", "message"), "already exists"
  end

  def assert_update_role_matrix
    params = { terms_id: @terms_id, title: "Renamed" }
    [@view_token, @edit_token].each do |token|
      call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_update", token, params)
      assert_role_refusal
    end

    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_update", @admin_token, params)
    assert_response :unprocessable_entity, response.body
    assert_equal "invalid_input", json.dig("error", "code")
    assert_equal "This Terms document has an outline. Edit a section or a clause, then release.",
                 json.dig("error", "message")
  end

  def read_params(name)
    case name
    when :terms_section then { terms_id: @terms_id, section_id: @section_id }
    when :terms_clause then { terms_id: @terms_id, clause_id: @clause_id }
    else { terms_id: @terms_id }
    end
  end

  def write_params(name)
    case name
    when :terms_add_section then { terms_id: @terms_id, heading: "Temp" }
    when :terms_edit_section then { terms_id: @terms_id, section_id: @section_id, heading: "House rules" }
    when :terms_move_section then { terms_id: @terms_id, section_id: @extra_section_id, to_index: 0 }
    when :terms_remove_section then { terms_id: @terms_id, section_id: @extra_section_id }
    when :terms_add_clause then { terms_id: @terms_id, section_id: @section_id, body: "A spare line." }
    when :terms_edit_clause then { terms_id: @terms_id, clause_id: @clause_id, body: "Be kind." }
    when :terms_move_clause then { terms_id: @terms_id, clause_id: @extra_clause_id, to_index: 0 }
    when :terms_remove_clause then { terms_id: @terms_id, clause_id: @extra_clause_id }
    when :terms_release then { terms_id: @terms_id }
    when :terms_update_publishing then { terms_id: @terms_id, seo_title: "Search title" }
    end
  end

  def seed_document!
    kind = free_kind!
    created = call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_create", @admin_token, {
                     title: "Booth rules",
                     kind: kind,
                     body: "Be kind."
                   })
    assert_response :success, response.body
    terms_id = created.dig("document", "id")
    section_id = created.dig("outline", "sections", 0, "id")
    clause_id = created.dig("outline", "sections", 0, "clauses", 0, "id")
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_section", @admin_token, {
           terms_id: terms_id, heading: "Spare"
         })
    assert_response :success, response.body
    extra_section_id = json.fetch("section").fetch("id")
    call(:post, "#{OPERATIONS}#{admin_root_path}/actions/terms_add_clause", @admin_token, {
           terms_id: terms_id, section_id: extra_section_id, body: "Park the leads."
         })
    assert_response :success, response.body
    extra_clause_id = json.fetch("clause").fetch("id")
    @terms_id = terms_id
    @section_id = section_id
    @clause_id = clause_id
    @extra_section_id = extra_section_id
    @extra_clause_id = extra_clause_id
    [terms_id, section_id, clause_id, extra_section_id, extra_clause_id]
  end

  def set_access_role!(recording, actor, role)
    access_recording = actor_access_recording(recording, actor)
    with_access_management do
      result = RecordingStudioAccessible.update_access(
        recording: recording,
        access_recording: access_recording,
        role: role,
        manager_actor: held_access_admin,
        allow_last_admin_removal: true
      )
      raise result.error if result.respond_to?(:failure?) && result.failure?
    end
  end

  def revoke_actor_access!(recording, actor)
    access_recording = actor_access_recording(recording, actor)
    return unless access_recording

    with_access_management do
      result = RecordingStudioAccessible.revoke_access(
        recording: recording,
        access_recording: access_recording,
        manager_actor: held_access_admin,
        allow_last_admin_removal: true
      )
      raise result.error if result.respond_to?(:failure?) && result.failure?
    end
  end

  def actor_access_recording(recording, actor)
    RecordingStudioAccessible.access_recordings_for_actor(recording: recording, actor: actor).first
  end

  def assert_out_of_scope
    assert_response :not_found, response.body
    assert_equal "not_found", json.dig("error", "code")
    assert_equal "Resource was not found in this API scope", json.dig("error", "message")
  end

  def with_access_management
    configuration = RecordingStudioAccessible.configuration
    original = configuration.access_management_authorizer
    configuration.access_management_authorizer = ->(**) { true }
    yield
  ensure
    configuration.access_management_authorizer = original if configuration && original
  end

  def admin_root_path
    "/admin_roots/#{@admin_root.id}"
  end
end
