# frozen_string_literal: true

require "test_helper"
require "cgi"
require "devise/test/integration_helpers"

class TermsGateTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "gate-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @workspace = Workspace.create!(name: "Gate #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    grant_write_access!(@root)
    @password = "Password"
    sign_in @user
    switch_to_workspace(@workspace)
  end

  test "a library with only a draft leaves home and docs free" do
    unpublish_live_terms!
    record_terms(@root, title: "Draft only", body: "Not live.")

    get "/"
    assert_response :success
    refute_redirected_to_acceptance

    get "/docs/install"
    assert_response :success
  end

  test "live terms gate a person who cannot view the workspace they are in" do
    outsider = User.create!(
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    sign_in outsider
    live = record_terms(@root, title: "Shared Terms", body: "Be kind everywhere.")
    publish_terms!(live, slug: "shared-#{SecureRandom.hex(4)}")

    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    assert_includes response.body, "Shared Terms"
  end

  test "current root without live terms still gates when another root has them" do
    live_workspace = Workspace.create!(name: "Live #{SecureRandom.hex(4)}")
    live_root = RecordingStudio.create_root_recording!(live_workspace, actor: recording_write_actor)
    live = record_terms(live_root, title: "Host Terms", body: "Be kind everywhere.")
    publish_terms!(live, slug: "host-terms-#{SecureRandom.hex(4)}")

    with_fallback_terms_root(live_workspace) do
      get "/"
      assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
      follow_redirect!
      assert_response :success
      assert_includes response.body, "Host Terms"
      refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    end
  end

  test "accepting fallback live terms clears the gate for that actor" do
    live_workspace = Workspace.create!(name: "Live #{SecureRandom.hex(4)}")
    live_root = RecordingStudio.create_root_recording!(live_workspace, actor: recording_write_actor)
    live = record_terms(live_root, title: "Host Terms", body: "Be kind everywhere.")
    publish_terms!(live, slug: "host-terms-#{SecureRandom.hex(4)}")

    with_fallback_terms_root(live_workspace) do
      get "/docs/install"
      assert_redirected_to recording_studio_terms_and_conditions.acceptance_path

      continue_from_agree_form
      assert_redirected_to "/docs/install"
      follow_redirect!
      assert_response :success

      get "/"
      assert_response :success
      refute_redirected_to_acceptance
    end
  end

  test "already accepted fallback terms are not gated again" do
    accept_seeded_studio_terms!
    live_workspace = Workspace.create!(name: "Live #{SecureRandom.hex(4)}")
    live_root = RecordingStudio.create_root_recording!(live_workspace, actor: recording_write_actor)
    live = record_terms(live_root, title: "Host Terms", body: "Be kind everywhere.")
    publish_terms!(live, slug: "host-terms-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@user, live, { "source" => "continue_notice" })

    get "/"
    assert_response :success
    refute_redirected_to_acceptance
  end

  test "acceptance gate is registered when the app boots" do
    name = RecordingStudioTermsAndConditions::Gate::GATE_NAME

    assert_equal "recording_studio_terms_and_conditions.acceptance", name
    assert RecordingStudio.gate_registered?(name)
    assert_equal ["pending"], RecordingStudio.gate_checks(name).map { |check| check[:name] }
  end

  test "a raised acceptance check redirects to agree without looping" do
    publish_live_terms!
    gate = RecordingStudioTermsAndConditions::Gate
    RecordingStudio.unregister_gate(gate::GATE_NAME, gate::CHECK_NAME)
    RecordingStudio.register_gate(gate::GATE_NAME, gate::CHECK_NAME) { |**| raise "terms lookup failed" }

    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    assert_response :success
    assert_equal recording_studio_terms_and_conditions.acceptance_path, path_without_query
  ensure
    RecordingStudio.unregister_gate(
      RecordingStudioTermsAndConditions::Gate::GATE_NAME,
      RecordingStudioTermsAndConditions::Gate::CHECK_NAME
    )
    RecordingStudioTermsAndConditions::Gate.register!
  end

  test "published terms send signed-in people to the clickwrap" do
    publish_live_terms!

    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    refute_includes CGI.unescapeHTML(response.body), "One more thing — agree to the terms."
    refute_includes response.body, "One more thing"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    refute_includes response.body, "I agree to these terms"
  end

  test "accepting the live version opens the app again" do
    publish_live_terms!
    get "/docs/install"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path

    continue_from_agree_form

    assert_redirected_to "/docs/install"
    follow_redirect!
    assert_response :success
    refute_includes CGI.unescapeHTML(response.body), "You're in. Thanks for reading."
    refute_includes response.body, "You're in"

    get "/"
    assert_response :success
  end

  test "a newly published version gates again" do
    recording = publish_live_terms!
    RecordingStudioTermsAndConditions.accept!(@user, recording, { "source" => "clickwrap" })

    get "/"
    assert_response :success

    revised = recording.root_recording.revise(recording, actor: recording_write_actor) { |terms| terms.body = "Be kinder." }
    publish_terms!(revised, slug: "gate-terms-#{SecureRandom.hex(4)}")

    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    assert_includes CGI.unescapeHTML(response.body), "We have updated our terms and conditions."
    refute_includes CGI.unescapeHTML(response.body), "We've updated our Terms and Conditions"
    refute_includes response.body, "Terms updated"
    refute RecordingStudioTermsAndConditions.accepted?(@user)
    assert RecordingStudioTermsAndConditions.reaccepting?(@user)
  end

  test "sign in lands on agree through the gate when live terms require it" do
    studio = Workspace.find_or_create_by!(name: "Studio Workspace")
    RecordingStudio.create_root_recording!(studio, actor: recording_write_actor)
    ensure_default_workspace_requires_acceptance!
    switch_to_workspace(studio)
    sign_out @user

    post "/users/sign_in", params: { user: { email: @user.email } }
    assert_redirected_to "/users/sign_in/password"
    follow_redirect!
    post "/users/sign_in/password", params: { user: { email: @user.email, password: @password } }

    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    assert_includes CGI.unescapeHTML(response.body), "Agree and continue"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    refute_includes response.body, "I agree to these terms"
  end

  test "sign in with nothing pending lands on the root" do
    RecordingStudioTermsAndConditions.pending_published_list(@user).each do |terms|
      RecordingStudioTermsAndConditions.accept!(@user, terms, { "source" => "continue_notice" })
    end
    sign_out @user

    post "/users/sign_in", params: { user: { email: @user.email } }
    follow_redirect!
    post "/users/sign_in/password", params: { user: { email: @user.email, password: @password } }

    assert_redirected_to "/"
  end

  test "a signed-in person with pending terms can still reach sign out" do
    publish_live_terms!

    delete "/users/sign_out"

    assert_response :redirect
    refute_equal recording_studio_terms_and_conditions.acceptance_path, URI.parse(response.location).path
  end

  test "the gate sends a signed-in person to agree until they accept" do
    recording = publish_live_terms!
    controller = agree_controller_for

    assert_equal recording_studio_terms_and_conditions.acceptance_path,
                 RecordingStudioTermsAndConditions::Gate.after_auth_path(controller, @user)

    RecordingStudioTermsAndConditions.accept!(@user, recording, { "source" => "clickwrap" })
    assert_nil RecordingStudioTermsAndConditions::Gate.after_auth_path(controller, @user)
  end

  test "admin write and public terms stay reachable while the product is gated" do
    recording = publish_live_terms!
    admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    admin_recording = RecordingStudio.create_root_recording!(admin_root, actor: recording_write_actor)
    unless RecordingStudioAccessible.authorized?(actor: @user, recording: admin_recording, role: :edit)
      bootstrap_owner_access!(@user, admin_recording)
    end

    switch_to_workspace(admin_root)
    get recording_studio_terms_and_conditions.admin_terms_path
    assert_redirected_to "/admin/screens/recording_studio_terms"
    follow_redirect!
    assert_response :success

    publishable = recording.publishable_child_recording
    get "/terms/#{publishable.id}/#{publishable.recordable.slug}"
    assert_response :success
  end

  private

  def accept_seeded_studio_terms!
    studio = Workspace.find_by(name: "Studio Workspace")
    return unless studio

    RecordingStudioTermsAndConditions.pending_published_list(@user).each do |terms|
      RecordingStudioTermsAndConditions.accept!(@user, terms, { "source" => "continue_notice" })
    end
  end

  def with_fallback_terms_root(_workspace)
    yield
  end

  def ensure_default_workspace_requires_acceptance!
    workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
    root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    return if RecordingStudioTermsAndConditions.requires_acceptance?(@user)

    recording = record_terms(root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(recording, slug: "studio-terms-#{SecureRandom.hex(4)}")
  end

  def publish_live_terms!
    recording = record_terms(@root, title: "Gate Terms", body: "Be kind.")
    publish_terms!(recording, slug: "gate-terms-#{SecureRandom.hex(4)}")
    recording
  end

  def continue_from_agree_form
    follow_redirect! if response.redirect?
    return_to = css_select("input[name=return_to]").first&.[]("value")
    params = return_to.present? ? { return_to: return_to } : {}
    post recording_studio_terms_and_conditions.acceptance_path, params: params
  end

  def path_without_query
    URI.parse(request.original_url).path
  end

  def refute_redirected_to_acceptance
    refute_equal recording_studio_terms_and_conditions.acceptance_path, response.redirect_url.to_s.split("?").first
  end

  def agree_controller_for
    agree_path = recording_studio_terms_and_conditions.acceptance_path
    Object.new.tap do |controller|
      controller.define_singleton_method(:recording_studio_terms_and_conditions) do
        Struct.new(:acceptance_path).new(agree_path)
      end
    end
  end
end
