# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module AgreeCopyHelper
    def terms_agree_heading(terms)
      terms&.title.presence || Copy.t("accept.heading_fallback")
    end

    def terms_accept_page_title(_terms = nil, reaccepting: false)
      reaccepting ? Copy.t("accept.updated.terms") : Copy.t("accept.first.terms")
    end

    def terms_users_subtitle(_terms = nil)
      "Released versions, newest first."
    end

    def terms_document(documents)
      Array(documents).find { |doc| doc.try(:terms_and_condition?) } ||
        Array(documents).find { |doc| !doc.try(:privacy_policy?) }
    end

    def privacy_document(documents)
      Array(documents).find { |doc| doc.try(:privacy_policy?) }
    end

    def terms_copy(key, **)
      Copy.t(key, **)
    end
  end
end
