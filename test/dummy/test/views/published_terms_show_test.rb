# frozen_string_literal: true

require "test_helper"

class PublishedTermsShowTest < ActionView::TestCase
  helper RecordingStudioTermsAndConditions::ApplicationHelper

  test "the layout owns one document title and the page does not draw a second heading" do
    @terms = published_document(title: "Studio Terms", body: "<p>Be kind in the booth.</p>")

    render template: "recording_studio_terms_and_conditions/published_terms/show"

    assert_equal "Studio Terms", view.content_for(:title).to_s.strip
    assert_equal version_date(@terms), view.content_for(:subtitle).to_s.strip
    assert view.content_for?(:layout_heading)
    assert_empty heading_texts(rendered)
    assert_includes rendered, "Be kind in the booth."
    refute_includes rendered, "Terms and Conditions"
  end

  test "a blank document title does not fall back to a fixed heading" do
    @terms = published_document(title: "", body: "<p>Be kind in the booth.</p>")

    render template: "recording_studio_terms_and_conditions/published_terms/show"

    assert_predicate view.content_for(:title).to_s.strip, :blank?
    assert_empty heading_texts(rendered)
    assert_includes rendered, "Be kind in the booth."
    refute_includes rendered, ">Terms<"
    refute_includes rendered, "Terms and Conditions"
  end

  test "preview keeps the badge under the layout title" do
    @terms = published_document(title: "Studio Terms", body: "<p>Be kind in the booth.</p>")
    view.define_singleton_method(:publishable_preview_badge) do
      render(FlatPack::Badge::Component.new(text: "Preview", style: :warning, size: :sm))
    end

    render template: "recording_studio_terms_and_conditions/published_terms/show"

    assert_equal "Studio Terms", view.content_for(:title).to_s.strip
    assert_empty heading_texts(rendered)
    assert_includes rendered, "Preview"
    assert_includes rendered, "Be kind in the booth."
  end

  test "the continue notice document still has its own title" do
    terms = published_document(title: "Studio Terms", body: "<p>Be kind in the booth.</p>")

    render partial: "recording_studio_terms_and_conditions/published_terms/document",
           locals: { terms: terms, preview_badge: nil }

    assert_equal ["Studio Terms"], heading_texts(rendered)
    assert_includes rendered, version_date(terms)
    assert_includes rendered, "Be kind in the booth."
  end

  private

  def published_document(title:, body:)
    Struct.new(:id, :title, :body, :created_at).new(
      SecureRandom.uuid,
      title,
      body,
      Time.zone.parse("2026-12-17 15:00:00")
    )
  end

  def version_date(terms)
    terms.created_at.in_time_zone.strftime("%e %b %Y").squish
  end

  def heading_texts(html)
    Nokogiri::HTML.fragment(html).css("h1, h2, h3").map { |node| node.text.strip }
  end
end
