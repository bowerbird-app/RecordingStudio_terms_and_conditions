# frozen_string_literal: true

require "test_helper"
require "cgi"
require "devise/test/integration_helpers"

class AcceptTermsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "agree-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @workspace = Workspace.create!(name: "Agree #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    grant_write_access!(@root)
    @recording = record_terms(@root, title: "Studio Terms", body: "Be kind. Don't be a jerk.")
    publish_terms!(@recording, slug: "studio-terms-#{SecureRandom.hex(4)}")
    sign_in @user
    switch_to_workspace(@workspace)
  end

  test "engine root redirects to the acceptance screen" do
    get "/recording_studio_terms_and_conditions"
    assert_redirected_to "/recording_studio_terms_and_conditions/acceptance"
  end

  test "accept screen shows live terms with continue notice and Continue" do
    get recording_studio_terms_and_conditions.acceptance_path

    assert_response :success
    refute_select "header.fp-top-nav"
    refute_includes response.body, "Terms demo"
    refute_select "a", text: "Sign out"
    assert_select "h1", text: "Terms and Conditions"
    assert_includes response.body, "Studio Terms"
    assert_includes response.body, "Be kind"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    refute_includes response.body, "Terms &amp; Conditions"
    published_on = @recording.current_publishable.publish_at.in_time_zone.strftime("%e %b %Y").squish
    assert_select "a.flat-pack-link[data-modal-id]", count: 0
    assert_select "button[type=button][data-modal-id='agree-document-0']", text: "View terms and conditions", count: 1
    assert_select "[data-controller='flat-pack--modal']", count: 1
    assert_select "div.max-w-xl.pt-8", count: 1
    assert_select "#agree-document-0 h1", text: "Studio Terms", count: 1
    assert_select "#agree-document-0 h2", count: 0
    assert_select "#agree-document-0", text: /Be kind/
    assert_select "#agree-document-0", text: /#{Regexp.escape(published_on)}/
    refute_includes response.body.split('id="agree-document-0"', 2).first, published_on
    refute_includes response.body, "We have updated our terms and conditions."
    assert_select "div.mt-3.mb-3", count: 0
    assert_select "div.mt-3.mb-6", count: 0
    refute_includes response.body, "I agree to these terms"
    assert_select "input[type=checkbox][name=agreed]", count: 0
    assert_includes response.body, "fp-content"
    assert_includes response.body, published_on
    refute_includes response.body.gsub(/data-fp-copy="[^"]*"/, ""), "ago"
    refute_includes response.body, "Read the full terms"
    assert_select "div.justify-center button[type=submit]", text: "Agree and continue"
    assert_select 'button[type=submit][data-fp-style="primary"]', text: "Agree and continue"
    refute_includes response.body, "Agree again"
    assert_select "button[type=submit]", text: "Agree", count: 0
    assert_select "[data-controller='recording-studio-terms-and-conditions--scroll-to-end']", count: 0
    assert_select "[data-recording-studio-terms-and-conditions--scroll-to-end-target='end']", count: 0
    assert_select "[data-recording-studio-terms-and-conditions--scroll-to-end-target='agree']", count: 0
    assert_select "body[data-recording-studio-default-layout='true']", count: 1
    assert_select "nav[aria-label='Page navigation']", count: 0
    assert_select "[data-controller='flat-pack--collapse']", count: 0
    assert_match %r{flat_pack/application}, response.body
    assert_select 'link[rel="stylesheet"][href*="flat_pack/application"]', minimum: 1
    refute_includes response.body, "Read them, tick the box"
    refute_includes response.body, "Tick the box if you agree."
    refute_includes response.body, "Terms updated"
    refute_includes CGI.unescapeHTML(response.body), "These terms changed. Agree again to stay in."
  end

  test "re-gate after a new live version shows the flash date and Continue" do
    RecordingStudioTermsAndConditions.accept!(@user, @recording, { "source" => "continue_notice" })
    revised = @recording.root_recording.revise(@recording, actor: recording_write_actor) do |terms|
      terms.body = "Be kinder."
    end
    publish_terms!(revised, slug: "studio-terms-#{SecureRandom.hex(4)}")

    get recording_studio_terms_and_conditions.acceptance_path

    assert_response :success
    assert RecordingStudioTermsAndConditions.reaccepting?(@user)
    refute RecordingStudioTermsAndConditions.accepted?(@user)
    assert_select "h1", text: "We have updated our terms and conditions."
    refute_select "h1", text: "Terms and Conditions"
    refute_includes CGI.unescapeHTML(response.body), "We've updated our Terms and Conditions"
    refute_includes response.body, "Terms updated"
    published_on = revised.current_publishable.publish_at.in_time_zone.strftime("%e %b %Y").squish
    assert_includes response.body, published_on
    refute_includes response.body.split('id="agree-document-0"', 2).first, published_on
    refute_includes CGI.unescapeHTML(response.body), "You already agreed. This version is from #{published_on}."
    refute_includes response.body, "What changed"
    assert_select "button[type=submit]", text: "Agree and continue"
    assert_select 'button[type=submit][data-fp-style="primary"]', text: "Agree and continue"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    assert_select "input[type=checkbox][name=agreed]", count: 0
    refute_includes response.body, "Agree again"
    refute_includes CGI.unescapeHTML(response.body), "The live version for this workspace."
    refute_includes CGI.unescapeHTML(response.body), "These terms changed. Agree again to stay in."
  end

  test "continue returns to the saved return path on a second Continue" do
    oauth_path = "/recording_studio_oauth/oauth/authorize?client_id=terms-test&response_type=code&redirect_uri=#{CGI.escape("https://client.example/callback")}"

    visit_agree_with_stored_location(oauth_path)

    assert_response :success
    assert_nil session["user_return_to"]
    assert_select "input[type=hidden][name=return_to]" do |inputs|
      assert_equal oauth_path, inputs.first["value"]
    end

    post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: oauth_path }

    assert_redirected_to oauth_path
    assert_nil session["user_return_to"]

    post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: oauth_path }

    assert_redirected_to oauth_path
  end

  test "agree show clears the stored location even when it is not a return path" do
    visit_agree_with_stored_location("https://evil.com")

    assert_response :success
    assert_nil session["user_return_to"]
    assert_select "input[name=return_to]", count: 0
  end

  test "continue treats an agree return_to as root even with query slash or case" do
    agree = recording_studio_terms_and_conditions.acceptance_path
    [
      "#{agree}?x=1",
      "#{agree}/",
      agree.upcase
    ].each do |value|
      post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: value }

      assert_continue_falls_back_to_root(value)
    end
  end

  test "continue treats a dotted agree return_to as root" do
    agree = recording_studio_terms_and_conditions.acceptance_path
    post recording_studio_terms_and_conditions.acceptance_path,
         params: { return_to: "#{agree}/../acceptance" }

    assert_continue_falls_back_to_root
  end

  test "continue treats a percent-encoded dotted agree return_to as root" do
    agree = recording_studio_terms_and_conditions.acceptance_path
    post recording_studio_terms_and_conditions.acceptance_path,
         params: { return_to: "#{agree}/%2E%2E/acceptance" }

    assert_continue_falls_back_to_root
  end

  test "continue rejects off-site and unsafe return_to values and falls back to root" do
    [
      "//evil.com",
      "https://evil.com",
      "/\\evil.com",
      "javascript:alert(1)",
      "/javascript:alert(1)",
      "/%2F%2Fevil.com",
      "/ok%5Cevil",
      "/ok%0d%0ax"
    ].each do |value|
      post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: value }

      assert_continue_falls_back_to_root(value)
    end
  end

  test "continue without return_to goes to root" do
    post recording_studio_terms_and_conditions.acceptance_path

    assert_redirected_to "/"
  end

  test "failed continue keeps return_to on the agree form" do
    return_path = "/recording_studio_oauth/oauth/authorize?client_id=retry"
    visit_agree_with_stored_location(return_path)
    draft = record_terms(@root, title: "Stale draft", body: "Skip me.")

    force_current_published_for(draft.recordable) do
      post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: return_path }
    end

    assert_response :unprocessable_entity
    assert_select "input[type=hidden][name=return_to]" do |inputs|
      assert_equal return_path, inputs.first["value"]
    end

    post recording_studio_terms_and_conditions.acceptance_path, params: { return_to: return_path }

    assert_redirected_to return_path
  end

  test "continue records a continue_notice receipt" do
    post recording_studio_terms_and_conditions.acceptance_path

    assert_redirected_to "/"
    follow_redirect!
    refute_includes CGI.unescapeHTML(response.body), "You're in. Thanks for reading."
    refute_includes response.body, "You're in"
    assert RecordingStudioTermsAndConditions.accepted?(@user)
    receipt = RecordingStudioTermsAndConditions::Acceptance.order(:created_at).last
    assert_equal RecordingStudioTermsAndConditions::BodyDigest.call("Be kind. Don't be a jerk."), receipt.body_digest
    assert_equal({ "source" => "continue_notice" }, receipt.provenance)
    refute receipt.provenance.key?("ip")
    refute receipt.provenance.key?("user_agent")
  end

  test "double continue for the same live snapshot does not insert a second receipt" do
    post recording_studio_terms_and_conditions.acceptance_path
    receipt = RecordingStudioTermsAndConditions::Acceptance.order(:created_at).last

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "button[type=submit]", text: "Agree and continue"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    assert_select "button[type=button][data-modal-id='agree-document-0']", text: "View terms and conditions"
    assert_select "[data-controller='flat-pack--collapse']", count: 0

    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      post recording_studio_terms_and_conditions.acceptance_path
    end

    assert_redirected_to "/"
    assert_equal receipt.id, RecordingStudioTermsAndConditions::Acceptance.order(:created_at).last.id
    assert_equal receipt.accepted_at, receipt.reload.accepted_at
    assert_equal receipt.body_digest, receipt.reload.body_digest
  end

  test "gem UI stores IP and user agent only when capture_request_provenance is on" do
    RecordingStudioTermsAndConditions.configuration.capture_request_provenance = true

    post recording_studio_terms_and_conditions.acceptance_path,
         headers: { "User-Agent" => "TermsTest/1.0" }

    receipt = RecordingStudioTermsAndConditions::Acceptance.order(:created_at).last
    assert_equal "continue_notice", receipt.provenance.fetch("source")
    assert receipt.provenance["ip"].present?
    assert_equal "TermsTest/1.0", receipt.provenance.fetch("user_agent")
  ensure
    RecordingStudioTermsAndConditions.configuration.capture_request_provenance = false
  end

  test "gem Agree screen never applies scroll-to-end" do
    RecordingStudioTermsAndConditions.configuration.require_scroll_to_end = true

    get recording_studio_terms_and_conditions.acceptance_path

    assert_response :success
    assert_select "[data-controller='recording-studio-terms-and-conditions--scroll-to-end']", count: 0
    assert_select "[data-recording-studio-terms-and-conditions--scroll-to-end-target='end']", count: 0
    assert_select "[data-recording-studio-terms-and-conditions--scroll-to-end-target='agree']", count: 0
    assert_select "button[type=submit][disabled]", text: "Agree and continue", count: 0
    assert_select "button[type=submit]", text: "Agree and continue"
    assert_select "input[type=checkbox][name=agreed]", count: 0
  ensure
    RecordingStudioTermsAndConditions.configuration.require_scroll_to_end = false
  end

  test "empty state when nothing is published" do
    unpublish_live_terms!
    empty = Workspace.create!(name: "Empty #{SecureRandom.hex(4)}")
    switch_to_workspace(empty)

    get recording_studio_terms_and_conditions.acceptance_path

    assert_response :success
    assert_includes response.body, "Nothing to agree to yet"
  end

  test "accept screen falls back to live terms from another accessible root" do
    grant_workspace_access!(@user, @workspace)
    empty = Workspace.create!(name: "Empty #{SecureRandom.hex(4)}")
    grant_workspace_access!(@user, empty)
    switch_to_workspace(empty)

    get recording_studio_terms_and_conditions.acceptance_path

    assert_response :success
    refute_includes response.body, "Nothing to agree to yet"
    refute_includes CGI.unescapeHTML(response.body), "By continuing, you agree"
    assert_select "button[type=submit]", text: "Agree and continue"
  end

  test "continuing when the library only has a draft does not write a receipt" do
    unpublish_live_terms!
    record_terms(title: "Draft terms", body: "Not live.")

    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      post recording_studio_terms_and_conditions.acceptance_path
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "There are no live terms to agree to."
  end

  test "continuing a non-live version does not write a receipt" do
    draft = record_terms(@root, title: "Stale draft", body: "Skip me.")
    force_current_published_for(draft.recordable) do
      assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
        post recording_studio_terms_and_conditions.acceptance_path
      end
    end

    assert_response :unprocessable_entity
    assert_includes CGI.unescapeHTML(response.body), "Those terms aren't live. Refresh and agree to the current ones."
  end

  private

  # FlatPack 0.2.33 copies a same-origin return_to onto the fallback redirect.
  # Continue still has to land on `/`, not the Agree screen or an unsafe URL.
  def assert_continue_falls_back_to_root(message = nil)
    assert_response :redirect, message
    location = URI.parse(response.location)
    assert_equal "/", location.path, message
    follow_redirect!
    assert_response :success, message
  end

  def visit_agree_with_stored_location(path)
    Warden.on_next_request do |proxy|
      proxy.request.session["user_return_to"] = path
    end
    get recording_studio_terms_and_conditions.acceptance_path
  end

  def force_current_published_for(terms)
    mod = RecordingStudioTermsAndConditions.singleton_class
    mod.class_eval do
      alias_method :current_published_for_without_a3, :current_published_for
      alias_method :pending_published_for_without_a3, :pending_published_for
      alias_method :pending_published_list_without_a3, :pending_published_list
      define_method(:current_published_for) { |*_args, **_kwargs| terms }
      define_method(:pending_published_for) { |*_args, **_kwargs| terms }
      define_method(:pending_published_list) { |*_args, **_kwargs| Array(terms).compact }
    end
    yield
  ensure
    mod.class_eval do
      alias_method :current_published_for, :current_published_for_without_a3
      alias_method :pending_published_for, :pending_published_for_without_a3
      alias_method :pending_published_list, :pending_published_list_without_a3
      remove_method :current_published_for_without_a3
      remove_method :pending_published_for_without_a3
      remove_method :pending_published_list_without_a3
    end
  end
end
