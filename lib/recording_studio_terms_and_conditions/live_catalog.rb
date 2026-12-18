# frozen_string_literal: true

module RecordingStudioTermsAndConditions
  # The live document the gate can accept, without the wording.
  Publication = Data.define(:recording_id, :terms_id, :kind)

  # One query for the shared library's live and scheduled documents.
  # Writes to those tables drop the request memory. A future publish or
  # unpublish time drops it at that instant, so the database stays in charge.
  module LiveCatalog
    WRITE = %r{\A(?:/\*.*?\*/\s*)*(INSERT|UPDATE|DELETE)\b}i
    TABLES = /
      recording_studio_recordings|
      recording_studio_publishable_publishables|
      recording_studio_terms_and_conditions_terms|
      recording_studio_terms_and_conditions_libraries|
      recording_studio_terms_and_conditions_acceptances
    /x
    Candidate = Data.define(:recording_id, :terms_id, :kind, :created_at, :publish_at, :unpublish_at)
    @clock = 0
    @clock_mutex = Mutex.new

    class << self
      def by_kind(now = Time.current)
        return RequestCache.catalog if RequestCache.fresh?(now)

        seen = clock
        found, rows = PublicationQuery.snapshot(now)
        LibraryRoot.recording unless found
        remember(rows, now, seen)
        RequestCache.catalog
      end

      def install!
        return if defined?(@installed) && @installed

        @installed = true
        ActiveSupport::Notifications.subscribe("sql.active_record") do |*args|
          forget_on_write(args.last)
        end
      end

      # A request can restore an earlier CurrentAttributes snapshot when it
      # ends. The snapshot is the memo. This counter is how a write inside
      # the request marks that snapshot stale.
      def clock
        @clock_mutex.synchronize { @clock }
      end

      private

      def forget_on_write(payload)
        sql = payload[:sql].to_s
        return unless WRITE.match?(sql) && TABLES.match?(sql)

        @clock_mutex.synchronize { @clock += 1 }
      end

      def remember(rows, now, seen)
        RequestCache.catalog = choose(rows, now)
        RequestCache.catalog_until = boundary_after(rows, now)
        RequestCache.catalog_ready = true
        RequestCache.accepted = nil
        RequestCache.terms_by_id = nil
        RequestCache.seen_clock = seen
      end

      def choose(rows, now)
        selected = {}
        live_rows(rows, now).each do |row|
          next if Terms::KINDS.exclude?(row.kind)
          next if keep_winner?(selected[row.kind], row)

          selected[row.kind] = row
        end
        selected.transform_values do |row|
          Publication.new(recording_id: row.recording_id, terms_id: row.terms_id, kind: row.kind)
        end
      end

      def live_rows(rows, now)
        rows.select { |row| row.publish_at.nil? || row.publish_at <= now }
            .sort_by { |row| [row.created_at, row.recording_id] }
      end

      def keep_winner?(winner, row)
        winner && (sort_key(row) <=> sort_key(winner)) != 1
      end

      def sort_key(row)
        [row.publish_at || row.created_at, row.created_at]
      end

      def boundary_after(rows, now)
        rows.flat_map { |row| [row.publish_at, row.unpublish_at] }.compact.select { |time| time > now }.min
      end
    end
  end
end
