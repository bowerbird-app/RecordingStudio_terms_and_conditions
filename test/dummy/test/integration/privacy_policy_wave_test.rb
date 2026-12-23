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

  test "gate pending is the live terms document and agree writes one receipt" do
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
    assert_equal 1, pending.size
    assert_equal %w[terms_and_condition], pending.map(&:kind)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@user)
    refute RecordingStudioTermsAndConditions.accepted?(@user, kind: "privacy_policy")

    sign_in @user
    switch_to_workspace(@workspace)

    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "Terms and Conditions"
    assert_includes response.body, "Studio Terms"
    refute_includes response.body, "Studio Privacy"
    refute_includes CGI.unescapeHTML(response.body), "Privacy Policy"
    refute_match(/privacy policy/i, CGI.unescapeHTML(response.body))
    assert_select "button[type=button][data-modal-id]", count: 1
    assert_select "[data-controller='flat-pack--modal']", count: 1
    assert_select "#agree-document-0 h1", text: "Studio Terms", count: 1
    assert_select "#agree-document-1", count: 0
    assert_select "#agree-document-0", text: /Be kind/
    assert_select "div.max-w-xl"
    assert_select "div.justify-center button[type=submit]", text: "Agree and continue"
    assert_select "[data-controller='flat-pack--collapse']", count: 0
    assert_select "div.mt-3.mb-3", count: 0
    assert_select "div.mt-3.mb-6", count: 0

    assert_difference -> { RecordingStudioTermsAndConditions::Acceptance.count }, 1 do
      post recording_studio_terms_and_conditions.acceptance_path
    end
    assert_redirected_to "/"
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(@user)
    assert RecordingStudioTermsAndConditions.accepted?(@user, kind: "terms_and_condition")
    refute RecordingStudioTermsAndConditions.accepted?(@user, kind: "privacy_policy")

    follow_redirect!
    assert_response :success

    assert_difference -> { RecordingStudioTermsAndConditions::Acceptance.count }, 1 do
      RecordingStudioTermsAndConditions.accept!(@user, privacy.recordable, { "source" => "continue_notice" })
    end
    assert RecordingStudioTermsAndConditions.accepted?(@user, kind: "privacy_policy")
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@user)

    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      RecordingStudioTermsAndConditions.accept!(@user, terms.recordable, { "source" => "continue_notice" })
      RecordingStudioTermsAndConditions.accept!(@user, privacy.recordable, { "source" => "continue_notice" })
      post recording_studio_terms_and_conditions.acceptance_path
    end
  end

  test "a new terms version gates again and a new privacy version does not" do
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

    revised_privacy = privacy.root_recording.revise(privacy, actor: @admin) { |doc| doc.body = "We keep more receipts." }
    publish_terms!(revised_privacy, slug: "re-privacy-v2-#{SecureRandom.hex(4)}")

    sign_in @user
    switch_to_workspace(@workspace)

    refute RecordingStudioTermsAndConditions.requires_acceptance?(@user)
    refute RecordingStudioTermsAndConditions.reaccepting?(@user)
    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: revised_privacy.id,
      terms_id: revised_privacy.recordable.id
    )
    get "/"
    assert_response :success

    revised_terms = terms.root_recording.revise(terms, actor: @admin) { |doc| doc.body = "Be kinder." }
    publish_terms!(revised_terms, slug: "re-terms-v2-#{SecureRandom.hex(4)}")

    assert RecordingStudioTermsAndConditions.reaccepting?(@user)
    get "/"
    assert_redirected_to recording_studio_terms_and_conditions.acceptance_path
    follow_redirect!
    assert_select "h1", text: "We have updated our terms and conditions."
    refute_includes CGI.unescapeHTML(response.body), "privacy policy"
    assert_select "button[type=button][data-modal-id]", count: 1
    assert_includes response.body, "Be kinder."
    refute_includes response.body, "We keep more receipts."
  end

  test "a published privacy policy alone does not open the agree screen" do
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

    refute RecordingStudioTermsAndConditions.requires_acceptance?(@user)
    get "/"
    assert_response :success

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_includes response.body, "Nothing to agree to yet"
    refute_includes response.body, "Studio Privacy"
    refute_includes response.body, "We keep receipts."
  end

  test "accepted terms leave the app open while a live privacy policy stays off the agree screen" do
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

    get "/"
    assert_response :success

    get recording_studio_terms_and_conditions.acceptance_path
    assert_response :success
    assert_select "h1", text: "Terms and Conditions"
    assert_includes response.body, "Studio Terms"
    refute_includes response.body, "Studio Privacy"
    refute_match(/privacy policy/i, CGI.unescapeHTML(response.body))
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

  test "published privacy policy renders Publishable search and share tags" do
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "seo-privacy-#{SecureRandom.hex(4)}")
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: privacy,
      attributes: {
        seo_title: "Privacy for search",
        seo_description: "How the studio handles private notes.",
        canonical_url: "https://example.test/privacy",
        social_title: "Privacy to share",
        social_description: "The published privacy policy."
      },
      actor: recording_write_actor
    ).value!
    publishable = privacy.reload.publishable_child_recording

    get "/privacy/#{publishable.id}/#{publishable.recordable.slug}"

    assert_response :success
    assert_select "title", text: "Privacy for search"
    assert_select "meta[name=description][content=?]", "How the studio handles private notes."
    assert_select "link[rel=canonical][href=?]", "https://example.test/privacy"
    assert_select "meta[property='og:title'][content=?]", "Privacy to share"
    assert_select "meta[property='og:description'][content=?]", "The published privacy policy."
    assert_select "meta[name='twitter:title'][content=?]", "Privacy to share"
    assert_select "link[rel=canonical]", count: 1
    assert_select "meta[name=description]", count: 1
    assert_select "meta[property='og:title']", count: 1
    assert_select "meta[property='og:description']", count: 1
    assert_select "meta[property='og:url']", count: 1
  end

  test "published privacy policy emits a canonical URL on the /privacy path" do
    privacy = record_terms(
      @root,
      title: "Studio Privacy",
      body: "We keep receipts.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "canonical-privacy-#{SecureRandom.hex(4)}")
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: privacy,
      attributes: {
        seo_description: "How the studio handles private notes.",
        meta_robots: "index,follow"
      },
      actor: recording_write_actor
    ).value!
    publishable = privacy.reload.publishable_child_recording
    path = "/privacy/#{publishable.id}/#{publishable.recordable.slug}"

    get path

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "#{request.base_url}#{path}"
    assert_select "meta[name=description][content=?]", "How the studio handles private notes."
    assert_select "meta[name=robots][content=?]", "index,follow"
    assert_select "meta[property='og:url'][content=?]", "#{request.base_url}#{path}"
    refute_select "link[rel=canonical][href*='/terms/']"
    assert_select "link[rel=canonical]", count: 1
    assert_select "meta[name=description]", count: 1
    assert_select "meta[name=robots]", count: 1
    assert_select "meta[property='og:title']", count: 1
    assert_select "meta[property='og:description']", count: 1
    assert_select "meta[property='og:type']", count: 1
    assert_select "meta[property='og:url']", count: 1
  end

  test "agree helper links the published privacy policy outside the agreement sentence" do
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
    assert_includes response.body, "I agree to these"
    refute_match(/and <a[^>]*>privacy policy<\/a>/, response.body)
    refute_includes CGI.unescapeHTML(response.body), "I agree to these terms and privacy policy"
    assert_select "a.flat-pack-link[href*='/terms/']", text: "terms"
    assert_select "a.flat-pack-link[href*='/privacy/'][target=_blank]", text: "Privacy Policy", count: 1
    assert_select "button[type=button][data-modal-id]", text: "Terms & Conditions"
    assert_select "button[type=button][data-modal-id]", text: "privacy policy", count: 0
    css_select("button[type=button][data-modal-id]").each do |button|
      assert_nil button["href"]
      assert_select "[id=?]", button["data-modal-id"]
    end
    assert_select "[data-controller='flat-pack--modal']", count: 1
  end
end
