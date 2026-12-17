# frozen_string_literal: true

require "test_helper"
require "cgi"
require "devise/test/integration_helpers"

class PrivacyPolicyWaveTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "privacy-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @admin = User.create!(
      email: "privacy-admin-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @workspace = Workspace.create!(name: "Privacy #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root, actor: recording_write_actor)
    unless RecordingStudioAccessible.authorized?(actor: @admin, recording: @admin_recording, role: :edit)
      bootstrap_owner_access!(@admin, @admin_recording)
    end
    grant_workspace_access!(@admin, @workspace)
  end

  test "kind constraints and create uniqueness per kind" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    assert_equal "terms_and_condition", terms.recordable.kind

    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    assert_equal "privacy_policy", privacy.recordable.kind
    assert_equal "Privacy Policy", privacy.recordable.kind_label

    assert RecordingStudioTermsAndConditions::KindPresence.exists?(kind: "terms_and_condition")
    assert RecordingStudioTermsAndConditions::KindPresence.exists?(kind: "privacy_policy")
    assert_empty RecordingStudioTermsAndConditions::KindPresence.available_kinds

    sign_in @admin
    grant_workspace_access!(@admin, @workspace)
    switch_to_workspace(@admin_root)

    post recording_studio_terms_and_conditions.admin_terms_path, params: {
      terms: {
        title: "Admin Privacy",
        body: "House privacy.",
        kind: "privacy_policy"
      }
    }
    assert_includes [302, 422], response.status

    assert_no_difference -> {
      RecordingStudio::Recording.where(recordable_type: RecordingStudioTermsAndConditions::Terms.name).count
    } do
      post recording_studio_terms_and_conditions.admin_terms_path, params: {
        terms: {
          title: "Extra Privacy",
          body: "Nope.",
          kind: "privacy_policy"
        }
      }
    end
    assert_response :unprocessable_entity
    assert_includes response.body, "Privacy Policy already exists"
  end

  test "trashed recordings do not block a new document of that kind" do
    record_terms(
      @root,
      title: "Old Privacy",
      body: "Gone.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    RecordingStudioTermsAndConditions::KindPresence.recordings_for(kind: "privacy_policy").each do |recording|
      recording.update_columns(trashed_at: Time.current)
    end

    refute RecordingStudioTermsAndConditions::KindPresence.exists?(kind: "privacy_policy")
    assert_includes RecordingStudioTermsAndConditions::KindPresence.available_kinds, "privacy_policy"
  end

  test "SoleLive is per kind" do
    terms_v1 = record_terms(@root, title: "Terms v1", body: "One.")
    publish_terms!(terms_v1, slug: "terms-v1-#{SecureRandom.hex(4)}")
    privacy_v1 = record_terms(
      @root,
      title: "Privacy v1",
      body: "Private one.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy_v1, slug: "privacy-v1-#{SecureRandom.hex(4)}")

    terms_v2 = terms_library.record(RecordingStudioTermsAndConditions::Terms, actor: @admin) do |terms|
      terms.title = "Terms v2"
      terms.body = "Two."
      terms.kind = "terms_and_condition"
    end
    publish_terms!(terms_v2, slug: "terms-v2-#{SecureRandom.hex(4)}")

    terms_v1.reload
    privacy_v1.reload
    terms_v2.reload
    refute terms_v1.currently_published?
    assert terms_v2.currently_published?
    assert privacy_v1.currently_published?
  end

  test "gate pending covers zero to two live kinds and multi-accept writes two rows" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(terms, slug: "both-terms-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "both-privacy-#{SecureRandom.hex(4)}")

    pending = RecordingStudioTermsAndConditions.pending_published_list(@user)
    assert_equal 2, pending.size
    assert_equal %w[terms_and_condition privacy_policy], pending.map(&:kind)

    sign_in @user
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "Terms and Conditions and Privacy Policy"
    assert_includes response.body, "Studio Terms"
    assert_includes response.body, "Studio Privacy"
    assert_match(/Terms and Conditions and Privacy Policy/, CGI.unescapeHTML(response.body))
    assert_select "button[type=button][data-modal-id]", count: 2
    assert_select "[data-controller='flat-pack--modal']", count: 2
    assert_select "#agree-document-0 h1", text: "Studio Terms", count: 1
    assert_select "#agree-document-1 h1", text: "Studio Privacy", count: 1
    assert_select "#agree-document-0", text: /Be kind/
    assert_select "#agree-document-1", text: /We keep receipts/
    assert_select "div.max-w-xl"
    assert_select "div.justify-end button[type=submit]", text: "Agree and continue"
    assert_select "[data-controller='flat-pack--collapse']", count: 0
    assert_select "div.mt-3.mb-3", count: 0
    assert_select "div.mt-3.mb-6", count: 0

    assert_difference -> { RecordingStudioTermsAndConditions::Acceptance.count }, 2 do
      post recording_studio_terms_and_conditions.acceptance_path
    end
    assert_redirected_to "/"
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(@user)
    assert RecordingStudioTermsAndConditions.accepted?(@user, kind: "terms_and_condition")
    assert RecordingStudioTermsAndConditions.accepted?(@user, kind: "privacy_policy")

    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      RecordingStudioTermsAndConditions.accept!(@user, terms.recordable, { "source" => "continue_notice" })
      RecordingStudioTermsAndConditions.accept!(@user, privacy.recordable, { "source" => "continue_notice" })
      post recording_studio_terms_and_conditions.acceptance_path
    end
  end

  test "re-accept after new live versions keeps the updated titles" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(terms, slug: "re-terms-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "re-privacy-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@user, terms, { "source" => "clickwrap" })
    RecordingStudioTermsAndConditions.accept!(@user, privacy, { "source" => "clickwrap" })

    revised_terms = terms.root_recording.revise(terms, actor: @admin) { |doc| doc.body = "Be kinder." }
    publish_terms!(revised_terms, slug: "re-terms-v2-#{SecureRandom.hex(4)}")
    revised_privacy = privacy.root_recording.revise(privacy, actor: @admin) { |doc| doc.body = "We keep more receipts." }
    publish_terms!(revised_privacy, slug: "re-privacy-v2-#{SecureRandom.hex(4)}")

    sign_in @user
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "We have updated our terms and conditions and privacy policy."
  end

  test "an updated document beside a new one uses the updated title" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(terms, slug: "mix-terms-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@user, terms, { "source" => "clickwrap" })

    revised = terms.root_recording.revise(terms, actor: @admin) { |doc| doc.body = "Be kinder." }
    publish_terms!(revised, slug: "mix-terms-v2-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "mix-privacy-#{SecureRandom.hex(4)}")

    sign_in @user
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert RecordingStudioTermsAndConditions.reaccepting?(@user)
    assert_select "h1", text: "We have updated our terms and conditions and privacy policy."
    refute_select "h1", text: "Terms and Conditions and Privacy Policy"
    assert_select "button[type=button][data-modal-id]", count: 2
  end

  test "first-time privacy-only accept page names Privacy Policy" do
    unpublish_live_terms!
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "first-privacy-#{SecureRandom.hex(4)}")

    sign_in @user
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "Privacy Policy"
  end

  test "accept page shows only the pending kind and titles it" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(terms, slug: "only-terms-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "only-privacy-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@user, terms, { "source" => "clickwrap" })

    sign_in @user
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "Privacy Policy"
    refute_select "h1", text: "We have updated our privacy policy."
    assert_includes response.body, "Studio Privacy"
    refute_includes response.body, "Studio Terms"
    assert_select "button[type=button][data-modal-id='agree-document-0']", text: "Studio Privacy", count: 1
    assert_select "#agree-document-0 h1", text: "Studio Privacy", count: 1
    assert_select "#agree-document-0", text: /We keep receipts/
    assert_select "[data-controller='flat-pack--collapse']", count: 0
    refute_match(/Terms & Conditions and privacy policy/, CGI.unescapeHTML(response.body))
  end

  test "public privacy route and published_url use /privacy" do
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "studio-privacy-#{SecureRandom.hex(4)}")
    publishable = privacy.publishable_child_recording
    slug = publishable.recordable.slug

    get "/privacy/#{publishable.id}/#{slug}"
    assert_response :success
    assert_select "h1", count: 1
    assert_select "h1", text: "Studio Privacy"
    refute_select "h1", text: "Terms"
    refute_select "h1", text: "Terms and Conditions"
    assert_includes response.body, "Studio Privacy"
    assert_includes response.body, "We keep receipts"
    assert_includes privacy.recordable.published_url, "/privacy/"
    refute_includes privacy.recordable.published_url, "/terms/"
  end

  test "continue notice and agree checkbox mention privacy with modal and new tab" do
    terms = record_terms(@root, title: "Studio Terms", body: "Be kind.")
    publish_terms!(terms, slug: "helper-terms-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "helper-privacy-#{SecureRandom.hex(4)}")

    sign_in @user
    switch_to_workspace(@workspace)

    get "/agree_helper"
    assert_response :success
    assert_includes CGI.unescapeHTML(response.body), "privacy policy"
    assert_match(/and <a[^>]*>privacy policy<\/a>/, response.body)
    assert_includes response.body, "I agree to these"
    assert_select "a.flat-pack-link[href*='/terms/']", text: "terms"
    assert_select "a.flat-pack-link[href*='/privacy/'][target=_blank]", text: "privacy policy"
    assert_select "button[type=button][data-modal-id]", text: "Terms & Conditions"
    assert_select "button[type=button][data-modal-id]", text: "privacy policy"
    css_select("button[type=button][data-modal-id]").each do |button|
      assert_nil button["href"]
      assert_select "[id=?]", button["data-modal-id"]
    end
    assert_select "[data-controller='flat-pack--modal']", count: 2
  end
end
