# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module PublishedHeadTagsHelper
    def terms_published_head_tags
      return "".html_safe unless respond_to?(:publishable_head_tags)
      return "".html_safe unless publishable_head_tags_accepts_layout_slots?

      publishable_head_tags(layout_slots: true)
    rescue ArgumentError
      "".html_safe
    end

    def publishable_head_tags_accepts_layout_slots?
      method(:publishable_head_tags).parameters.any? { |kind, name| kind != :keyrest && name == :layout_slots }
    rescue NameError
      false
    end
  end
end
