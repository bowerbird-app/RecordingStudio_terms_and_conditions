# frozen_string_literal: true

require "test_helper"

class PublishedTermsTest < ActionDispatch::IntegrationTest
  test "published terms are at the public Publishable path" do
    workspace = Workspace.create!(name: "Public #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    recording = record_terms(root, title: "Studio Terms", body: "Be kind. Don't be a jerk.")
    publish_terms!(recording, slug: "studio-terms-#{SecureRandom.hex(4)}")
    publishable = recording.publishable_child_recording
    slug = publishable.recordable.slug

    get "/terms/#{publishable.id}/#{slug}"

    assert_response :success
    assert_select "h1", count: 1
    assert_select "h1", text: "Studio Terms"
    refute_select "h1", text: "Terms"
    refute_select "h1", text: "Terms and Conditions"
    assert_includes response.body, "Studio Terms"
    assert_includes response.body, "Be kind"
    assert_includes response.body, "fp-content"
    published_on = recording.current_publishable.publish_at.in_time_zone.strftime("%e %b %Y").squish
    assert_includes response.body, published_on
    refute_includes response.body.gsub(/data-fp-copy="[^"]*"/, ""), "ago"
    assert_includes response.body, 'data-theme="rounded"'
    assert_select "body[data-recording-studio-default-layout='true']", count: 1
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_match %r{flat_pack/application}, response.body
    refute_includes response.body, "The public copy. No checkbox here."
    refute_includes response.body, "I agree to these terms"
    refute_includes response.body, "max-w-3xl"
    refute_select "header.fp-top-nav"
    refute_includes response.body, "Terms demo"
    refute_select "a", text: "Sign out"
  end

  test "published terms render Publishable search and share tags" do
    workspace = Workspace.create!(name: "Seo #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    recording = record_terms(root, title: "Studio Terms", body: "Be kind. Don't be a jerk.")
    publish_terms!(recording, slug: "seo-terms-#{SecureRandom.hex(4)}")
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      attributes: {
        seo_title: "Booth rules for search",
        seo_description: "Read the studio terms before you book.",
        canonical_url: "https://example.test/terms",
        meta_robots: "index,follow",
        social_title: "Booth rules to share",
        social_description: "The studio terms people agree to."
      },
      actor: recording_write_actor
    ).value!
    publishable = recording.reload.publishable_child_recording

    get "/terms/#{publishable.id}/#{publishable.recordable.slug}"

    assert_response :success
    assert_select "title", text: "Booth rules for search"
    assert_select "meta[name=description][content=?]", "Read the studio terms before you book."
    assert_select "link[rel=canonical][href=?]", "https://example.test/terms"
    assert_select "meta[name=robots][content=?]", "index,follow"
    assert_select "meta[property='og:title'][content=?]", "Booth rules to share"
    assert_select "meta[property='og:description'][content=?]", "The studio terms people agree to."
    assert_select "meta[name='twitter:title'][content=?]", "Booth rules to share"
    assert_unique_publishable_head_tags
  end

  test "published terms emit a canonical URL on the /terms path" do
    workspace = Workspace.create!(name: "Canonical #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    recording = record_terms(root, title: "Studio Terms", body: "Be kind. Don't be a jerk.")
    publish_terms!(recording, slug: "canonical-terms-#{SecureRandom.hex(4)}")
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      attributes: {
        seo_description: "Read the studio terms before you book.",
        meta_robots: "index,follow"
      },
      actor: recording_write_actor
    ).value!
    publishable = recording.reload.publishable_child_recording
    path = "/terms/#{publishable.id}/#{publishable.recordable.slug}"

    get path

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "#{request.base_url}#{path}"
    assert_select "meta[name=description][content=?]", "Read the studio terms before you book."
    assert_select "meta[name=robots][content=?]", "index,follow"
    assert_select "meta[property='og:url'][content=?]", "#{request.base_url}#{path}"
    refute_select "link[rel=canonical][href*='/privacy/']"
    assert_unique_publishable_head_tags
  end

  test "draft terms are not on the public path" do
    workspace = Workspace.create!(name: "Draft #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
    recording = record_terms(root, title: "Hidden", body: "Not live.")
    publish_terms!(recording, slug: "hidden-terms-#{SecureRandom.hex(4)}", status: "draft")
    publishable = recording.publishable_child_recording
    slug = publishable.recordable.slug

    get "/terms/#{publishable.id}/#{slug}"

    assert_response :not_found
  end

  private

  def assert_unique_publishable_head_tags
    assert_select "link[rel=canonical]", count: 1
    assert_select "meta[name=description]", count: 1
    assert_select "meta[name=robots]", count: 1
    assert_select "meta[property='og:title']", count: 1
    assert_select "meta[property='og:description']", count: 1
    assert_select "meta[property='og:type']", count: 1
    assert_select "meta[property='og:url']", count: 1
    assert_select "meta[property='og:site_name']", count: 1
  end
end
