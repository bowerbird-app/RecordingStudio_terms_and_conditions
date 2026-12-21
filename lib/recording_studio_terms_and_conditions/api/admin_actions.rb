# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  module Api
    module AdminActions # rubocop:disable Metrics/ModuleLength
      module_function

      # rubocop:disable Layout/LineLength, Metrics/AbcSize, Metrics/MethodLength
      def definitions
        {
          terms_documents: entry(:get, Documents, "List terms documents", "List Terms documents.",
                                 description: documents_description,
                                 fields: {
                                   kind: string_field("Optional kind filter", required: false, enum: %w[terms_and_condition privacy_policy])
                                 }),
          terms_create: entry(:post, Create, "Create terms document", "Create a Terms document.",
                              role: :view, include_terms_id: false, description: create_description, fields: create_fields),
          terms_update: entry(:post, Update, "Update terms document", "Update a Terms document.",
                              role: :view, description: update_description, fields: update_fields),
          terms_outline: entry(:get, OutlineAction, "Show terms outline", "Read the numbered outline.",
                               description: outline_description),
          terms_section: entry(:get, SectionAction, "Show terms section", "Read one section.",
                               description: section_description, fields: {
                                 section_id: string_field("Section id")
                               }),
          terms_clause: entry(:get, ClauseAction, "Show terms clause", "Read one clause.",
                              description: clause_description, fields: {
                                clause_id: string_field("Clause id")
                              }),
          terms_changes: entry(:get, Changes, "List terms changes", "Changes since the live release.",
                               description: changes_description),
          terms_preview: entry(:get, Preview, "Preview terms document", "Full text the next release would publish.",
                               description: preview_description, fields: {
                                 title: string_field("Optional title for the next release", required: false)
                               }),
          terms_add_section: entry(:post, AddSection, "Add terms section", "Add a section.",
                                   role: :view, description: add_section_description, fields: {
                                     heading: string_field("Section heading")
                                   }),
          terms_edit_section: entry(:post, EditSection, "Edit terms section", "Edit a section heading.",
                                    role: :view, description: edit_section_description, fields: {
                                      section_id: string_field("Section id"),
                                      heading: string_field("Section heading")
                                    }),
          terms_move_section: entry(:post, MoveSection, "Move terms section", "Move a section.",
                                    role: :view, description: move_section_description, fields: {
                                      section_id: string_field("Section id"),
                                      to_index: index_field
                                    }),
          terms_remove_section: entry(:post, RemoveSection, "Remove terms section", "Remove a section.",
                                      role: :view, description: remove_section_description, fields: {
                                        section_id: string_field("Section id")
                                      }),
          terms_add_clause: entry(:post, AddClause, "Add terms clause", "Add a clause.",
                                  role: :view, description: add_clause_description, fields: {
                                    section_id: string_field("Section id"),
                                    body: string_field("Clause text")
                                  }),
          terms_edit_clause: entry(:post, EditClause, "Edit terms clause", "Edit a clause.",
                                   role: :view, description: edit_clause_description, fields: {
                                     clause_id: string_field("Clause id"),
                                     body: string_field("Clause text")
                                   }),
          terms_move_clause: entry(:post, MoveClause, "Move terms clause", "Move a clause.",
                                   role: :view, description: move_clause_description, fields: {
                                     clause_id: string_field("Clause id"),
                                     to_index: index_field,
                                     section_id: string_field("Section id when the clause changes section",
                                                              required: false)
                                   }),
          terms_remove_clause: entry(:post, RemoveClause, "Remove terms clause", "Remove a clause.",
                                     role: :view, description: remove_clause_description, fields: {
                                       clause_id: string_field("Clause id")
                                     }),
          terms_release: entry(:post, Release, "Release terms document", "Release the current outline.", role: :view, fields: {
                                 title: string_field("Title stored on the released version", required: false)
                               }, description: release_description),
          terms_update_publishing: entry(:post, UpdatePublishing, "Update terms publishing",
                                         "Update search and share fields.",
                                         role: :view, description: update_publishing_description,
                                         fields: publishing_fields)
        }.freeze
      end
      # rubocop:enable Layout/LineLength, Metrics/AbcSize, Metrics/MethodLength

      def create_fields
        {
          title: string_field("Document title"),
          kind: string_field("terms_and_condition or privacy_policy", enum: %w[terms_and_condition privacy_policy]),
          body: string_field("Starting copy. Seeded into sections and clauses.")
        }
      end

      def update_fields
        {
          title: string_field("Document title"),
          body: string_field("Document body. Only when the document has no outline.", required: false)
        }
      end

      PUBLISHING_FIELD_COPY = {
        seo_title: "Search title. Leave out to keep it. Empty clears it.",
        seo_description: "Search description. Leave out to keep it. Empty clears it.",
        canonical_url: "Preferred public URL. Leave out to keep it. Empty clears it.",
        meta_robots: "Search robots value. Leave out to keep it. Empty clears it.",
        social_title: "Share title. Leave out to keep it. Empty clears it.",
        social_description: "Share description. Leave out to keep it. Empty clears it.",
        social_image_attachment_recording_id: "Share image id. Leave out to keep it. Empty clears it."
      }.freeze

      def publishing_fields
        PUBLISHING_FIELD_COPY.transform_values { |description| string_field(description, required: false) }
      end

      def documents_description
        "Lists Terms and Privacy Policy documents. Each document is one lineage of legal copy. " \
          "Pass kind to keep only that type."
      end

      def create_description
        "Creates a Terms or Privacy Policy document and seeds its outline. Needs an admin. " \
          "The document is the legal copy people agree to. One lineage per kind. " \
          "Refuses if that kind already exists. Pass title, kind, and body. " \
          "Edit sections and clauses, then release."
      end

      def update_description
        "Updates a Terms document with no outline. Needs an admin. " \
          "A rename of an outlined document is refused for now. Pass terms_id of the document. " \
          "A document with an outline is edited as sections and clauses, then released."
      end

      def outline_description
        "Reads the numbered outline of a Terms document, including unreleased draft text. " \
          "Needs an admin. Pass terms_id of the document."
      end

      def section_description
        "Reads one section of a Terms document, including unreleased draft text. Needs an admin. " \
          "Pass terms_id and section_id. The section must already exist."
      end

      def clause_description
        "Reads one clause of a Terms document, including unreleased draft text. Needs an admin. " \
          "Pass terms_id and clause_id. The clause must already exist."
      end

      def changes_description
        "Lists outline changes since the live release of a Terms document. Needs an admin. " \
          "Pass terms_id of the document."
      end

      def preview_description
        "Shows the full text the next release would publish, including unreleased draft text. Needs an admin. " \
          "Pass terms_id. Optional title is used only in the preview."
      end

      def add_section_description
        "Adds a section to a Terms document outline. Needs an admin. " \
          "Pass terms_id and heading. The document must already exist."
      end

      def edit_section_description
        "Edits a section heading. Needs an admin. Pass terms_id, section_id, and heading. " \
          "The section must already exist."
      end

      def move_section_description
        "Moves a section among its siblings. Needs an admin. Pass terms_id, section_id, and to_index. " \
          "The section must already exist."
      end

      def remove_section_description
        "Removes a section from a Terms document. Needs an admin. Pass terms_id and section_id. " \
          "The section must already exist."
      end

      def add_clause_description
        "Adds a clause under a section. Needs an admin. Pass terms_id, section_id, and body. " \
          "The section must already exist."
      end

      def edit_clause_description
        "Edits a clause's text. Needs an admin. Pass terms_id, clause_id, and body. The clause must already exist."
      end

      def move_clause_description
        "Moves a clause among its siblings, or to another section. Needs an admin. " \
          "Pass terms_id, clause_id, and to_index. " \
          "Pass section_id when the clause changes section. The clause must already exist."
      end

      def remove_clause_description
        "Removes a clause. Needs an admin. Pass terms_id and clause_id. The clause must already exist."
      end

      def release_description
        "Releases the current outline as the live version on the same document. Needs an admin. " \
          "People who already agreed must agree again. Refuses when nothing has changed, " \
          "or when a section has no clauses. Pass terms_id. Title is optional. " \
          "The document must already exist, with sections and clauses ready."
      end

      def update_publishing_description
        "Updates search and share fields on a Terms or Privacy Policy document. Needs an admin. " \
          "Pass terms_id. Leave a field out to keep the current value. An empty value clears it. " \
          "This does not release the outline, change the public URL, or publish the document."
      end

      def entry(verb, handler, title, summary, role: :view, fields: {}, description: nil, include_terms_id: true) # rubocop:disable Metrics/ParameterLists
        {
          http_verb: verb,
          handler: handler,
          title: title,
          summary: summary,
          description: description || summary,
          required_role: role,
          fields: with_terms_id(fields, include_terms_id: include_terms_id)
        }.freeze
      end

      def with_terms_id(fields, include_terms_id: true)
        return fields unless include_terms_id

        fields.merge(terms_id: string_field("ID of the Terms document.", required: false))
      end

      def string_field(description, required: true, enum: nil)
        field = { type: :string, required: required, allow_blank: !required, description: description }
        field[:enum] = enum if enum
        field
      end

      def index_field
        { type: :integer, required: true, description: "Zero-based position among its siblings" }
      end
    end
  end
end
