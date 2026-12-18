# frozen_string_literal: true

require "test_helper"

class GateQueryTest < ActiveSupport::TestCase
  setup do
    @actor = User.create!(
      email: "gate-query-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @other = User.create!(
      email: "gate-other-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @actor if defined?(Current)
  end

  test "an accepted gate check is a catalog read and an existence check" do
    recording = publish_live("Accepted")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    RecordingStudioTermsAndConditions::RequestCache.reset

    sample = capture { RecordingStudioTermsAndConditions::Gate.decide(actor: @actor) }

    assert_equal true, sample[:result]
    assert_equal 2, sample[:count]
    assert_equal 1, sample[:sql].count { |sql| sql.include?("Terms live catalog") }
    assert_equal 1, sample[:sql].count { |sql| sql.include?("Acceptance Exists") }
    refute sample[:sql].any? { |sql| sql.include?("Acceptance Load") }
    refute sample[:sql].any? { |sql| sql.include?('terms".*') || sql.include?('."body"') }
  end

  test "a repeated gate check in the same request does no more queries" do
    recording = publish_live("Repeat")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    RecordingStudioTermsAndConditions::RequestCache.reset
    RecordingStudioTermsAndConditions::Gate.decide(actor: @actor)
    ActiveRecord::Base.connection.clear_query_cache

    sample = capture do
      RecordingStudioTermsAndConditions::Gate.decide(actor: @actor)
      RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
      RecordingStudioTermsAndConditions.accepted?(@actor)
      RecordingStudioTermsAndConditions.pending_published_list(@actor)
    end

    assert_equal 0, sample[:count]
  end

  test "historical versions do not add gate queries" do
    recording = publish_live("History")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    RecordingStudioTermsAndConditions::RequestCache.reset
    one = capture { RecordingStudioTermsAndConditions::Gate.decide(actor: @actor) }

    100.times { |index| record_terms(title: "Old #{index}", body: "History #{index}") }
    RecordingStudioTermsAndConditions::RequestCache.reset
    many = capture { RecordingStudioTermsAndConditions::Gate.decide(actor: @actor) }

    assert_equal one[:count], many[:count]
    assert_equal 2, many[:count]
  end

  test "a pending check loads the wording once and a repeat does not" do
    publish_live("Pending")
    RecordingStudioTermsAndConditions::RequestCache.reset

    first = capture { RecordingStudioTermsAndConditions.pending_published_list(@actor) }
    ActiveRecord::Base.connection.clear_query_cache
    second = capture { RecordingStudioTermsAndConditions.pending_published_list(@actor) }

    assert_equal 1, first[:result].size
    assert_equal "Pending", first[:result].first.title
    assert_operator first[:count], :<=, 3
    assert_equal 1, first[:sql].count { |sql| sql.include?("Terms live catalog") }
    refute first[:sql].any? { |sql| sql.include?("Acceptance Load") }
    assert_equal 0, second[:count]
  end

  test "no published terms stays closed and a repeat does not query" do
    terms_library(@actor)
    RecordingStudioTermsAndConditions::RequestCache.reset
    first = capture { RecordingStudioTermsAndConditions.requires_acceptance?(@actor) }
    ActiveRecord::Base.connection.clear_query_cache
    second = capture { RecordingStudioTermsAndConditions.requires_acceptance?(@actor) }

    refute first[:result]
    assert_equal 1, first[:count]
    assert_equal 0, second[:count]
    assert_nil RecordingStudioTermsAndConditions.current_published_for
  end

  test "switching actors does not reuse the other person's acceptance" do
    recording = publish_live("Switch")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    assert RecordingStudioTermsAndConditions.accepted?(@actor)
    refute RecordingStudioTermsAndConditions.accepted?(@other)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@other)
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
  end

  test "accept! clears the request memory" do
    recording = publish_live("Clear")
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)

    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    assert RecordingStudioTermsAndConditions.accepted?(@actor)
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(@actor)
  end

  test "publishing and unpublishing clear the request memory" do
    recording = publish_live("Toggle")
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)

    publish_terms!(recording, slug: "toggle-off-#{SecureRandom.hex(4)}", status: "draft")

    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_nil RecordingStudioTermsAndConditions.current_published_for

    publish_terms!(recording, slug: "toggle-on-#{SecureRandom.hex(4)}")

    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_equal recording.recordable, RecordingStudioTermsAndConditions.current_published_for
  end

  test "editing an unpublished draft keeps the live agreement" do
    recording = publish_live("Frozen", body: "Live wording")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    assert RecordingStudioTermsAndConditions.accepted?(@actor)

    RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(@actor),
      title: "Frozen",
      body: "Draft wording"
    )

    assert RecordingStudioTermsAndConditions.accepted?(@actor)
    assert_equal "Live wording", RecordingStudioTermsAndConditions.current_published_for.body
  end

  test "trashing and restoring the terms recording drops and restores the gate" do
    recording = publish_live("Parent trash")
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_equal recording.recordable, RecordingStudioTermsAndConditions.current_published_for

    recording.update!(trashed_at: Time.current)

    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_nil RecordingStudioTermsAndConditions.current_published_for

    recording.update!(trashed_at: nil)

    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_equal recording.recordable, RecordingStudioTermsAndConditions.current_published_for
  end

  test "trashing and restoring the live document clears the request memory" do
    recording = publish_live("Trash")
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    child = RecordingStudio::Recording.find_by!(
      parent_recording_id: recording.id,
      recordable_type: "RecordingStudioPublishable::Publishable"
    )

    child.update!(trashed_at: Time.current)

    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_nil RecordingStudioTermsAndConditions.current_published_for

    child.update!(trashed_at: nil)

    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
  end

  test "a scheduled boundary changes the gate without another write" do
    boundary = Time.current.change(usec: 0) + 2.hours
    recording = record_terms(title: "Scheduled", body: "Later")
    publish_window(recording, slug: "scheduled-#{SecureRandom.hex(4)}", publish_at: boundary)

    travel_to(boundary - 1.second) do
      refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
      assert_nil RecordingStudioTermsAndConditions.current_published_for
    end

    travel_to(boundary) do
      assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
      assert_equal "Later", RecordingStudioTermsAndConditions.current_published_for.body
    end
  end

  test "an unpublish time opens the gate again at that instant" do
    boundary = Time.current.change(usec: 0) + 2.hours
    recording = record_terms(title: "Window", body: "For now")
    publish_window(recording, slug: "window-#{SecureRandom.hex(4)}", unpublish_at: boundary)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)

    travel_to(boundary) do
      refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
      assert_nil RecordingStudioTermsAndConditions.current_published_for
    end
  end

  test "anonymous visitors and a privacy policy are not gated" do
    publish_live("People", kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY)
    RecordingStudioTermsAndConditions::RequestCache.reset

    assert_equal true, RecordingStudioTermsAndConditions::Gate.decide(actor: nil)
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(nil)
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(@actor)
  end

  private

  def publish_live(title, body: title, kind: RecordingStudioTermsAndConditions::Terms::DEFAULT_KIND)
    recording = record_terms(title: title, body: body, kind: kind)
    publish_terms!(recording, slug: "#{title.parameterize}-#{SecureRandom.hex(4)}")
    recording
  end

  def publish_window(recording, slug:, publish_at: nil, unpublish_at: nil)
    attributes = { slug: slug, status: "published" }
    attributes[:publish_at] = publish_at if publish_at
    attributes[:unpublish_at] = unpublish_at if unpublish_at
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      attributes: attributes,
      actor: library_writer(@actor)
    ).value!
  end

  def capture
    sql = []
    count = 0
    callback = lambda do |_name, _started, _finished, _id, payload|
      next if payload[:cached]
      next if payload[:name].to_s == "SCHEMA"

      statement = payload[:sql].to_s
      next if statement.match?(/\A(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i)

      count += 1
      sql << "#{payload[:name]}: #{statement.tr("\n", ' ')}"
    end
    result = nil
    ActiveRecord::Base.connection.clear_query_cache
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { result = yield }
    { count: count, sql: sql, result: result }
  end
end
