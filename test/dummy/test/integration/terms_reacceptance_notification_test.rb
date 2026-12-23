# frozen_string_literal: true

require "test_helper"

class TermsReacceptanceNotificationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @workspace = Workspace.create!(name: "Reaccept #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    grant_write_access!(@root)
    unpublish_live_terms!
  end

  test "boot registers one user terms reacceptance type" do
    type = RecordingStudioNotifications.notification_types.fetch(:terms_reacceptance)

    assert_equal :user, type.audience
    assert type.user?
    refute type.admin?
    assert_equal "Terms update", type.localized_label
    assert_equal "When published terms change and you need to agree again.", type.localized_description
    assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.title", type.title_key
    assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.body", type.body_key
    assert_equal [], type.params
    assert_equal :global, type.scope
    assert_equal [:in_app], type.default_channels
    assert_includes type.available_channels, :in_app
    assert RecordingStudioNotifications.configuration.recipient_scopes.registered?(:terms_reaccepting_actors)
  end

  test "install stays idempotent across reload" do
    RecordingStudioTermsAndConditions::Notifications.install!
    RecordingStudioTermsAndConditions::Notifications.install!

    first = record_terms(title: "v1", body: "First.")
    publish_terms!(first, slug: "reload-#{SecureRandom.hex(4)}")
    actor = create_actor("reload")
    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    draft = revise_terms(first, actor, title: "v2", body: "Second.")

    publish_terms!(draft, slug: "reload-v2-#{SecureRandom.hex(4)}")

    assert_equal 1, enqueued_fan_out_jobs.size
  end

  test "publishing updated terms notifies people who agreed to the older version" do
    first = record_terms(title: "v1", body: "First.")
    publish_terms!(first, slug: "notify-#{SecureRandom.hex(4)}")
    actor = create_actor("notify")
    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    draft = revise_terms(first, actor, title: "v2", body: "Second.")

    perform_enqueued_jobs do
      publish_terms!(draft, slug: "notify-v2-#{SecureRandom.hex(4)}")
    end

    notification = notification_for(actor, draft.recordable.id)
    assert notification
    assert_equal "Terms and conditions have been updated", notification.title
    assert_equal "Review the new terms and agree to continue.", notification.body
    assert_equal "/recording_studio_terms_and_conditions/acceptance", notification.url
    assert_equal "terms_reacceptance:#{draft.recordable.id}", notification.idempotency_key
  end

  test "scheduled go-live notifies the same people" do
    first = record_terms(title: "v1", body: "First.")
    publish_terms!(first, slug: "later-#{SecureRandom.hex(4)}")
    actor = create_actor("later")
    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    draft = revise_terms(first, actor, title: "v2", body: "Later.")
    publish_at = 1.hour.from_now.change(usec: 0)
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: draft,
      attributes: { slug: "later-v2-#{SecureRandom.hex(4)}", status: "published", publish_at: publish_at },
      actor: library_writer(actor)
    ).value!

    travel_to publish_at do
      perform_enqueued_jobs do
        RecordingStudioPublishable::WindowTransitionJob.perform_now(
          draft.id.to_s,
          "publish",
          publish_at.iso8601
        )
      end
    end

    assert notification_for(actor, draft.recordable.id)
  end

  test "repeat emit does not create a second notification" do
    first = record_terms(title: "v1", body: "First.")
    publish_terms!(first, slug: "once-#{SecureRandom.hex(4)}")
    actor = create_actor("once")
    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    draft = revise_terms(first, actor, title: "v2", body: "Second.")

    perform_enqueued_jobs do
      publish_terms!(draft, slug: "once-v2-#{SecureRandom.hex(4)}")
    end
    perform_enqueued_jobs do
      ActiveSupport::Notifications.instrument(
        RecordingStudioTermsAndConditions::Published::EVENT,
        recording_id: draft.id,
        terms_id: draft.recordable.id
      )
    end

    assert_equal 1, notifications_for(draft.recordable.id).count
  end

  test "first publish privacy draft and accept send nothing" do
    first = record_terms(title: "v1", body: "First.")
    actor = create_actor("silent")

    perform_enqueued_jobs { publish_terms!(first, slug: "first-#{SecureRandom.hex(4)}") }
    assert_empty notifications_for(first.recordable.id)

    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    draft = revise_terms(first, actor, title: "v2", body: "Draft.")
    perform_enqueued_jobs { RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap") }
    assert_empty RecordingStudioNotifications::Notification.where(notification_type: "terms_reacceptance")

    privacy = record_terms(
      title: "Privacy",
      body: "Privacy first.",
      kind: RecordingStudioTermsAndConditions::Terms::KIND_PRIVACY
    )
    publish_terms!(privacy, slug: "privacy-#{SecureRandom.hex(4)}")
    RecordingStudioTermsAndConditions.accept!(actor, privacy, source: "clickwrap")
    privacy_draft = revise_terms(privacy, actor, title: "Privacy 2", body: "Privacy second.")
    perform_enqueued_jobs { publish_terms!(privacy_draft, slug: "privacy-v2-#{SecureRandom.hex(4)}") }

    assert_empty notifications_for(privacy_draft.recordable.id)
    assert_empty notifications_for(draft.recordable.id)
  end

  test "a destroyed acceptor is skipped" do
    first = record_terms(title: "v1", body: "First.")
    publish_terms!(first, slug: "gone-#{SecureRandom.hex(4)}")
    actor = create_actor("gone")
    RecordingStudioTermsAndConditions.accept!(actor, first, source: "clickwrap")
    actor.destroy!
    draft = revise_terms(first, create_actor("gone-writer"), title: "v2", body: "Second.")

    perform_enqueued_jobs do
      publish_terms!(draft, slug: "gone-v2-#{SecureRandom.hex(4)}")
    end

    assert_empty notifications_for(draft.recordable.id)
  end

  private

  def create_actor(prefix)
    actor = User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    grant_write_access!(@root, actor)
    actor
  end

  def record_terms(title:, body:, kind: RecordingStudioTermsAndConditions::Terms::DEFAULT_KIND)
    terms_library.record(RecordingStudioTermsAndConditions::Terms, actor: library_writer) do |terms|
      terms.title = title
      terms.body = body
      terms.kind = kind
    end
  end

  def revise_terms(recording, actor, title:, body:)
    RecordingStudioTermsAndConditions::TermsWrite.call(
      recording: recording,
      actor: library_writer(actor),
      title: title,
      body: body
    )
  end

  def publish_terms!(recording, slug:)
    RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      attributes: { slug: slug, status: "published" },
      actor: library_writer
    ).value!
  end

  def notification_for(actor, terms_id)
    notifications_for(terms_id).find_by(recipient: actor)
  end

  def notifications_for(terms_id)
    RecordingStudioNotifications::Notification.where(
      notification_type: "terms_reacceptance",
      idempotency_key: "terms_reacceptance:#{terms_id}"
    )
  end

  def enqueued_fan_out_jobs
    enqueued_jobs.select { |job| job[:job] == RecordingStudioNotifications::FanOutJob }
  end
end
