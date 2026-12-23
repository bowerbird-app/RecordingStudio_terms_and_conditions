# frozen_string_literal: true

require "cgi"
require "pathname"

module RecordingStudioTermsAndConditions
  class AcceptancesController < ApplicationController
    before_action :authenticate_user!, raise: false

    def show
      load_acceptance_context
      @return_to = safe_return_path(stored_location_for(:user))
    end

    def create
      load_acceptance_context
      @return_to = safe_return_path(params[:return_to])
      return reject_agreement(Copy.t("flashes.no_live_terms")) if documents_to_accept.blank?

      accept_current_terms!
    end

    private

    def load_acceptance_context
      @pending_terms = RecordingStudioTermsAndConditions.pending_published_list(current_actor)
      @terms = @pending_terms.first || RecordingStudioTermsAndConditions.current_published_for
      @already_accepted = @pending_terms.empty? && @terms.present?
      @reaccepting = RecordingStudioTermsAndConditions.reaccepting?(current_actor)
    end

    def reject_agreement(message)
      flash.now[:alert] = message
      @already_accepted = false
      render :show, status: :unprocessable_entity
    end

    def accept_current_terms!
      documents_to_accept.each do |terms|
        RecordingStudioTermsAndConditions.accept!(current_actor, terms, continue_notice_provenance)
      end
      drop_consumed_return_to
      redirect_to next_path_after_acceptance
    rescue RecordingStudioTermsAndConditions::NotLive
      reject_agreement(Copy.t("flashes.not_live"))
    end

    def documents_to_accept
      list = @pending_terms.presence || Array(@terms).compact
      list.uniq { |terms| [terms.class.name, terms.id] }
    end

    def continue_notice_provenance
      provenance = { "source" => "continue_notice" }
      return provenance unless RecordingStudioTermsAndConditions.configuration.capture_request_provenance

      provenance.merge(
        "ip" => request.remote_ip.to_s,
        "user_agent" => request.user_agent.to_s
      )
    end

    def next_path_after_acceptance
      @return_to.presence || main_app.root_path
    end

    # Flatpack copies a leftover safe return_to onto the next same-origin redirect.
    # Continue already applied or rejected that value.
    def drop_consumed_return_to
      consumed_return_to_hashes.each do |hash|
        hash.delete("return_to")
        hash.delete(:return_to)
      end
    end

    def consumed_return_to_hashes
      [
        request.request_parameters,
        request.query_parameters,
        request.parameters,
        request.env["rack.request.form_hash"],
        request.env["rack.request.query_hash"]
      ].grep(Hash)
    end

    def safe_return_path(location)
      path = url_from(location)
      return if path.blank? || unsafe_return_path?(path) || agree_path?(path)

      path
    end

    def unsafe_return_path?(path)
      decoded = CGI.unescape(URI.parse(path.to_s).path.to_s)
      decoded.include?("//") || decoded.include?("\\") ||
        CGI.unescape(path.to_s).match?(/[[:cntrl:]]/) || decoded.start_with?("/javascript:")
    rescue URI::InvalidURIError
      true
    end

    def agree_path?(path)
      decoded = CGI.unescape(URI.parse(path.to_s).path.to_s)
      location = Pathname.new(decoded).cleanpath.to_s.chomp("/")
      location.casecmp?(acceptance_path.chomp("/"))
    rescue URI::InvalidURIError
      false
    end

    def current_actor
      return current_user if respond_to?(:current_user)

      Current.actor if defined?(Current)
    end
  end
end
