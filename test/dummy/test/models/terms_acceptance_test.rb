# frozen_string_literal: true

require "test_helper"

class TermsAcceptanceTest < ActiveSupport::TestCase
  setup do
    @workspace = Workspace.create!(name: unique_name("Terms root"))
    @other_workspace = Workspace.create!(name: unique_name("Other root"))
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    @other_root = RecordingStudio.create_root_recording!(@other_workspace, actor: recording_write_actor)
    @actor = User.create!(
      email: "accept-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @other_actor = User.create!(
      email: "other-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @actor if defined?(Current)
    grant_write_access!(@root, @actor)
    grant_write_access!(@root, @other_actor)
    grant_write_access!(@other_root, @other_actor)
    grant_write_access!(@other_root, @actor)
  end

  test "current_published_for returns live published Terms for a host root" do
    recording = record_terms("Live terms", "Be kind.")
    publish_terms!(recording, slug: "live-terms")

    published = RecordingStudioTermsAndConditions.current_published_for

    assert_equal recording.recordable, published
    assert_equal "Live terms", published.title
    assert_nil RecordingStudioTermsAndConditions.current_published_for(kind: "privacy_policy")
  end

  test "current_published_for ignores a draft terms recording" do
    unpublish_live_terms!
    record_terms("Draft", "Not live.")

    assert_nil RecordingStudioTermsAndConditions.current_published_for
  end

  test "current_published_for ignores scheduled Terms that are not live yet" do
    unpublish_live_terms!
    recording = record_terms("Soon", "Wait.")
    publish_terms!(recording, slug: "soon-terms", publish_at: 1.day.from_now)

    assert_nil RecordingStudioTermsAndConditions.current_published_for
  end

  test "accepted? and requires_acceptance? follow the current published version" do
    recording = record_terms("Clickwrap", "I agree.")
    publish_terms!(recording, slug: "clickwrap")

    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    refute RecordingStudioTermsAndConditions.accepted?(@actor)

    live = recording.recordable
    expected_digest = RecordingStudioTermsAndConditions::BodyDigest.call(live.body)
    receipt = RecordingStudioTermsAndConditions.accept!(
      @actor,
      recording,
      { "source" => "clickwrap", "ip" => "203.0.113.10" }
    )

    assert_predicate receipt, :readonly?
    assert_equal({ "source" => "clickwrap", "ip" => "203.0.113.10" }, receipt.provenance)
    assert_equal expected_digest, receipt.body_digest
    assert_equal expected_digest, receipt.receipt_contract.fetch("body_digest")
    assert_equal "sha256", receipt.receipt_contract.fetch("body_digest_algorithm")
    assert_equal live.id.to_s, receipt.receipt_contract.fetch("terms_id")
    refute receipt.provenance.key?("body_digest")
    assert RecordingStudioTermsAndConditions.accepted?(@actor)
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    refute RecordingStudioTermsAndConditions.accepted?(@other_actor)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@other_actor)
  end

  test "accept! records the Terms snapshot so a later revision requires acceptance again" do
    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "versioned-terms")
    first = recording.recordable

    RecordingStudioTermsAndConditions.accept!(@actor, first, source: "clickwrap")
    assert RecordingStudioTermsAndConditions.accepted?(@actor)

    revised = recording.root_recording.revise(recording, actor: library_writer(@actor)) { |terms| terms.body = "Second." }
    publish_terms!(revised, slug: "versioned-terms")

    refute RecordingStudioTermsAndConditions.accepted?(@actor)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_equal "Second.", RecordingStudioTermsAndConditions.current_published_for.body
  end

  test "accept! requires an actor and a Terms version" do
    recording = record_terms("Need actor", "Yes.")
    publish_terms!(recording, slug: "need-actor")

    assert_raises(ArgumentError) { RecordingStudioTermsAndConditions.accept!(nil, recording, {}) }
    assert_raises(ArgumentError) { RecordingStudioTermsAndConditions.accept!(@actor, @workspace, {}) }
    assert_raises(ArgumentError) { RecordingStudioTermsAndConditions.accept!(@actor, recording, "clickwrap") }
  end

  test "accept! refuses drafts, unpublished, and scheduled terms" do
    draft = record_terms("Draft", "Not live.")
    soon = record_terms("Soon", "Wait.")
    publish_terms!(soon, slug: "soon-refuse", publish_at: 1.day.from_now)
    unpublished = record_terms("Was live", "Gone.")
    publish_terms!(unpublished, slug: "was-live")
    publish_terms!(unpublished, slug: "was-live", status: "draft")

    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      assert_raises(RecordingStudioTermsAndConditions::NotLive) do
        RecordingStudioTermsAndConditions.accept!(@actor, draft, source: "clickwrap")
      end
      assert_raises(RecordingStudioTermsAndConditions::NotLive) do
        RecordingStudioTermsAndConditions.accept!(@actor, soon, source: "clickwrap")
      end
      assert_raises(RecordingStudioTermsAndConditions::NotLive) do
        RecordingStudioTermsAndConditions.accept!(@actor, unpublished, source: "clickwrap")
      end
    end
  end

  test "accept! ignores a caller body_digest and never rewrites an older receipt" do
    recording = record_terms("Digest", "Live copy.")
    publish_terms!(recording, slug: "digest-terms")
    terms = recording.recordable
    older = RecordingStudioTermsAndConditions::Acceptance.create!(
      actor: @other_actor,
      terms_recording_id: recording.id,
      terms_id: terms.id,
      accepted_at: Time.current,
      body_digest: nil,
      provenance: { "source" => "legacy" }
    )

    receipt = RecordingStudioTermsAndConditions.accept!(
      @actor,
      terms,
      { "source" => "clickwrap", "body_digest" => "sha256:spoofed" }
    )

    older.reload
    assert_nil older.body_digest
    assert_equal({ "source" => "legacy" }, older.provenance)
    assert_equal RecordingStudioTermsAndConditions::BodyDigest.call("Live copy."), receipt.body_digest
    refute receipt.provenance.key?("body_digest")
    assert_raises(ActiveRecord::ReadOnlyRecord) { older.update!(body_digest: receipt.body_digest) }
  end

  test "accept! returns the existing receipt for the same actor and snapshot" do
    recording = record_terms("Once", "One tick.")
    publish_terms!(recording, slug: "once-terms")
    first = RecordingStudioTermsAndConditions.accept!(
      @actor,
      recording,
      { "source" => "clickwrap", "attempt" => "1" }
    )

    second = nil
    assert_no_difference -> { RecordingStudioTermsAndConditions::Acceptance.count } do
      second = RecordingStudioTermsAndConditions.accept!(
        @actor,
        recording,
        { "source" => "retry", "attempt" => "2" }
      )
    end

    assert_equal first.id, second.id
    assert_equal first.body_digest, second.body_digest
    assert_equal({ "source" => "clickwrap", "attempt" => "1" }, second.provenance)
    assert_equal first.receipt_contract, second.receipt_contract
    assert_raises(ActiveRecord::RecordNotUnique) do
      RecordingStudioTermsAndConditions::Acceptance.create!(
        actor: @actor,
        terms_recording_id: recording.id,
        terms_id: recording.recordable.id,
        accepted_at: Time.current,
        body_digest: first.body_digest
      )
    end
  end

  test "accept! inserts a new receipt after a later published revision" do
    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "retry-versioned")
    first = RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    revised = recording.root_recording.revise(recording, actor: library_writer(@actor)) { |terms| terms.body = "Second." }
    publish_terms!(revised, slug: "retry-versioned")
    second = RecordingStudioTermsAndConditions.accept!(@actor, revised, source: "clickwrap")

    assert_not_equal first.id, second.id
    assert_not_equal first.terms_id, second.terms_id
    assert_equal RecordingStudioTermsAndConditions::BodyDigest.call("First."), first.body_digest
    assert_equal RecordingStudioTermsAndConditions::BodyDigest.call("Second."), second.body_digest
    first.reload
    assert_equal "First.", RecordingStudioTermsAndConditions::Terms.find(first.terms_id).body
  end

  test "reaccepting_actors_for lists older receipts and skips first-time and current" do
    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "actors-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: recording.id,
      terms_id: recording.recordable.id
    )

    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(@actor),
      title: "v2",
      body: "Second."
    )
    publish_terms!(draft, slug: "actors-v2-#{SecureRandom.hex(4)}")

    assert_equal(
      [[@actor.class.base_class.name, @actor.id]],
      RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: draft.id,
        terms_id: draft.recordable.id
      )
    )

    RecordingStudioTermsAndConditions.accept!(@actor, draft, source: "clickwrap")
    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: draft.id,
      terms_id: draft.recordable.id
    )
  end

  test "reaccepting_actors_for follows the shared document" do
    home = record_terms("Home v1", "Home first.")
    publish_terms!(home, slug: "home-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, home, source: "clickwrap")

    home_v2 = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: home,
      actor: library_writer(@actor),
      title: "Home v2",
      body: "Home second."
    )
    publish_terms!(home_v2, slug: "home-v2-#{SecureRandom.hex(4)}")

    assert_equal(
      [[@actor.class.base_class.name, @actor.id]],
      RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: home_v2.id,
        terms_id: home_v2.recordable.id
      )
    )
    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: home.id,
      terms_id: home.recordable.id
    )
  end

  test "reaccepting_actors_for stays on one kind" do
    terms = record_terms("Terms v1", "Terms first.")
    publish_terms!(terms, slug: "kind-terms-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, terms, source: "clickwrap")
    privacy = terms_library.record(RecordingStudioTermsAndConditions::Terms, actor: library_writer(@actor)) do |row|
      row.title = "Privacy v1"
      row.body = "Privacy first."
      row.kind = RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    end
    publish_terms!(privacy, slug: "kind-privacy-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@other_actor, privacy, source: "clickwrap")

    terms_v2 = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: terms,
      actor: library_writer(@actor),
      title: "Terms v2",
      body: "Terms second."
    )
    publish_terms!(terms_v2, slug: "kind-terms-v2-#{SecureRandom.hex(4)}")

    assert_equal(
      [[@actor.class.base_class.name, @actor.id]],
      RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: terms_v2.id,
        terms_id: terms_v2.recordable.id
      )
    )
    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: privacy.id,
      terms_id: privacy.recordable.id
    )
  end

  test "reaccepting_actors_for does not raise when two versions of one kind are live" do
    first = record_terms("v1", "First.")
    publish_terms!(first, slug: "overlap-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, first, source: "clickwrap")
    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: first,
      actor: library_writer(@actor),
      title: "v2",
      body: "Second."
    )
    without_sole_live do
      publish_terms!(draft, slug: "overlap-v2-#{SecureRandom.hex(4)}")
    end

    assert first.reload.currently_published?
    assert draft.reload.currently_published?
    assert_equal draft.recordable, RecordingStudioTermsAndConditions.current_published_for
    assert_equal(
      [[@actor.class.base_class.name, @actor.id]],
      RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: draft.id,
        terms_id: draft.recordable.id
      )
    )
  end

  test "reaccepting_actors_for batches sibling and live checks" do
    first = record_terms("v1", "First.")
    publish_terms!(first, slug: "batch-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, first, source: "clickwrap")
    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: first,
      actor: library_writer(@actor),
      title: "v2",
      body: "Second."
    )
    publish_terms!(draft, slug: "batch-v2-#{SecureRandom.hex(4)}")
    20.times do |index|
      record_terms("extra #{index}", "Draft #{index}.")
    end

    found = nil
    count = count_sql_queries do
      found = RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: draft.id,
        terms_id: draft.recordable.id
      )
    end

    assert_equal [[@actor.class.base_class.name, @actor.id]], found
    assert_operator count, :<=, 12
  end

  test "reaccepting_actors_for keeps a destroyed actor id" do
    first = record_terms("v1", "First.")
    publish_terms!(first, slug: "gone-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, first, source: "clickwrap")
    actor_id = @actor.id
    @actor.destroy!
    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: first,
      actor: library_writer(@other_actor),
      title: "v2",
      body: "Second."
    )
    publish_terms!(draft, slug: "gone-v2-#{SecureRandom.hex(4)}")

    assert_equal(
      [[User.base_class.name, actor_id]],
      RecordingStudioTermsAndConditions.reaccepting_actors_for(
        recording_id: draft.id,
        terms_id: draft.recordable.id
      )
    )
  end

  test "reaccepting_actors_for is empty when the snapshot is not the current live" do
    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "loser-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(@actor),
      title: "v2",
      body: "Second."
    )
    publish_terms!(draft, slug: "winner-#{SecureRandom.hex(4)}")

    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: recording.id,
      terms_id: recording.recordable.id
    )
  end

  test "reaccepting? is true only after an older snapshot and a new live version" do
    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "reaccept-#{SecureRandom.hex(4)}")

    refute RecordingStudioTermsAndConditions.reaccepting?(@actor)
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")
    refute RecordingStudioTermsAndConditions.reaccepting?(@actor)

    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(@actor),
      title: "v2",
      body: "Second."
    )
    publish_terms!(draft, slug: "reaccept-#{SecureRandom.hex(4)}")

    assert RecordingStudioTermsAndConditions.reaccepting?(@actor)
    refute RecordingStudioTermsAndConditions.accepted?(@actor)
  end

  test "pending acceptance ignores a privacy policy and reaccepting actors stay empty for it" do
    unpublish_live_terms!
    terms = record_terms("Terms v1", "Be kind.")
    publish_terms!(terms, slug: "click-#{SecureRandom.hex(4)}")
    privacy = record_terms(
      "Privacy v1",
      "Private.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )

    assert_raises(RecordingStudioTermsAndConditions::NotLive) do
      RecordingStudioTermsAndConditions.accept!(@actor, privacy, source: "clickwrap")
    end

    publish_terms!(privacy, slug: "priv-#{SecureRandom.hex(4)}")
    assert_equal [terms.recordable], RecordingStudioTermsAndConditions.pending_published_list(@actor)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert_equal privacy.recordable,
                 RecordingStudioTermsAndConditions.current_published_for(kind: "privacy_policy")

    RecordingStudioTermsAndConditions.accept!(@actor, terms, source: "clickwrap")
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)

    revised = privacy.root_recording.revise(privacy, actor: library_writer(@actor)) { |doc| doc.body = "Private more." }
    publish_terms!(revised, slug: "priv-v2-#{SecureRandom.hex(4)}")
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    refute RecordingStudioTermsAndConditions.reaccepting?(@actor)
    assert_empty RecordingStudioTermsAndConditions.reaccepting_actors_for(
      recording_id: revised.id,
      terms_id: revised.recordable.id
    )

    receipt = RecordingStudioTermsAndConditions.accept!(@actor, revised, source: "clickwrap")
    again = RecordingStudioTermsAndConditions.accept!(@actor, revised, source: "clickwrap")
    assert_equal receipt.id, again.id
    assert RecordingStudioTermsAndConditions.accepted?(@actor, kind: "privacy_policy")
  end

  test "accepted_any? is true after any Terms or Privacy Policy receipt" do
    refute RecordingStudioTermsAndConditions.accepted_any?(@actor)
    refute RecordingStudioTermsAndConditions.accepted_any?(nil)

    recording = record_terms("v1", "First.")
    publish_terms!(recording, slug: "any-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    assert RecordingStudioTermsAndConditions.accepted_any?(@actor)
    refute RecordingStudioTermsAndConditions.accepted_any?(@other_actor)
  end

  test "editing live Terms leaves agreed people on the old copy until the draft is published" do
    recording = record_terms("Booth rules", "ABC")
    publish_terms!(recording, slug: "booth-rules-#{SecureRandom.hex(4)}")
    receipt = RecordingStudioTermsAndConditions.accept!(@actor, recording, source: "clickwrap")

    draft = RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(@actor),
      title: "Booth rules",
      body: "ABCDE"
    )

    recording.reload
    assert_not_equal recording.id, draft.id
    assert recording.currently_published?
    refute draft.currently_published?
    assert_equal "ABC", recording.recordable.body
    assert_equal "ABCDE", draft.recordable.body
    assert_equal "ABC", RecordingStudioTermsAndConditions.current_published_for.body
    assert RecordingStudioTermsAndConditions.accepted?(@actor)
    refute RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    refute RecordingStudioTermsAndConditions.reaccepting?(@actor)
    assert_equal receipt.id, RecordingStudioTermsAndConditions::Acceptance.find(receipt.id).id

    publish_terms!(draft, slug: "booth-rules-v2-#{SecureRandom.hex(4)}")

    recording.reload
    draft.reload
    refute recording.currently_published?
    assert draft.currently_published?
    assert_equal "ABCDE", RecordingStudioTermsAndConditions.current_published_for.body
    refute RecordingStudioTermsAndConditions.accepted?(@actor)
    assert RecordingStudioTermsAndConditions.requires_acceptance?(@actor)
    assert RecordingStudioTermsAndConditions.reaccepting?(@actor)
    assert_equal receipt.body_digest, receipt.reload.body_digest
    assert_equal recording.id, receipt.terms_recording_id
    assert_nil RecordingStudioTermsAndConditions::Acceptance.find_by(
      actor: library_writer(@actor),
      terms_recording_id: draft.id,
      terms_id: draft.recordable.id
    )
  end

  test "pending_published_list returns live Terms the actor still needs" do
    terms = record_terms("Live terms", "Be kind.")
    publish_terms!(terms, slug: "pending-list-terms")

    pending = RecordingStudioTermsAndConditions.pending_published_list(@actor)

    assert_equal [terms.recordable], pending
    RecordingStudioTermsAndConditions.accept!(@actor, terms, source: "clickwrap")
    assert_empty RecordingStudioTermsAndConditions.pending_published_list(@actor)
    assert_nil RecordingStudioTermsAndConditions.pending_published_for(@actor)
  end

  private

  def record_terms(title, body, kind: RecordingStudioTermsAndConditions::Terms::DEFAULT_KIND)
    writer = library_writer(@actor)
    parent = terms_library(writer)
    RecordingStudio.record!(
      action: "created",
      recordable: RecordingStudioTermsAndConditions::Terms.new(title: title, body: body, kind: kind),
      root_recording: parent,
      parent_recording: parent,
      actor: writer
    ).recording
  end

  def publish_terms!(recording, slug:, status: "published", publish_at: nil)
    attributes = { slug: slug, status: status }
    attributes[:publish_at] = publish_at if publish_at
    result = RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      attributes: attributes,
      actor: library_writer(@actor)
    )
    result.value!
  end

  def unique_name(prefix)
    "#{prefix} #{SecureRandom.hex(4)}"
  end

  def without_sole_live
    singleton = RecordingStudioTermsAndConditions::SoleLive.singleton_class
    original_call = singleton.instance_method(:call)
    original_after = singleton.instance_method(:call_after_publishable_update)
    singleton.define_method(:call) { |*| }
    singleton.define_method(:call_after_publishable_update) { |*| }
    yield
  ensure
    singleton.define_method(:call, original_call)
    singleton.define_method(:call_after_publishable_update, original_after)
  end

  def count_sql_queries
    count = 0
    callback = lambda do |_name, _started, _finished, _id, payload|
      next if payload[:cached]
      next if payload[:name].to_s == "SCHEMA"

      sql = payload[:sql].to_s
      next if sql.match?(/\A(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i)

      count += 1
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    count
  end
end
