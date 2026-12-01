# frozen_string_literal: true

require "test_helper"

class TermsTest < ActiveSupport::TestCase
  test "terms is a nested recordable with product label Terms" do
    declaration = RecordingStudio.recordable_declaration_for("RecordingStudioTermsAndConditions::Terms")

    assert_equal "Terms", declaration.label
    refute declaration.root?
    assert_equal ["RecordingStudioTermsAndConditions::Library"],
                 RecordingStudio.allowed_parent_types_for(RecordingStudioTermsAndConditions::Terms)
    assert RecordingStudio.capability_enabled?(:publishable, for: RecordingStudioTermsAndConditions::Terms)
  end

  test "terms table is a snapshot with kind and without updated_at" do
    connection = ActiveRecord::Base.connection

    assert connection.table_exists?(:recording_studio_terms_and_conditions_terms)
    assert connection.column_exists?(:recording_studio_terms_and_conditions_terms, :title)
    assert connection.column_exists?(:recording_studio_terms_and_conditions_terms, :body)
    assert connection.column_exists?(:recording_studio_terms_and_conditions_terms, :kind)
    assert connection.column_exists?(:recording_studio_terms_and_conditions_terms, :created_at)
    refute connection.column_exists?(:recording_studio_terms_and_conditions_terms, :change_note)
    refute connection.column_exists?(:recording_studio_terms_and_conditions_terms, :category)
    refute connection.column_exists?(:recording_studio_terms_and_conditions_terms, :updated_at)
    refute connection.column_exists?(:recording_studio_terms_and_conditions_terms, :published)
  end

  test "kind labels follow the host locale and unknown kinds stay raw" do
    terms = RecordingStudioTermsAndConditions::Terms
    presence = RecordingStudioTermsAndConditions::KindPresence
    record = terms.new(title: "Studio", body: "Be kind.", kind: terms::KIND_PRIVACY)

    refute terms.const_defined?(:KIND_LABELS, false)
    assert_kind_labels(
      terms,
      record,
      presence,
      terms_label: "Terms and Conditions",
      privacy_label: "Privacy Policy"
    )

    I18n.with_locale(:fr) do
      assert_kind_labels(
        terms,
        record,
        presence,
        terms_label: "Conditions générales",
        privacy_label: "Politique de confidentialité"
      )
      assert_equal "usage", terms.kind_label_for("usage")
    end

    assert_equal "Terms and Conditions", terms.kind_label_for(terms::KIND_TERMS)
    assert_equal "Privacy Policy", record.kind_label

    previous_locales = I18n.available_locales
    I18n.available_locales = Array(previous_locales) | [:es]
    I18n.backend.store_translations(
      :es,
      recording_studio: {
        terms_and_conditions: {
          kinds: {
            terms: "Términos y condiciones",
            privacy: "Política de privacidad"
          }
        }
      }
    )

    I18n.with_locale(:es) do
      assert_kind_labels(
        terms,
        record,
        presence,
        terms_label: "Términos y condiciones",
        privacy_label: "Política de privacidad"
      )
      assert_equal "otro", terms.kind_label_for("otro")
    end
  ensure
    I18n.available_locales = previous_locales if previous_locales
  end

  test "kind defaults to terms_and_condition and rejects unknown values" do
    terms = RecordingStudioTermsAndConditions::Terms.new(title: "Studio", body: "Be kind.")
    assert_equal "terms_and_condition", terms.kind
    assert terms.valid?

    terms.kind = "usage"
    refute terms.valid?
    assert_includes terms.errors[:kind], "is not included in the list"
  end

  test "terms can be recorded under the shared library and revised to a new snapshot" do
    writer = library_writer
    root_recording = terms_library(writer)

    event = RecordingStudio.record!(
      action: "created",
      recordable: RecordingStudioTermsAndConditions::Terms.new(title: "Studio terms", body: "Be kind."),
      root_recording: root_recording,
      parent_recording: root_recording,
      actor: writer
    )
    recording = event.recording
    original_terms = recording.recordable

    revised = root_recording.revise(recording, actor: writer) { |terms| terms.title = "Studio terms v2" }

    assert_equal root_recording, recording.parent_recording
    assert_kind_of RecordingStudioTermsAndConditions::Terms, original_terms
    assert_equal "Studio terms", original_terms.title
    refute_equal original_terms.id, revised.recordable.id
    assert_equal "Studio terms v2", revised.recordable.title
    assert_equal "Be kind.", revised.recordable.body
  end

  test "terms cannot be created as a root" do
    terms = RecordingStudioTermsAndConditions::Terms.create!(title: "Orphan terms", body: "No.")

    assert_raises(RecordingStudio::RootNotAllowed) do
      RecordingStudio.root_recording_for(terms)
    end
  end

  private

  def assert_kind_labels(terms, record, presence, terms_label:, privacy_label:)
    assert_equal terms_label, terms.kind_label_for(terms::KIND_TERMS)
    assert_equal privacy_label, terms.kind_label_for(terms::KIND_PRIVACY)
    assert_equal terms_label, terms.kind_label_for(nil)
    assert_equal terms_label, terms.kind_label_for("")
    assert_equal "usage", terms.kind_label_for("usage")
    assert_equal [
      [terms_label, terms::KIND_TERMS],
      [privacy_label, terms::KIND_PRIVACY]
    ], terms.kind_select_options
    assert_equal privacy_label, record.kind_label
    assert_equal(
      "#{privacy_label} already exists. Open that version and edit to make a new draft.",
      presence.blocked_message(terms::KIND_PRIVACY)
    )
  end

  def unique_name(prefix)
    "#{prefix} #{SecureRandom.hex(4)}"
  end
end
