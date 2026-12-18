# frozen_string_literal: true

require "active_support/current_attributes"

module RecordingStudioTermsAndConditions
  # Remembers one request's live publications and acceptance checks.
  # Rails resets CurrentAttributes between requests. This is not a shared cache.
  class RequestCache < ActiveSupport::CurrentAttributes
    attribute :catalog
    attribute :catalog_until
    attribute :catalog_ready
    attribute :accepted
    attribute :terms_by_id
    attribute :seen_clock

    def self.fresh?(now)
      return false unless current?
      return false unless catalog_ready

      catalog_until.nil? || now < catalog_until
    end

    def self.acceptance_known?(key)
      current? && accepted&.key?(key)
    end

    def self.acceptance_for(key)
      accepted[key]
    end

    def self.remember_acceptance(key, recorded)
      self.accepted = (accepted || {}).merge(key => recorded)
      recorded
    end

    def self.terms_known?(terms_id)
      current? && terms_by_id&.key?(terms_id)
    end

    def self.current?
      seen_clock == LiveCatalog.clock
    end

    def self.remember_terms(loaded)
      self.terms_by_id = (terms_by_id || {}).merge(loaded)
    end
  end
end
