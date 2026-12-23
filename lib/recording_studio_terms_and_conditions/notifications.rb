# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module Notifications
    TYPE_KEY = :terms_reacceptance
    RECIPIENT_SCOPE = :terms_reaccepting_actors
    LATCH = :recording_studio_terms_reacceptance_notifications
    TYPE_OPTIONS = {
      category: :terms, icon: :document_text, default_channels: [:in_app],
      available_channels: %i[in_app email], allowed_cadences: [:individual],
      default_cadence: :individual, required_cadence: :individual, scope: :global,
      audience: :user, params: [],
      label_key: "recording_studio.terms_and_conditions.notifications.reacceptance.label",
      description_key: "recording_studio.terms_and_conditions.notifications.reacceptance.description",
      title_key: "recording_studio.terms_and_conditions.notifications.reacceptance.title",
      body_key: "recording_studio.terms_and_conditions.notifications.reacceptance.body",
      trigger_key: "recording_studio.terms_and_conditions.notifications.reacceptance.trigger"
    }.freeze

    class << self
      def install!
        return unless defined?(RecordingStudioNotifications)

        register!
        subscribe!
      end

      def acceptance_path
        NotificationsPath.call
      end

      def reaccepting_actors(context)
        recording = context.recording
        terms = context.notifiable
        return [] if recording.blank? || terms.blank?

        persisted_actors(
          RecordingStudioTermsAndConditions.reaccepting_actors_for(
            recording_id: recording.id,
            terms_id: terms.id
          )
        )
      end

      def deliver(payload)
        return unless defined?(RecordingStudioNotifications)

        recording_id, terms_id = ids_from(payload)
        enqueue(recording_id, terms_id) if notify?(recording_id, terms_id)
      rescue StandardError => e
        report_failure(e)
      end

      def idempotency_key(terms_id)
        "#{TYPE_KEY}:#{terms_id}"
      end

      private

      def register!
        RecordingStudioNotifications.register_notification_type(TYPE_KEY, **TYPE_OPTIONS)
        RecordingStudioNotifications.register_recipient_scope(RECIPIENT_SCOPE) do |context|
          reaccepting_actors(context)
        end
      end

      def subscribe!
        hooks = RecordingStudio.configuration.hooks
        return if hooks.registered?(LATCH)

        hooks.on(LATCH) { true }
        Published.subscribe { |event| deliver(event.payload) }
      end

      def ids_from(payload)
        data = payload.to_h.with_indifferent_access
        [data[:recording_id], data[:terms_id]]
      end

      def notify?(recording_id, terms_id)
        return false if recording_id.blank? || terms_id.blank?

        RecordingStudioTermsAndConditions.reaccepting_actors_for(
          recording_id: recording_id,
          terms_id: terms_id
        ).any?
      end

      def enqueue(recording_id, terms_id)
        recording = RecordingStudio::Recording.find_by(id: recording_id)
        terms = Terms.find_by(id: terms_id)
        return if recording.blank? || terms.blank?

        RecordingStudioNotifications.notify_fan_out(**fan_out_attributes(recording, terms, terms_id))
      end

      def fan_out_attributes(recording, terms, terms_id)
        {
          recipient_scope: RECIPIENT_SCOPE, notification_type: TYPE_KEY,
          recording: recording, notifiable: terms, url: acceptance_path,
          params: {},
          idempotency_key: idempotency_key(terms_id)
        }
      end

      def persisted_actors(pairs)
        pairs.group_by(&:first).flat_map do |actor_type, grouped|
          klass = actor_type.to_s.safe_constantize
          next [] unless klass.respond_to?(:where)

          klass.where(id: grouped.map(&:last)).to_a
        end
      end

      def report_failure(error)
        message = "#{error.class}: #{error.message}"
        if defined?(Rails) && Rails.logger
          Rails.logger.error("[RecordingStudioTermsAndConditions] terms notification failed: #{message}")
        end
        Rails.error.report(error, handled: true) if defined?(Rails) && Rails.respond_to?(:error) && Rails.error
      end
    end
  end

  module NotificationsPath
    module_function

    def call
      Engine.routes.url_helpers.acceptance_path(script_name: mount_script_name)
    rescue StandardError
      "#{mount_script_name}/acceptance"
    end

    def mount_script_name
      mounted_engine_path.presence || configuration_mount_path
    end

    def mounted_engine_path
      return unless defined?(Rails) && Rails.application&.routes

      Rails.application.routes.routes.each do |route|
        path = route.path.spec.to_s.sub("(.:format)", "")
        return path if mounted_engine?(route) && path.start_with?("/")
      end
      nil
    end

    def mounted_engine?(route)
      app = route.app if route.respond_to?(:app)
      app = app.app if app.respond_to?(:app)
      app == Engine
    end

    def configuration_mount_path
      RecordingStudioTermsAndConditions.configuration.mount_path.presence ||
        "/recording_studio_terms_and_conditions"
    end
  end
end
