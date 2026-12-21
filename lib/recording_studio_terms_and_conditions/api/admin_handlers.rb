# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module Api
    module AdminGate
      module_function

      FORBIDDEN = "You're not allowed to do this action"

      def forbidden
        Copy.t("errors.not_allowed", default: FORBIDDEN)
      end

      def authorize!(context, role)
        return if context.access_grant&.authorized?(
          recording: RecordingStudioAccessible.admin_root,
          role: role
        )

        raise RecordingStudioApi::AuthorizationError, forbidden
      end
    end

    module AdminPayload
      module_function

      PUBLISHING_ATTRIBUTES = %i[
        seo_title
        seo_description
        canonical_url
        meta_robots
        social_title
        social_description
        social_image_attachment_recording_id
      ].freeze

      def document(recording)
        {
          id: recording.id.to_s,
          title: recording.recordable.title,
          kind: recording.recordable.kind,
          live: Outline.live?(recording),
          version_id: recording.recordable_id.to_s,
          unreleased_changes: Outline.unreleased?(recording)
        }.merge(publishing(recording))
      end

      def publishing(recording)
        publishable = recording.try(:current_publishable)
        PUBLISHING_ATTRIBUTES.index_with do |name|
          value = publishable&.public_send(name)
          next value.to_s if name == :social_image_attachment_recording_id && value.present?

          value
        end
      end

      def outline(recording)
        document(recording).merge(sections: Outline.sections(recording).map { |section| section_hash(section) })
      end

      def section_hash(section)
        {
          id: section.id.to_s,
          number: section.number,
          heading: section.heading,
          clauses: section.clauses.map { |clause| clause_hash(clause) }
        }
      end

      def clause_hash(clause)
        { id: clause.id.to_s, number: clause.number, body: clause.body }
      end

      def change_hash(change) # rubocop:disable Metrics/MethodLength
        {
          kind: change.kind,
          status: change.status,
          id: change.id,
          number: change.number,
          previous_number: change.previous_number,
          heading: change.heading,
          previous_heading: change.previous_heading,
          body: change.body,
          previous_body: change.previous_body,
          section_id: change.section_id,
          previous_section_id: change.previous_section_id
        }.compact
      end

      def release_hash(recording)
        document(recording).merge(released: true, body: recording.recordable.body)
      end
    end

    class Documents
      AUTHORING_ROOT_TYPES = %w[Workspace AdminRoot].freeze

      def self.call(context)
        AdminGate.authorize!(context, :view)
        authoring_root!(context)

        library = RecordingStudioTermsAndConditions.library_root
        kind = context.params[:kind].presence
        documents = Outline.children(library, Terms.name).map { |recording| AdminPayload.document(recording) }
        documents.select! { |document| document[:kind] == kind } if kind
        { documents: documents }
      end

      def self.authoring_root!(context)
        type = context.recording&.recordable_type
        return if AUTHORING_ROOT_TYPES.include?(type)

        raise RecordingStudioApi::NotFoundError, "Terms authoring is not available here"
      end
    end

    class Create
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        Documents.authoring_root!(context)
        recording = create_document(context)
        { document: AdminPayload.document(recording), outline: AdminPayload.outline(recording) }
      rescue TermsCreate::KindTaken => e
        raise RecordingStudioApi::InvalidActionInputError, e.message
      end

      def self.create_document(context)
        TermsCreate.call(
          actor: Access.actor_for(context),
          title: context.params[:title],
          kind: context.params[:kind],
          body: context.params[:body]
        )
      end
    end

    class OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        { outline: AdminPayload.outline(terms!(context)) }
      end

      def self.terms!(context)
        recording = context.recording
        return recording if recording&.recordable_type == Terms.name

        found = library_terms(context.params[:terms_id])
        return found if found

        raise RecordingStudioApi::NotFoundError, "Terms not found"
      end

      def self.library_terms(id)
        return if id.blank?

        library = RecordingStudioTermsAndConditions.library_root
        return if library.blank?

        RecordingStudio::Recording.find_by(
          id: id,
          root_recording_id: library.id,
          recordable_type: Terms.name,
          trashed_at: nil
        )
      end
    end

    class SectionAction < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        section = find_section(context)
        { section: AdminPayload.section_hash(section) }
      end
    end

    class ClauseAction < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        clause = find_clause(context)
        { clause: AdminPayload.clause_hash(clause).merge(section_id: clause.recording.parent_recording_id.to_s) }
      end
    end

    class Changes < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        recording = terms!(context)
        {
          unreleased_changes: Outline.unreleased?(recording),
          changes: Outline.changes(recording).map { |change| AdminPayload.change_hash(change) }
        }
      end
    end

    class Preview < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        { preview: Outline.preview(terms!(context), title: context.params[:title]) }
      end
    end

    class AddSection < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        recording = Outline.add_section(terms!(context), heading: context.params[:heading], actor: actor(context))
        { section: located_section(context, recording.id) }
      end
    end

    class EditSection < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        section = find_section(context)
        Outline.edit_section(section.recording, heading: context.params[:heading], actor: actor(context))
        { section: located_section(context, section.id) }
      end
    end

    class MoveSection < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        section = find_section(context)
        Outline.move_section(section.recording, to_index: context.params[:to_index], actor: actor(context))
        { section: located_section(context, section.id) }
      end
    end

    class RemoveSection < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        section = find_section(context)
        Outline.remove_section(section.recording, actor: actor(context))
        { removed: true, id: section.id.to_s }
      end
    end

    class AddClause < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        section = find_section(context)
        recording = Outline.add_clause(section.recording, body: context.params[:body], actor: actor(context))
        { clause: located_clause(context, recording.id) }
      end
    end

    class EditClause < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        clause = find_clause(context)
        Outline.edit_clause(clause.recording, body: context.params[:body], actor: actor(context))
        { clause: located_clause(context, clause.id) }
      end
    end

    class MoveClause < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        clause = find_clause(context)
        destination = section_recording(context)
        Outline.move_clause(
          clause.recording,
          to_index: context.params[:to_index],
          actor: actor(context),
          section_recording: destination
        )
        { clause: located_clause(context, clause.id) }
      end
    end

    class RemoveClause < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        clause = find_clause(context)
        Outline.remove_clause(clause.recording, actor: actor(context))
        { removed: true, id: clause.id.to_s }
      end
    end

    class Release < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        recording = terms!(context)
        released = Outline.release(recording, actor: actor(context), title: context.params[:title])
        { release: AdminPayload.release_hash(released) }
      rescue Outline::Unchanged, Outline::Empty => e
        raise RecordingStudioApi::InvalidActionInputError, e.message
      end
    end

    class OutlineAction
      def self.actor(context)
        Access.actor_for(context)
      end

      def self.find_section(context)
        Outline.find_section!(terms!(context), context.params[:section_id])
      rescue Outline::Missing
        raise RecordingStudioApi::NotFoundError, "Section not found"
      end

      def self.find_clause(context)
        Outline.find_clause!(terms!(context), context.params[:clause_id])
      rescue Outline::Missing
        raise RecordingStudioApi::NotFoundError, "Clause not found"
      end

      def self.section_recording(context)
        return if context.params[:section_id].blank?

        find_section(context).recording
      end

      def self.located_section(context, id)
        AdminPayload.section_hash(Outline.find_section!(terms!(context), id))
      end

      def self.located_clause(context, id)
        clause = Outline.find_clause!(terms!(context), id)
        AdminPayload.clause_hash(clause).merge(section_id: clause.recording.parent_recording_id.to_s)
      end
    end

    class Update < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        { document: AdminPayload.document(write_document(context)) }
      rescue TermsWrite::OutlinePresent => e
        raise RecordingStudioApi::InvalidActionInputError, e.message
      end

      def self.write_document(context)
        recording = terms!(context)
        TermsWrite.call(
          recording: recording,
          actor: actor(context),
          title: context.params[:title],
          body: context.params[:body].nil? ? recording.recordable.body : context.params[:body]
        )
      end
    end

    class UpdatePublishing < OutlineAction
      def self.call(context)
        AdminGate.authorize!(context, :admin)
        recording = terms!(context)
        write_publishing(recording, context)
        { document: AdminPayload.document(recording.reload) }
      end

      def self.write_publishing(recording, context)
        result = RecordingStudioPublishable::Services::Publishables::Update.call(
          parent_recording: recording,
          attributes: publishing_attributes(context),
          actor: actor(context)
        )
        return if result.success?

        raise RecordingStudioApi::InvalidActionInputError, publishing_error(result)
      end

      def self.publishing_attributes(context)
        AdminPayload::PUBLISHING_ATTRIBUTES.each_with_object({}) do |name, attributes|
          next unless context.params.key?(name)

          attributes[name] = context.params[name]
        end
      end

      def self.publishing_error(result)
        result.error.respond_to?(:message) ? result.error.message : result.error.to_s
      end
    end
  end
end
