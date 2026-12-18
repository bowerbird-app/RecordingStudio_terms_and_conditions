# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  # Reads live and scheduled documents for the first Terms library.
  # An empty library still returns found=true so the gate does not create one.
  class PublicationQuery
    SQL_PATH = File.expand_path("publication_query.sql", __dir__)

    class << self
      def snapshot(now)
        result = read(now)
        return [false, []] if result.rows.empty?

        [true, candidates(result)]
      end

      private

      def read(now)
        Terms.connection.exec_query(bound_sql(now), "Terms live catalog")
      end

      def bound_sql(now)
        Terms.sanitize_sql_array([statement, Library.name, publishable_type, Terms.name, now])
      end

      def statement
        @statement ||= format(
          File.read(SQL_PATH),
          recordings: quote_table(RecordingStudio::Recording.table_name),
          libraries: quote_table(Library.table_name),
          terms: quote_table(Terms.table_name),
          publishables: quote_table(RecordingStudioPublishable::Publishable.table_name),
          kept: RecordingStudio.kept_sql("child"),
          kept_terms: RecordingStudio.kept_sql("terms_recordings"),
          kept_root: RecordingStudio.kept_sql("root_recordings")
        )
      end

      def candidates(result)
        result.rows.filter_map { |values| candidate(result.columns.zip(values).to_h) }
      end

      def candidate(data)
        return if data["recording_id"].blank?

        LiveCatalog::Candidate.new(
          recording_id: data["recording_id"].to_s,
          terms_id: data["terms_id"].to_s,
          kind: data["kind"].to_s,
          created_at: cast_time(data["recording_created_at"]),
          publish_at: cast_time(data["publish_at"]),
          unpublish_at: cast_time(data["unpublish_at"])
        )
      end

      def cast_time(value)
        return if value.blank?

        RecordingStudio::Recording.type_for_attribute(:created_at).cast(value)
      end

      def publishable_type
        RecordingStudioPublishable::Publishable.name
      end

      def quote_table(name)
        Terms.connection.quote_table_name(name)
      end
    end
  end
end
