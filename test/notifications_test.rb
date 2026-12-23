# frozen_string_literal: true

require "test_helper"

class NotificationsTestActor
  class << self
    attr_accessor :found

    def where(*)
      found
    end
  end
end

class NotificationsTest < Minitest::Test
  def setup
    I18n.load_path |= [File.expand_path("../config/locales/en.yml", __dir__)]
    I18n.backend.load_translations
    RecordingStudio.configuration.hooks.clear(RecordingStudioTermsAndConditions::Notifications::LATCH)
  end

  def test_install_is_a_no_op_when_notifications_are_absent
    refute defined?(RecordingStudioNotifications)

    RecordingStudioTermsAndConditions::Notifications.install!

    refute RecordingStudio.configuration.hooks.registered?(
      RecordingStudioTermsAndConditions::Notifications::LATCH
    )
  end

  def test_engine_installs_notifications_only_when_the_gem_is_loaded
    source = File.read(
      File.expand_path("../lib/recording_studio_terms_and_conditions/engine.rb", __dir__)
    )

    assert_includes source, "RecordingStudioTermsAndConditions::Notifications.install!"
    assert_equal 2, source.scan("Notifications.install!").size
  end

  def test_gemspec_does_not_depend_on_notifications
    gemspec = File.read(
      File.expand_path("../recording_studio_terms_and_conditions.gemspec", __dir__)
    )

    refute_includes gemspec, "recording_studio_notifications"
  end

  def test_acceptance_path_falls_back_to_the_configured_mount
    path = RecordingStudioTermsAndConditions::Notifications.acceptance_path

    assert_equal "/recording_studio_terms_and_conditions/acceptance", path
  end

  def test_idempotency_key_is_stable_per_terms_version
    assert_equal "terms_reacceptance:abc",
                 RecordingStudioTermsAndConditions::Notifications.idempotency_key("abc")
  end

  def test_install_registers_the_user_type_once_when_notifications_are_loaded
    with_notifications_stub do |stub|
      RecordingStudioTermsAndConditions::Notifications.install!
      RecordingStudioTermsAndConditions::Notifications.install!

      type = stub.registered_types.fetch(:terms_reacceptance)
      assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.label", type[:label_key]
      assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.title", type[:title_key]
      assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.body", type[:body_key]
      assert_equal "recording_studio.terms_and_conditions.notifications.reacceptance.trigger", type[:trigger_key]
      assert_equal [], type[:params]
      assert_equal :user, type[:audience]
      assert_equal :global, type[:scope]
      assert_equal [:in_app], type[:default_channels]
      assert stub.registered_scopes.key?(:terms_reaccepting_actors)
      assert RecordingStudio.configuration.hooks.registered?(
        RecordingStudioTermsAndConditions::Notifications::LATCH
      )
    end
  end

  def test_deliver_enqueues_fan_out_for_reaccepting_actors
    with_notifications_stub do |stub|
      recording = Struct.new(:id).new("rec-1")
      terms = Struct.new(:id).new("terms-1")
      recording_model = lookup_model(RecordingStudio, :Recording)
      terms_model = lookup_model(RecordingStudioTermsAndConditions, :Terms)
      RecordingStudioTermsAndConditions.stub(:reaccepting_actors_for, [%w[User 1]]) do
        recording_model.stub(:find_by, recording) do
          terms_model.stub(:find_by, terms) do
            RecordingStudioTermsAndConditions::Notifications.deliver(
              recording_id: "rec-1",
              terms_id: "terms-1"
            )
          end
        end
      end

      payload = stub.fan_outs.first
      assert_equal :terms_reaccepting_actors, payload[:recipient_scope]
      assert_equal :terms_reacceptance, payload[:notification_type]
      assert_equal({}, payload[:params])
      refute payload.key?(:title)
      refute payload.key?(:body)
      assert_equal "/recording_studio_terms_and_conditions/acceptance", payload[:url]
      assert_equal "terms_reacceptance:terms-1", payload[:idempotency_key]
    end
  end

  def test_deliver_skips_when_nobody_needs_to_agree_again
    with_notifications_stub do |stub|
      RecordingStudioTermsAndConditions.stub(:reaccepting_actors_for, []) do
        RecordingStudioTermsAndConditions::Notifications.deliver(
          "recording_id" => "rec-1",
          "terms_id" => "terms-1"
        )
      end

      assert_empty stub.fan_outs
    end
  end

  def test_reaccepting_actors_loads_persisted_records_by_type
    actor = Struct.new(:id).new(7)
    NotificationsTestActor.found = [actor]
    context = Struct.new(:recording, :notifiable).new(
      Struct.new(:id).new("rec-1"),
      Struct.new(:id).new("terms-1")
    )

    RecordingStudioTermsAndConditions.stub(
      :reaccepting_actors_for,
      [["NotificationsTestActor", 7], ["MissingNotificationsActor", 9]]
    ) do
      found = RecordingStudioTermsAndConditions::Notifications.reaccepting_actors(context)
      assert_equal [actor], found
    end
  end

  def test_deliver_reports_and_does_not_raise
    with_notifications_stub do
      reports = []
      reporter = Object.new
      reporter.define_singleton_method(:report) { |error, **| reports << error }
      rails = Rails.singleton_class
      original = rails.instance_method(:error)
      rails.define_method(:error) { reporter }

      RecordingStudioTermsAndConditions.stub(:reaccepting_actors_for, ->(**) { raise "notify boom" }) do
        RecordingStudioTermsAndConditions::Notifications.deliver(recording_id: "rec-1", terms_id: "terms-1")
      end

      assert_equal "notify boom", reports.first.message
    ensure
      rails.define_method(:error, original)
    end
  end

  private

  def lookup_model(parent, name)
    parent.const_set(name, Class.new) unless parent.const_defined?(name)
    model = parent.const_get(name)
    model.define_singleton_method(:find_by) { |*| nil } unless model.respond_to?(:find_by)
    model
  end

  def with_notifications_stub
    stub = NotificationsStub.new
    previous = Object.const_defined?(:RecordingStudioNotifications) ? RecordingStudioNotifications : nil
    Object.send(:remove_const, :RecordingStudioNotifications) if previous
    Object.const_set(:RecordingStudioNotifications, stub)
    yield stub
  ensure
    Object.send(:remove_const, :RecordingStudioNotifications) if defined?(RecordingStudioNotifications)
    Object.const_set(:RecordingStudioNotifications, previous) if previous
  end

  class NotificationsStub
    attr_reader :registered_types, :registered_scopes, :fan_outs

    def initialize
      @registered_types = {}
      @registered_scopes = {}
      @fan_outs = []
    end

    def register_notification_type(key, **options)
      @registered_types[key] = options
    end

    def register_recipient_scope(name, &block)
      @registered_scopes[name] = block
    end

    def notify_fan_out(**attributes)
      @fan_outs << attributes
    end
  end
end
