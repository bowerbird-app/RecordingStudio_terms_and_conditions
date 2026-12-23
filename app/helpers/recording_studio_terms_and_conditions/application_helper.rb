# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module ApplicationHelper
    include AgreeHelper
    include ContinueNoticeHelper
    include DocumentNavHelper
    include OutlineHelper
    include PublishedHeadTagsHelper
    include TablePaginationHelper
    include TermsDateHelper

    TERMS_BODY_PLACEHOLDER = "Write the terms people will agree to."
    TERMS_BODY_EDITOR_OPTIONS = {
      preset: :content,
      format: :html,
      toolbar: :standard,
      placeholder: TERMS_BODY_PLACEHOLDER
    }.freeze

    def terms_page_nav(title:, back_url: nil, back_label: "Back", subtitle: nil, layout_heading: false)
      assign_terms_page_heading(title, subtitle, layout_heading)
      assign_terms_page_back(back_url, back_label)

      return unless respond_to?(:flat_pack_page_nav)

      kwargs = { round: true, style: :default }
      kwargs[:back_href] = back_url if back_url.present?
      kwargs[:back_tooltip] = back_label if back_label.present?
      flat_pack_page_nav(**kwargs)
    end

    def terms_skip_page_nav
      content_for(:skip_page_nav, "1")
    end

    def assign_terms_page_heading(title, subtitle, layout_heading)
      content_for(:title, title) if title.present?
      content_for(:subtitle, subtitle) if subtitle.present?
      content_for(:layout_heading, "1") if layout_heading
    end

    def assign_terms_page_back(back_url, back_label)
      content_for(:page_nav_back_url, back_url) if back_url.present?
      content_for(:page_nav_back_label, back_label) if back_label.present?
    end

    def terms_publishable_edit_path(recording)
      return unless recording && respond_to?(:recording_studio_publishable)

      recording_studio_publishable.edit_recording_publishable_path(recording_id: recording.id)
    end

    def terms_has_outline?(recording)
      recording.present? && Outline.sections(recording).any?
    end

    def terms_publishable_quick_actions(recording)
      return unless recording
      return unless defined?(RecordingStudioPublishable::QuickActions::Component)

      ensure_terms_publishable_child(recording)
      render RecordingStudioPublishable::QuickActions::Component.new(recording: recording)
    end

    def ensure_terms_publishable_child(recording)
      return unless defined?(RecordingStudioPublishable::Services::Publishables::EnsureChild)

      actor = (current_user if respond_to?(:current_user))
      actor ||= Current.actor if defined?(Current)
      RecordingStudioPublishable::Services::Publishables::EnsureChild.call(
        parent_recording: recording,
        actor: actor
      )
    end

    def terms_public_url(terms)
      terms.try(:published_url)
    end

    def terms_admin_hub_path
      if defined?(RecordingStudioAdmin)
        RecordingStudioAdmin.configuration.default_mount_path.presence || "/admin"
      else
        admin_terms_path
      end
    end

    def terms_body(text)
      html = text.to_s
      sanitized = if defined?(FlatPack::RichTextSanitizer)
                    FlatPack::RichTextSanitizer.sanitize(html)
                  else
                    sanitize(html)
                  end

      return simple_format(html) unless html.include?("<")

      sanitized.html_safe
    end

    def terms_content(text)
      body = terms_body(text)
      return if body.blank?

      render(FlatPack::Content::Component.new) { body }
    end

    def terms_body_editor(value:)
      render FlatPack::TextArea::Component.new(
        name: "terms[body]",
        value: value,
        label: "Body",
        required: true,
        placeholder: TERMS_BODY_PLACEHOLDER,
        rich_text: true,
        rich_text_options: TERMS_BODY_EDITOR_OPTIONS
      )
    end
  end
end
