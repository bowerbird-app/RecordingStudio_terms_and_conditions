# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  # Document views registered on Flatpack's page nav for one Terms recording.
  module DocumentNavHelper
    DOCUMENT_NAV = [
      [:current, "Current"],
      [:edit, "Edit"],
      [:changes, "Unreleased changes"],
      [:history, "Agreement history"]
    ].freeze

    def terms_document_page(recording, terms, current:, subtitle: :kind)
      terms_page_nav(
        title: terms.title,
        subtitle: subtitle == :kind ? terms_document_subtitle(terms) : subtitle,
        back_url: admin_terms_path,
        back_label: "Terms",
        layout_heading: true
      )
      terms_document_nav(recording, current: current)
    end

    def terms_document_nav(recording, current:)
      return unless recording
      return unless respond_to?(:register_page_nav)

      waiting = terms_unreleased_count(recording)
      DOCUMENT_NAV.each do |key, label|
        register_page_nav(
          component: terms_document_nav_button(recording, key, label, current: current, waiting: waiting),
          role: key == current ? :primary : :secondary
        )
      end
      nil
    end

    def terms_register_nav(label, href, role:, icon: nil)
      return unless respond_to?(:register_page_nav)

      register_page_nav(label, href, role: role, icon: icon)
    end

    # Kind sits under the title only when the two strings differ.
    def terms_document_subtitle(terms)
      label = terms&.kind_label.to_s.strip
      title = terms&.title.to_s.strip
      return if label.blank? || label.casecmp?(title)

      label
    end

    def terms_release_hold(recording)
      return Copy.t("errors.unchanged") if Outline.changes(recording).empty?

      headings = terms_empty_section_headings(recording)
      return if headings.empty?

      Copy.t("errors.empty_sections", headings: headings.join(", "))
    end

    def terms_current_agreement_count(recording)
      return unless recording && Outline.live?(recording)

      AgreementHistory.count_for(recording.recordable_id)
    end

    def terms_change_heading(change)
      kind = change.kind == "section" ? "Section" : "Clause"
      number = change.number || change.previous_number
      "#{kind} #{number} #{change.status}"
    end

    private

    def terms_document_nav_button(recording, key, label, current:, waiting:)
      button = FlatPack::Button::Component.new(
        text: label,
        href: terms_document_nav_path(recording, key),
        style: key == current ? :secondary : :ghost,
        size: :sm,
        current: key == current
      )
      terms_document_nav_badge(button, waiting) if key == :changes && waiting
      button
    end

    def terms_document_nav_badge(button, waiting)
      badge = FlatPack::Badge::Component.new(text: waiting.to_s, style: :warning, size: :xs)
      button.with_trailing { render(badge) }
    end

    def terms_document_nav_path(recording, key)
      case key
      when :current then admin_term_path(recording)
      when :edit then admin_term_sections_path(recording)
      when :changes then changes_admin_term_path(recording)
      when :history then admin_term_users_path(recording)
      end
    end

    def terms_unreleased_count(recording)
      @terms_unreleased_counts ||= {}
      id = recording.id
      return @terms_unreleased_counts[id] if @terms_unreleased_counts.key?(id)

      changes = Outline.changes(recording)
      @terms_unreleased_counts[id] = changes.any? ? changes.size : nil
    end

    def terms_empty_section_headings(recording)
      Outline.sections(recording).filter_map do |section|
        next if section.clauses.any?

        section.heading.presence || section.number
      end
    end
  end
end
