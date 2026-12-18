# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  class TermsAcceptance # rubocop:disable Metrics/ClassLength
    class << self
      def current_published_for(kind: Terms::DEFAULT_KIND)
        wanted = Terms.normalize_kind(kind)
        return if Terms::KINDS.exclude?(wanted)

        publication = LiveCatalog.by_kind[wanted]
        return if publication.blank?

        load_terms([publication.terms_id])[publication.terms_id]
      end

      def current_published_by_kind
        catalog = LiveCatalog.by_kind
        return {} if catalog.empty?

        loaded = load_terms(catalog.values.map(&:terms_id))
        Terms::KINDS.each_with_object({}) do |kind, map|
          publication = catalog[kind]
          next if publication.blank?

          terms = loaded[publication.terms_id]
          map[kind] = terms if terms
        end
      end

      def accepted?(actor, kind: Terms::DEFAULT_KIND)
        return false if actor.blank?

        wanted = Terms.normalize_kind(kind)
        return false if Terms::KINDS.exclude?(wanted)

        publication = LiveCatalog.by_kind[wanted]
        return false if publication.blank?

        acceptance_recorded?(actor, publication)
      end

      def requires_acceptance?(actor)
        pending_published_list(actor).any?
      end

      def reaccepting?(actor)
        pending_published_list(actor).any? do |terms|
          reaccepting_kind?(actor, terms)
        end
      end

      def reaccepting_actors_for(recording_id:, terms_id:)
        recording, terms = live_current_version(recording_id, terms_id)
        return [] if recording.blank? || terms.blank?
        return [] unless Terms.clickwrap?(terms.kind)

        older_actors_for(recording, terms) - current_actors_for(recording, terms)
      end

      def accepted_any?(actor)
        return false if actor.blank?

        Acceptance.where(
          actor_type: actor.class.base_class.name,
          actor_id: actor.id
        ).exists?
      end

      def pending_published_for(actor)
        pending_published_list(actor).first
      end

      def pending_published_list(actor, *)
        catalog = LiveCatalog.by_kind
        pending = Terms::CLICKWRAP_KINDS.filter_map { |kind| catalog[kind] }
        pending = pending.reject { |publication| actor.present? && acceptance_recorded?(actor, publication) }
        return [] if pending.empty?

        loaded = load_terms(pending.map(&:terms_id))
        pending.filter_map { |publication| loaded[publication.terms_id] }
      end

      def accept!(actor, version, provenance = {})
        raise ArgumentError, "actor is required" if actor.blank?

        recording, terms = resolve_version(version)
        raise ArgumentError, "version must be Terms or a Terms recording" if recording.blank? || terms.blank?
        raise NotLive, Copy.t("errors.not_live") unless live_version?(recording)

        create_receipt!(actor: actor, recording: recording, terms: terms, provenance: provenance)
      end

      private

      def reaccepting_kind?(actor, terms)
        recording = recording_for_terms(terms)
        return false if actor.blank? || recording.blank?

        Acceptance.where(
          actor_type: actor.class.base_class.name,
          actor_id: actor.id,
          terms_recording_id: sibling_terms_recording_ids(recording, kind: terms.kind)
        ).where.not(terms_id: terms.id).exists?
      end

      def live_current_version(recording_id, terms_id)
        recording = terms_recording_for(recording_id, terms_id)
        terms = Terms.find_by(id: terms_id) if recording
        return unless recording && terms && live_current?(recording, terms)

        [recording, terms]
      end

      def terms_recording_for(recording_id, terms_id)
        recording = RecordingStudio::Recording.find_by(id: recording_id)
        return unless recording&.recordable_type == Terms.name && recording.recordable_id == terms_id

        recording
      end

      def live_current?(recording, terms)
        live_recording_ids([recording.id]).include?(recording.id) &&
          latest_live_recording_for(recording, kind: terms.kind)&.id == recording.id
      end

      def older_actors_for(recording, terms)
        actor_pairs(
          Acceptance.where(terms_recording_id: sibling_terms_recording_ids(recording, kind: terms.kind))
                    .where.not(terms_id: terms.id)
        )
      end

      def current_actors_for(recording, terms)
        actor_pairs(Acceptance.where(terms_recording_id: recording.id, terms_id: terms.id))
      end

      def actor_pairs(scope)
        scope.distinct.pluck(:actor_type, :actor_id)
      end

      def create_receipt!(actor:, recording:, terms:, provenance:)
        existing = receipt_for(actor: actor, terms_recording_id: recording.id, terms_id: terms.id)
        return existing if existing

        insert_receipt!(actor: actor, recording: recording, terms: terms, provenance: provenance)
      rescue ActiveRecord::RecordNotUnique
        receipt_for(actor: actor, terms_recording_id: recording.id, terms_id: terms.id) || raise
      end

      def insert_receipt!(actor:, recording:, terms:, provenance:)
        Acceptance.create!(
          actor: actor,
          terms_recording_id: recording.id,
          terms_id: terms.id,
          accepted_at: Time.current,
          body_digest: BodyDigest.call(terms.body),
          provenance: normalize_provenance(provenance)
        )
      end

      def receipt_for(actor:, terms_recording_id:, terms_id:)
        Acceptance.find_by(
          actor_type: actor.class.base_class.name,
          actor_id: actor.id,
          terms_recording_id: terms_recording_id,
          terms_id: terms_id
        )
      end

      def sibling_terms_recording_ids(recording, kind:)
        wanted = Terms.normalize_kind(kind)
        return [] if Terms::KINDS.exclude?(wanted)

        SoleLive.terms_recordings_for(recording, kind: wanted).pluck(:id)
      end

      def latest_live_recording_for(recording, kind:)
        wanted = Terms.normalize_kind(kind)
        return if Terms::KINDS.exclude?(wanted)

        siblings = SoleLive.terms_recordings_for(recording, kind: wanted)
        live_ids = live_recording_ids(siblings)
        return if live_ids.empty?

        siblings.where(id: live_ids).max_by { |candidate| publish_sort_key(candidate) }
      end

      def live_recording_ids(recordings)
        scope = if recordings.is_a?(ActiveRecord::Relation)
                  recordings
                else
                  RecordingStudio::Recording.where(id: recordings)
                end
        table = RecordingStudio::Recording.table_name
        now = Time.current
        scope.where("EXISTS (#{live_parent_sql(table)})", now, now).pluck(:id)
      end

      def live_parent_sql(recordings)
        publishables = "recording_studio_publishable_publishables"
        "SELECT 1 FROM #{recordings} AS publishable_recordings " \
          "INNER JOIN #{publishables} AS publishables ON publishables.id = publishable_recordings.recordable_id " \
          "WHERE publishable_recordings.parent_recording_id = #{recordings}.id " \
          "AND publishable_recordings.recordable_type = 'RecordingStudioPublishable::Publishable' " \
          "AND publishable_recordings.trashed_at IS NULL AND publishables.status = 'published' " \
          "AND (publishables.publish_at IS NULL OR publishables.publish_at <= ?) " \
          "AND (publishables.unpublish_at IS NULL OR publishables.unpublish_at > ?)"
      end

      def keep_existing_recording?(winner, recording)
        winner.present? && (publish_sort_key(recording) <=> publish_sort_key(winner)) != 1
      end

      def publish_sort_key(recording)
        [recording.current_publishable&.publish_at || recording.created_at, recording.created_at]
      end

      def live_version?(recording)
        recording.respond_to?(:currently_published?) && recording.currently_published?
      end

      def resolve_version(version)
        if version.is_a?(RecordingStudio::Recording)
          terms = version.recordable
          return unless terms.is_a?(Terms)

          [version, terms]
        elsif version.is_a?(Terms)
          recording = recording_for_terms(version)
          [recording, version] if recording
        end
      end

      def recording_for_terms(terms)
        return if terms.blank?

        RecordingStudio::Recording.find_by(recordable_type: Terms.name, recordable_id: terms.id) ||
          RecordingStudio::Event.find_by(recordable_type: Terms.name, recordable_id: terms.id)&.recording
      end

      def acceptance_recorded?(actor, publication)
        key = [actor.class.base_class.name, actor.id, publication.recording_id, publication.terms_id]
        return RequestCache.acceptance_for(key) if RequestCache.acceptance_known?(key)

        recorded = Acceptance.exists?(
          actor_type: key[0],
          actor_id: key[1],
          terms_recording_id: key[2],
          terms_id: key[3]
        )
        RequestCache.remember_acceptance(key, recorded)
      end

      def load_terms(terms_ids)
        missing = terms_ids.map(&:to_s).uniq.reject { |terms_id| RequestCache.terms_known?(terms_id) }
        if missing.any?
          found = Terms.where(id: missing).index_by { |terms| terms.id.to_s }
          RequestCache.remember_terms(missing.index_with { |terms_id| found[terms_id] })
        end
        RequestCache.terms_by_id
      end

      def normalize_provenance(provenance)
        return {} if provenance.nil?
        raise ArgumentError, "provenance must be a hash" unless provenance.respond_to?(:to_h)

        provenance.to_h.stringify_keys.except("body_digest", "body_digest_algorithm")
      end
    end
  end # rubocop:enable Metrics/ClassLength
end
