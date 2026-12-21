# frozen_string_literal: true

require "test_helper"

class TermsPublishingApiTest < ActionDispatch::IntegrationTest
  OPERATIONS = "/recording_studio_api/apis/operations/v1"
  PUBLIC = "/recording_studio_api/api/v1"
  PUBLISHING_KEYS = %w[
    seo_title seo_description canonical_url meta_robots
    social_title social_description social_image_attachment_recording_id
  ].freeze

  setup do
    @previous_actor = Current.actor
    @owner = User.create!(
      email: "publishing-api-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Publishing API #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    @owner_access = bootstrap_owner_access!(@owner, @root)
    @admin_root = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Admin"),
                                                         actor: recording_write_actor)
    ensure_held_admin_on!(@admin_root, held_access_admin)
    grant!(@admin_root, @owner, :admin, held_access_admin)
    @recording = record_terms(@root, title: "Studio Terms", body: "Be kind.", actor: @owner)
    publish_terms!(@recording, slug: "publishing-api-#{SecureRandom.hex(4)}", actor: @owner)
    RecordingStudioTermsAndConditions::Outline.seed_recording!(@recording, actor: @owner)
    @token, = token_for(@admin_root, role: :admin, api: :operations)
    @public_token, = public_token_for(@owner_access)
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "Terms Publishable config keeps search fields on" do
    assert_equal true, RecordingStudioPublishable.configuration.seo_enabled_for(
      RecordingStudioTermsAndConditions::Terms
    )
  end

  test "terms_update_publishing writes search and share fields and keeps omitted values" do
    first = call(:post, publishing_path, @token, {
                   terms_id: @recording.id,
                   seo_title: "Search title",
                   seo_description: "Search line.",
                   canonical_url: "https://example.test/terms",
                   meta_robots: "index,follow",
                   social_title: "Share title",
                   social_description: "Share line."
                 })
    assert_response :success, response.body
    document = first.fetch("document")
    assert_equal "Search title", document.fetch("seo_title")
    assert_equal "Search line.", document.fetch("seo_description")
    assert_equal "https://example.test/terms", document.fetch("canonical_url")
    assert_equal "index,follow", document.fetch("meta_robots")
    assert_equal "Share title", document.fetch("social_title")
    assert_equal "Share line.", document.fetch("social_description")

    second = call(:post, publishing_path, @token, {
                    terms_id: @recording.id,
                    seo_title: "Updated search title"
                  })
    assert_response :success, response.body
    kept = second.fetch("document")
    assert_equal "Updated search title", kept.fetch("seo_title")
    assert_equal "Search line.", kept.fetch("seo_description")
    assert_equal "Share title", kept.fetch("social_title")

    cleared = call(:post, publishing_path, @token, {
                     terms_id: @recording.id,
                     seo_description: ""
                   })
    assert_response :success, response.body
    assert_nil cleared.dig("document", "seo_description")
    assert_equal "Updated search title", cleared.dig("document", "seo_title")
  end

  test "terms_update_publishing ignores status and slug" do
    slug = @recording.current_publishable.slug
    status = @recording.current_publishable.status

    call(:post, publishing_path, @token, {
           terms_id: @recording.id,
           seo_title: "Kept search title",
           status: "draft",
           slug: "hijacked-slug",
           publish_at: 1.day.from_now.iso8601
         })
    assert_response :success, response.body

    publishable = @recording.reload.current_publishable
    assert_equal "Kept search title", publishable.seo_title
    assert_equal slug, publishable.slug
    assert_equal status, publishable.status
    assert @recording.currently_published?
  end

  test "search and share fields survive Outline.release" do
    call(:post, publishing_path, @token, {
           terms_id: @recording.id,
           seo_title: "Release search title",
           social_title: "Release share title"
         })
    assert_response :success, response.body

    clause = RecordingStudioTermsAndConditions::Outline.sections(@recording).first.clauses.first
    RecordingStudioTermsAndConditions::Outline.edit_clause(clause.recording, body: "Whisper.", actor: @owner)
    released = RecordingStudioTermsAndConditions::Outline.release(@recording, actor: @owner)
    publishable = released.reload.current_publishable

    assert_equal "Release search title", publishable.seo_title
    assert_equal "Release share title", publishable.social_title
    listed = call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_documents", @token)
    document = listed.fetch("documents").find { |row| row["id"] == released.id.to_s }
    assert_equal "Release search title", document.fetch("seo_title")
    assert_equal "Release share title", document.fetch("social_title")
  end

  test "terms_documents includes publishing fields on operations" do
    listed = call(:get, "#{OPERATIONS}#{admin_root_path}/actions/terms_documents", @token)
    assert_response :success, response.body
    document = listed.fetch("documents").find { |row| row["id"] == @recording.id.to_s }
    PUBLISHING_KEYS.each { |key| assert document.key?(key), key }
  end

  test "public published terms payload stays without publishing fields" do
    current = call(:get, "#{PUBLIC}/workspaces/#{@root.id}/actions/terms_current_published_for", @public_token)
    assert_response :success, response.body
    terms = current.fetch("terms")
    PUBLISHING_KEYS.each { |key| refute terms.key?(key), key }

    call(:post, "#{PUBLIC}/workspaces/#{@root.id}/actions/terms_update_publishing", @public_token, {
           terms_id: @recording.id, seo_title: "Public write"
         })
    assert_response :unprocessable_entity, response.body
    refute RecordingStudioApi.capability_action(:terms_update_publishing, api: :public)
    assert RecordingStudioApi.capability_action(:terms_update_publishing, api: :operations)
    assert_includes RecordingStudioTermsAndConditions::McpCopy.operations_tools, "terms_update_publishing"
    refute_includes RecordingStudioTermsAndConditions::McpCopy.public_tools, "terms_update_publishing"
  end

  private

  def admin_root_path
    "/admin_roots/#{@admin_root.id}"
  end

  def publishing_path
    "#{OPERATIONS}#{admin_root_path}/actions/terms_update_publishing"
  end
end
