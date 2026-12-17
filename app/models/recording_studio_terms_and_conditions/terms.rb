# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  class Terms < ApplicationRecord
    self.table_name = "recording_studio_terms_and_conditions_terms"

    DEFAULT_KIND = "terms_and_condition"
    KIND_TERMS = "terms_and_condition"
    KIND_PRIVACY = "privacy_policy"
    KINDS = [KIND_TERMS, KIND_PRIVACY].freeze
    CLICKWRAP_KINDS = [KIND_TERMS].freeze
    KIND_LABEL_KEYS = {
      KIND_TERMS => "kinds.terms",
      KIND_PRIVACY => "kinds.privacy"
    }.freeze
    private_constant :KIND_LABEL_KEYS
    PUBLIC_PATHS = {
      KIND_TERMS => "/terms/:uuid/:slug",
      KIND_PRIVACY => "/privacy/:uuid/:slug"
    }.freeze

    recording_studio_recordable label: "Terms",
                                root: false,
                                allowed_parent_types: ["RecordingStudioTermsAndConditions::Library"]
    RecordingStudio.enable_capability(:accessible, on: self) if defined?(RecordingStudioAccessible)

    if defined?(RecordingStudio::Capabilities::TermsAndConditions)
      include RecordingStudio::Capabilities::TermsAndConditions.to
    end

    attribute :kind, :string, default: DEFAULT_KIND

    before_validation :normalize_kind
    validates :title, :body, presence: true
    validates :kind, inclusion: { in: KINDS }

    if defined?(RecordingStudio::Capabilities::Publishable)
      include RecordingStudio::Capabilities::Publishable.to(
        public_controller: "recording_studio_terms_and_conditions/published_terms",
        public_action: :show,
        public_layout: "recording_studio/default_layout",
        path: "/terms/:uuid/:slug",
        schedule: true,
        seo: false
      )
    end

    def self.kind_select_options
      KINDS.map { |kind| [kind_label_for(kind), kind] }
    end

    def self.normalize_kind(value)
      value.to_s.presence || DEFAULT_KIND
    end

    def self.clickwrap?(kind)
      CLICKWRAP_KINDS.include?(normalize_kind(kind))
    end

    def self.kind_label_for(value)
      kind = normalize_kind(value)
      key = KIND_LABEL_KEYS[kind]
      return kind if key.nil?

      Copy.t(key)
    end

    def kind_label
      self.class.kind_label_for(kind)
    end

    def privacy_policy?
      kind == KIND_PRIVACY
    end

    def terms_and_condition?
      kind == KIND_TERMS
    end

    def public_path_template
      PUBLIC_PATHS.fetch(kind, PUBLIC_PATHS.fetch(DEFAULT_KIND))
    end

    def published_url
      url = super
      return url if url.blank? || !privacy_policy?

      url.sub("/terms/", "/privacy/")
    end

    private

    def normalize_kind
      self.kind = self.class.normalize_kind(kind)
    end
  end
end
