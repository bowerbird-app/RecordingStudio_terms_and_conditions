# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module Admin
    module AccessibleTermsQuery
      def terms_scope
        RecordingStudio::Recording.where(recordable_type: Terms.name, trashed_at: nil)
                                  .preload(:recordable)
                                  .order(updated_at: :desc)
      end

      def terms_parent_root
        RecordingStudioTermsAndConditions.library_root(actor: current_admin_actor)
      end
    end

    class BaseController < RecordingStudioTermsAndConditions::ApplicationController
      include ::Pagy::Backend
      include TablePage
      include AccessibleTermsQuery
      include RecordingStudioAdmin::AdminActionAuditing if defined?(RecordingStudioAdmin::AdminActionAuditing)

      before_action :authenticate_user!, raise: false
      before_action :require_admin_access!

      private

      def require_admin_access!
        return if admin_authorized?(:view)

        refuse_admin_action!
      end

      def require_admin_write_access!
        return if admin_authorized?(:admin)

        refuse_admin_action!
      end

      def admin_authorized?(role)
        return false unless defined?(RecordingStudioAccessible) && defined?(RecordingStudioAdmin)

        actor = current_admin_actor
        access_recording = recording_studio_admin_context&.access_recording
        return false if actor.blank? || access_recording.blank?

        RecordingStudioAccessible.authorized?(
          actor: actor,
          recording: access_recording,
          role: role
        )
      end

      def recording_studio_admin_context
        return unless defined?(RecordingStudioAdmin::Context)

        @recording_studio_admin_context ||= RecordingStudioAdmin::Context.new(
          params: params.to_unsafe_h,
          current_actor: current_admin_actor,
          controller: self,
          routes: self,
          view_context: view_context
        )
      end
      alias admin_context recording_studio_admin_context

      def authorize_terms_resource!(action = nil, record: nil)
        return require_admin_write_access! unless defined?(RecordingStudioAdmin)

        authorize_registered_terms_resource!(action || terms_resource_action, record)
      end

      def authorize_registered_terms_resource!(action, record)
        RecordingStudioAdmin.authorize_resource!(
          key: "terms",
          action: action,
          context: recording_studio_admin_context,
          record: record,
          audit: true,
          audit_action: action_name
        )
      rescue RecordingStudioAdmin::AuthorizationFailed, RecordingStudioAdmin::DefinitionNotFound
        refuse_admin_action!
      end

      def refuse_admin_action!
        render plain: Copy.t("errors.not_allowed", default: "You're not allowed to do this action"),
               status: :forbidden
      end

      def terms_resource_action
        case action_name
        when "create" then :new
        when "update", "release" then :edit
        else action_name.to_sym
        end
      end

      def current_admin_actor
        return current_user if respond_to?(:current_user)

        Current.actor if defined?(Current)
      end

      def terms_recording
        @terms_recording ||= RecordingStudio::Recording.find_by!(
          id: params[:term_id] || params[:id],
          recordable_type: Terms.name,
          trashed_at: nil
        )
      end
    end
  end
end
