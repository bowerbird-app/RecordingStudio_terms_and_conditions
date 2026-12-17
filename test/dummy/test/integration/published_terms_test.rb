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
end
