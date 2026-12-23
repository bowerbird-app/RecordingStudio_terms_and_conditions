# frozen_string_literal: true

require "test_helper"

class TermsPublishedHeadTagsHelperTest < ActionView::TestCase
  include RecordingStudioTermsAndConditions::ApplicationHelper

  test "published head tags pass layout_slots when the helper accepts it" do
    called = nil
    define_singleton_method(:publishable_head_tags) do |layout_slots: false|
      called = layout_slots
      "slot-tags".html_safe
    end

    assert_equal "slot-tags", terms_published_head_tags
    assert_equal true, called
  end

  test "published head tags stay blank when the helper is missing" do
    define_singleton_method(:respond_to?) do |name, include_all = false|
      return false if name.to_sym == :publishable_head_tags

      super(name, include_all)
    end

    assert_equal "", terms_published_head_tags
  end

  test "published head tags stay blank when layout_slots is not accepted" do
    define_singleton_method(:publishable_head_tags) { "full-tags".html_safe }

    assert_equal "", terms_published_head_tags
  end

  test "published head tags stay blank when layout_slots raises" do
    define_singleton_method(:publishable_head_tags) do |layout_slots:|
      raise ArgumentError, "unknown keyword: layout_slots" if layout_slots
    end

    assert_equal "", terms_published_head_tags
  end
end
