# frozen_string_literal: true

require "test_helper"
require "cgi"
require "devise/test/integration_helpers"

class AdminTermsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = User.create!(
      email: "admin-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @member = User.create!(
      email: "member-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @workspace = Workspace.create!(name: "Admin write #{SecureRandom.hex(4)}")
    RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root, actor: recording_write_actor)
    unless RecordingStudioAccessible.authorized?(actor: @admin, recording: @admin_recording, role: :edit)
      bootstrap_owner_access!(@admin, @admin_recording)
    end
  end

  test "admin without access is forbidden" do
    sign_in @member

    get recording_studio_terms_and_conditions.admin_terms_path

    assert_response :forbidden
    assert_equal RecordingStudioTermsAndConditions::Copy.t("errors.not_allowed"), response.body
  end

  test "member cannot open Users receipts" do
    sign_in @admin
    grant_workspace_access!(@admin, @workspace)
    switch_to_workspace(@workspace)
    recording = terms_library(@admin).record(
      RecordingStudioTermsAndConditions::Terms,
      actor: @admin
    ) do |terms|
      terms.title = "Quiet hours"
      terms.body = "Headphones after ten."
    end

    sign_in @member
    get recording_studio_terms_and_conditions.admin_term_users_path(recording)

    assert_response :forbidden
  end

  test "admin can draft and revise terms" do
    sign_in @admin
    grant_workspace_access!(@admin, @workspace)
    switch_to_workspace(@admin_root)
    clear_terms_on_write_workspace!

    get recording_studio_terms_and_conditions.admin_terms_path
    assert_redirected_to "/admin/screens/recording_studio_terms"
    follow_redirect!
    assert_response :success
    refute_includes response.body, ">New<"
    assert(
      response.body.include?("No terms yet") || response.body.include?("Title"),
      "expected an empty state or the Terms table"
    )
    assert_select "body[data-recording-studio-default-layout='true']", count: 1
    refute_select "header.fp-top-nav"
    refute_includes response.body, "Terms demo"
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_match %r{flat_pack/application}, response.body

    get recording_studio_terms_and_conditions.new_admin_term_path
    assert_response :success
    assert_includes response.body, "New Terms and Conditions"
    assert_includes response.body, "flat-pack--tiptap"
    assert_includes response.body, "terms[body]"
    refute_includes response.body, "terms[change_note]"
    refute_includes response.body, "What changed"
    refute_includes response.body, "terms[category]"
    refute_includes response.body, "Category"
    assert_includes response.body, "terms[kind]"
    assert_includes response.body, "Privacy Policy"
    assert_includes response.body, "Save draft"
    assert_select "div.inline-block button[type=submit]", text: "Save draft"
    assert_select "body[data-recording-studio-default-layout='true']", count: 1
    assert_select "nav[aria-label='Page navigation']", count: 1
    refute_select "header.fp-top-nav"
    refute_includes response.body, "Terms demo"
    refute_includes response.body, "Write terms"

    assert_difference -> { RecordingStudio::Recording.where(recordable_type: RecordingStudioTermsAndConditions::Terms.name).count }, 1 do
      post recording_studio_terms_and_conditions.admin_terms_path, params: {
        terms: { title: "House rules", body: "No yelling in the booth.", kind: "terms_and_condition" }
      }
    end

    recording = RecordingStudio::Recording.where(recordable_type: RecordingStudioTermsAndConditions::Terms.name)
                                          .order(:created_at).last
    assert_redirected_to recording_studio_terms_and_conditions.admin_term_path(recording)
    follow_redirect!
    assert_includes response.body, "Terms drafted. Publish when they are ready."
    refute_select "header.fp-top-nav"
    assert_includes response.body, "House rules"
    assert_select "h1", text: "House rules", count: 1
    assert_includes response.body, "Draft"
    assert_includes response.body, "Not published yet"
    assert_select "nav[aria-label='Page navigation'] a[aria-current=page]", text: "Current"
    assert_select "a", text: "Edit"
    assert_select "a", text: /Unreleased changes/
    refute_includes response.body, "Edit sections"
    refute_includes response.body, "Publish now"
    refute_select "a", text: "Publish"
    assert_select "a", text: "Agreement history"

    get recording_studio_terms_and_conditions.changes_admin_term_path(recording)
    assert_response :success
    assert_select "form[action=?] button[type=submit]",
                  recording_studio_terms_and_conditions.release_admin_term_path(recording),
                  text: "Release"
    assert_includes response.body, "badge-warning-background-color"
    refute_includes response.body, "Who agreed"
    refute_includes response.body, "ticks the box"

    get recording_studio_terms_and_conditions.admin_term_users_path(recording)
    assert_response :success
    assert_includes response.body, "Agreement history"
    assert_includes response.body, "No released versions yet."
    refute_includes response.body, "ticks the box"

    publish_terms!(recording, slug: "house-rules-#{SecureRandom.hex(4)}")
    recording.reload
    RecordingStudioTermsAndConditions.accept!(@member, recording, { "source" => "clickwrap" })
    get recording_studio_terms_and_conditions.admin_term_users_path(recording)
    assert_response :success
    assert_includes response.body, "1 agreed"

    get recording_studio_terms_and_conditions.admin_term_user_path(recording, recording.recordable_id)
    assert_response :success
    assert_includes response.body, @member.email
    refute_includes response.body, "Nobody has agreed to this version yet."

    original_snapshot_id = recording.recordable_id
    original_body = recording.recordable.body
    clause = RecordingStudioTermsAndConditions::Outline.sections(recording).first.clauses.first
    assert_no_difference -> { RecordingStudio::Recording.where(recordable_type: RecordingStudioTermsAndConditions::Terms.name).count } do
      patch recording_studio_terms_and_conditions.admin_term_clause_path(recording, clause.recording), params: {
        clause: { body: "Whisper, please." }
      }
    end

    live = recording.reload
    assert_equal original_snapshot_id, live.recordable_id
    assert_equal original_body, live.recordable.body
    assert live.currently_published?
    assert_redirected_to recording_studio_terms_and_conditions.admin_term_clause_path(recording, clause.recording)
    follow_redirect!
    assert_includes response.body, "Whisper, please."
    assert_includes response.body, "Unreleased changes"

    assert_no_difference -> { RecordingStudio::Recording.where(recordable_type: RecordingStudioTermsAndConditions::Terms.name).count } do
      post recording_studio_terms_and_conditions.release_admin_term_path(recording), params: {
        terms: { title: "House rules" }
      }
    end
    released = recording.reload
    assert_redirected_to recording_studio_terms_and_conditions.admin_term_path(released)
    assert_includes released.recordable.body, "Whisper, please."
    assert released.currently_published?

    get recording_studio_terms_and_conditions.admin_terms_path
    assert_redirected_to "/admin/screens/recording_studio_terms"
    get "/admin/screens/recording_studio_terms/table"
    assert_response :success
    assert_includes response.body, "House rules"
    assert_select "table thead th", text: "Title"
    assert_select "table thead th", text: "Type"
    refute_select "table thead th", text: "Category"
    refute_select "table thead th", text: "Coverage"
    assert_select "table thead th", text: "Status"
    assert_select "table thead th", text: "Published"
    assert_select "table thead th", text: "Agrees"
    assert_includes response.body, "House rules"
    assert_select "table tbody td", text: (recording.currently_published? ? "Live" : "Draft")
    assert_select "a", text: "Open"
  end

  test "admin section registers terms coverage widgets" do
    assert RecordingStudioAdmin.section_for("terms")
    assert RecordingStudioAdmin.screen_for("recording_studio_terms_acceptances")
    assert RecordingStudioAdmin.resource_for("terms")
    resource = RecordingStudioAdmin.resource_for("terms")
    assert resource.action_for(:index)
    assert resource.action_for(:show)
    assert resource.action_for(:edit)
    assert resource.action_for(:users)
    assert resource.action_for(:new)
    assert_equal :admin, resource.action_for(:show).required_access_role
    assert_equal :admin, resource.action_for(:edit).required_access_role
    assert_equal :admin, resource.action_for(:users).required_access_role
    assert_equal :admin, resource.action_for(:new).required_access_role
    assert RecordingStudioAdmin.widget_for("widgets.terms.terms_agreed")
    assert RecordingStudioAdmin.widget_for("widgets.terms.privacy_agreed")
    assert RecordingStudioAdmin.widget_for("widgets.terms.acceptances_over_time")
    refute RecordingStudioAdmin.widget_for("widgets.terms.live")
    refute RecordingStudioAdmin.widget_for("widgets.terms.agrees")
    usages = RecordingStudioTermsAndConditions::Admin::TermsSection.widget_usages
    assert_equal %w[
      widgets.terms.terms_agreed
      widgets.terms.privacy_agreed
      widgets.terms.acceptances_over_time
    ], usages.map(&:key)
    assert_equal %i[card card], usages.first(2).map(&:view_variant)
    assert_nil usages.last.view_variant
    assert_equal false, RecordingStudioTermsAndConditions::Admin::TermsSection.access_avatars
    assert_empty RecordingStudioTermsAndConditions::Admin::TermsScreen.widget_usages
    assert_empty RecordingStudioTermsAndConditions::Admin::AcceptancesScreen.widget_usages
    refute defined?(RecordingStudioTermsAndConditions::AdminWidgetCard)
    refute defined?(RecordingStudioTermsAndConditions::HideAdminAccessAvatars)
    keys = AdminRoot.recording_studio_admin_section_keys_for(@admin_root, @admin_recording, nil)
    assert_includes keys, "terms"
  end

  test "admin widget register survives a code reload" do
    admin = RecordingStudioTermsAndConditions::Admin
    2.times do
      admin.reset_definition_constants!
      load RecordingStudioTermsAndConditions::Engine.root.join("lib/recording_studio_terms_and_conditions/admin.rb")
      admin.register!
    end

    assert RecordingStudioAdmin.widget_for("widgets.terms.terms_agreed")
    assert RecordingStudioAdmin.widget_for("widgets.terms.acceptances_over_time")
    assert RecordingStudioAdmin.resource_for("terms")
    assert_equal %w[
      widgets.terms.terms_agreed
      widgets.terms.privacy_agreed
      widgets.terms.acceptances_over_time
    ], admin::TermsSection.widget_usages.map(&:key)
    assert_empty admin::TermsScreen.widget_usages
  end

  test "admin terms index paginates like other kit tables" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    26.times do |index|
      workspace = Workspace.create!(name: "Page #{index} #{SecureRandom.hex(3)}")
      root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
      grant_write_access!(root, @admin)
      terms_library(@admin).record(RecordingStudioTermsAndConditions::Terms, actor: @admin) do |terms|
        terms.title = "Page #{index} #{SecureRandom.hex(3)}"
        terms.body = "Body #{index}."
      end
    end

    get recording_studio_terms_and_conditions.admin_terms_path
    assert_redirected_to "/admin/screens/recording_studio_terms"
  end

  test "term users paginates receipts" do
    sign_in @admin
    grant_workspace_access!(@admin, @workspace)
    switch_to_workspace(@admin_root)
    recording = terms_library(@admin).record(
      RecordingStudioTermsAndConditions::Terms,
      actor: @admin
    ) do |terms|
      terms.title = "Crowd"
      terms.body = "Many people tick this."
    end
    publish_terms!(recording, slug: "crowd-#{SecureRandom.hex(4)}")
    recording.reload
    26.times do |index|
      person = User.create!(
        email: "agree-#{index}-#{SecureRandom.hex(3)}@example.com",
        password: "Password",
        password_confirmation: "Password"
      )
      RecordingStudioTermsAndConditions.accept!(person, recording, { "source" => "clickwrap" })
    end

    get recording_studio_terms_and_conditions.admin_term_user_path(recording, recording.recordable_id)
    assert_response :success
    assert_equal 25, first_table_row_count

    get recording_studio_terms_and_conditions.admin_term_user_path(recording, recording.recordable_id), params: { page: 2 }
    assert_response :success
    page_two = first_table_row_count
    assert_operator page_two, :>, 0
    assert_operator page_two, :<=, 25
  end

  test "admin terms screen table paginates" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    26.times do |index|
      workspace = Workspace.create!(name: "Hub #{index} #{SecureRandom.hex(3)}")
      root = RecordingStudio.create_root_recording!(workspace, actor: recording_write_actor)
      grant_write_access!(root, @admin)
      terms_library(@admin).record(RecordingStudioTermsAndConditions::Terms, actor: @admin) do |terms|
        terms.title = "Hub #{index} #{SecureRandom.hex(3)}"
        terms.body = "Hub body #{index}."
      end
    end

    get "/admin/screens/recording_studio_terms/table"
    assert_response :success
    assert_select "table tbody tr", count: 25

    get "/admin/screens/recording_studio_terms/table", params: { page: 2 }
    assert_response :success
    page_two = css_select("table tbody tr").count
    assert_operator page_two, :>, 0
    assert_operator page_two, :<=, 25
  end

  test "admin who agreed screen table paginates" do
    sign_in @admin
    grant_workspace_access!(@admin, @workspace)
    switch_to_workspace(@admin_root)
    recording = terms_library(@admin).record(
      RecordingStudioTermsAndConditions::Terms,
      actor: @admin
    ) do |terms|
      terms.title = "Crowd hub"
      terms.body = "Many people tick this."
    end
    publish_terms!(recording, slug: "crowd-hub-#{SecureRandom.hex(4)}")
    26.times do |index|
      person = User.create!(
        email: "hub-agree-#{index}-#{SecureRandom.hex(3)}@example.com",
        password: "Password",
        password_confirmation: "Password"
      )
      RecordingStudioTermsAndConditions.accept!(person, recording, { "source" => "clickwrap" })
    end

    get "/admin/screens/recording_studio_terms_acceptances/table"
    assert_response :success
    assert_select "table tbody tr", count: 25

    get "/admin/screens/recording_studio_terms_acceptances/table", params: { page: 2 }
    assert_response :success
    page_two = css_select("table tbody tr").count
    assert_operator page_two, :>, 0
    assert_operator page_two, :<=, 25
  end

  test "who agreed lists one row per person and view opens their receipts" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    terms = publish_live_kind!(root, kind: "terms_and_condition", title: "House rules", slug: "house-#{SecureRandom.hex(3)}")
    privacy = publish_live_kind!(root, kind: "privacy_policy", title: "Quiet privacy", slug: "quiet-#{SecureRandom.hex(3)}")
    person = User.create!(
      email: "agreed-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    RecordingStudioTermsAndConditions.accept!(person, privacy, { "source" => "clickwrap" })
    RecordingStudioTermsAndConditions.accept!(person, terms, { "source" => "clickwrap" })

    get "/admin/screens/recording_studio_terms_acceptances/table"
    assert_response :success
    assert_select "table tbody tr", count: 1
    assert_includes response.body, person.email
    refute_select "a", text: "View"
    refute_includes response.body, "Actions"

    get RecordingStudioTermsAndConditions.admin_person_path("User", person.id)
    assert_response :success
    assert_includes response.body, person.email
    assert_includes response.body, "House rules"
    assert_includes response.body, "Quiet privacy"
    assert_includes response.body, "Terms and Conditions"
    assert_includes response.body, "Privacy Policy"
    titles = css_select("table tbody tr").map { |row| row.text }
    assert titles.first.include?("House rules")
    assert titles.last.include?("Quiet privacy")
  end

  test "dummy terms hub Flatpack Buttons render anchors from href" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    recording = publish_live_kind!(
      root,
      kind: "terms_and_condition",
      title: "House rules",
      slug: "house-rules-#{SecureRandom.hex(3)}"
    )

    get "/admin/sections/terms"
    assert_response :success
    edit_path = RecordingStudioTermsAndConditions.admin_term_path(recording)
    assert_select "a[href=?][data-fp-style=secondary]", edit_path, text: "Edit Terms"
    refute_select "button", text: "Edit Terms"
  end

  test "recording studio admin terms hub is reachable and write parks there" do
    sign_in @admin
    switch_to_workspace(@admin_root)

    root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    publish_live_kind!(root, kind: "terms_and_condition", title: "House rules", slug: "house-rules-#{SecureRandom.hex(3)}")
    publish_live_kind!(root, kind: "privacy_policy", title: "Quiet privacy", slug: "quiet-privacy-#{SecureRandom.hex(3)}")

    get "/admin/sections/terms"
    assert_response :success
    refute_select "header.fp-top-nav"
    assert_includes response.body, "Terms and Conditions"
    refute_includes response.body, "All versions"
    refute_includes response.body, ">Agree stats<"
    refute_select "a", text: "New"
    refute_select "a", text: "All versions"
    refute_select "a", text: "Agree stats"
    assert_select "a", text: "Edit Terms"
    assert_select "a", text: "Edit Privacy Policy"
    assert_select "a[data-fp-style=secondary]", text: "Terms and Condition page"
    assert_select "a[data-fp-style=secondary]", text: "Privacy Policy page"
    assert_select "a[href][data-fp-style=secondary]", text: "Edit Terms"
    refute_select "button", text: "New"
    refute_includes response.body, "Write terms"
    refute_includes response.body, "Every version"
    refute_includes response.body, "Old versions"
    refute_includes response.body, "Who agreed"
    assert_includes response.body, "widget_view_variant=card"
    refute_includes response.body, "widget_view_variant=compact"
    refute_includes response.body, "+ Access"
    refute_includes response.body, "/accesses"
    refute_includes response.body, "Terms demo"
    refute_select "a", text: "Sign out"

    get "/admin"
    assert_response :success

    get "/admin/sections"
    assert_response :success
  end

  test "engine admin pages require the Admin root, not a workspace" do
    sign_in @admin
    switch_to_workspace(@workspace)

    get recording_studio_terms_and_conditions.admin_terms_path
    assert_response :forbidden

    get recording_studio_terms_and_conditions.new_admin_term_path
    assert_response :forbidden
  end

  test "admin without workspace access still drafts on the shared library" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    clear_terms_on_write_workspace!

    post recording_studio_terms_and_conditions.admin_terms_path, params: {
      terms: { title: "House rules", body: "No yelling in the booth.", kind: "terms_and_condition" }
    }

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_includes response.body, "House rules"
  end

  test "admin hub cards count people who agreed and versions stay a table" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    terms = publish_live_kind!(root, kind: "terms_and_condition", title: "Live rules", slug: "live-#{SecureRandom.hex(3)}")
    privacy = publish_live_kind!(root, kind: "privacy_policy", title: "Live privacy", slug: "priv-#{SecureRandom.hex(3)}")
    draft = terms_library(@admin).record(RecordingStudioTermsAndConditions::Terms, actor: @admin) do |record|
      record.title = "Older draft"
      record.body = "Not live."
    end
    draft.update_columns(updated_at: 2.days.ago)
    person = User.create!(
      email: "counted-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    RecordingStudioTermsAndConditions.accept!(person, terms, { "source" => "clickwrap" })
    RecordingStudioTermsAndConditions.accept!(person, privacy, { "source" => "clickwrap" })

    get "/admin/screens/recording_studio_terms"
    assert_response :success
    assert_includes response.body, "All versions"
    refute_includes response.body, "widget_view_variant"

    get "/admin/screens/recording_studio_terms/table"
    titles = css_select("table tbody tr td:first-child").map { |cell| cell.text.strip }
    assert_operator titles.index("Live rules"), :<, titles.index("Older draft")

    get "/admin/sections/terms/widgets/widgets.terms.terms_agreed",
        params: { widget_usage_index: 0, widget_view_variant: "card" },
        headers: { "Sec-Fetch-Dest" => "empty", "Turbo-Frame" => "widget" }
    assert_response :success
    assert_includes response.body, "Terms and conditions"
    assert_includes response.body, "users agreed"
    assert_includes response.body, "text-5xl"

    get "/admin/sections/terms/widgets/widgets.terms.privacy_agreed",
        params: { widget_usage_index: 1, widget_view_variant: "card" },
        headers: { "Sec-Fetch-Dest" => "empty", "Turbo-Frame" => "widget" }
    assert_response :success
    assert_includes response.body, "Privacy Policy"
    assert_includes response.body, "users agreed"
    refute_includes response.body, "text-5xl font-bold\">users agreed"

    get "/admin/sections/terms/widgets/widgets.terms.acceptances_over_time",
        params: { widget_usage_index: 2 },
        headers: { "Sec-Fetch-Dest" => "empty", "Turbo-Frame" => "widget" }
    assert_response :success
    assert_includes response.body, "Agrees over time"
    assert_includes response.body, "Who agreed"
    assert_includes response.body, "/admin/screens/recording_studio_terms_acceptances"
    assert_includes response.body, 'data-controller="flat-pack--chart"'
    body = CGI.unescapeHTML(response.body)
    assert_includes body, '"name":"Agrees"'
    options_json = body[/'data-flat-pack--chart-options-value="(\{.*?\})"/, 1]
    options_json ||= body[/data-flat-pack--chart-options-value="(\{.*?\})"/, 1]
    assert options_json, "chart options payload missing"
    options = JSON.parse(options_json.gsub("&quot;", '"'))
    assert_equal false, options.dig("xaxis", "labels", "show")
    series_json = body[/'data-flat-pack--chart-series-value="(\[\{.*?\}\])"/, 1]
    series_json ||= body[/data-flat-pack--chart-series-value="(\[\{.*?\}\])"/, 1]
    assert series_json, "chart series payload missing"
    series = JSON.parse(series_json.gsub("&quot;", '"'))
    points = series.dig(0, "data")
    assert points&.all? { |point| point.is_a?(Hash) && point.key?("x") && point.key?("y") },
           "chart series must be { x:, y: } points"
    refute points&.any? { |point| point.is_a?(Array) }
    chart_total = Array(points).sum { |point| point.fetch("y", 0).to_i }
    period = RecordingStudioAdmin::Period.from_preset_key(
      RecordingStudioTermsAndConditions::Admin::AcceptancesOverTime::CHART_WINDOW
    )
    window_total = RecordingStudioTermsAndConditions::Acceptance.where(
      "accepted_at >= ? AND accepted_at <= ?",
      period.start_date.beginning_of_day,
      period.end_date.end_of_day
    ).count
    assert_operator chart_total, :>=, 2
    assert_equal window_total, chart_total
  end

  test "who agreed search matches email or profile name" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    recording = publish_live_kind!(
      RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor),
      kind: "terms_and_condition",
      title: "Searchable",
      slug: "search-#{SecureRandom.hex(3)}"
    )
    match = User.create!(
      email: "ada-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    other = User.create!(
      email: "other-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    RecordingStudioUser::Profile.create!(
      user: match, first_name: "Ada", last_name: "Lovelace", time_zone: "UTC"
    )
    RecordingStudioTermsAndConditions.accept!(match, recording, { "source" => "clickwrap" })
    RecordingStudioTermsAndConditions.accept!(other, recording, { "source" => "clickwrap" })

    get "/admin/screens/recording_studio_terms_acceptances/table", params: { name_or_email: "Ada" }
    assert_response :success
    assert_includes response.body, match.email
    refute_includes response.body, other.email

    get "/admin/screens/recording_studio_terms_acceptances/table", params: { name_or_email: match.email }
    assert_includes response.body, match.email
    refute_includes response.body, other.email
  end

  test "who agreed date range keeps people who agreed in the window" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    recording = publish_live_kind!(
      RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor),
      kind: "terms_and_condition",
      title: "Dated rules",
      slug: "dated-#{SecureRandom.hex(3)}"
    )
    old_person = User.create!(
      email: "old-agree-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    new_person = User.create!(
      email: "new-agree-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    stamp_acceptance!(old_person, recording, at: Time.utc(2026, 10, 2, 12))
    stamp_acceptance!(new_person, recording, at: Time.utc(2026, 10, 18, 12))

    get "/admin/screens/recording_studio_terms_acceptances"
    assert_response :success
    assert_includes response.body, 'name="date_range_preset"'
    assert_includes response.body, 'name="start_date"'
    assert_includes response.body, 'name="end_date"'
    assert_includes response.body, 'name="agreed_terms"'
    assert_includes response.body, 'name="agreed_privacy"'
    assert_includes response.body, "last_4_weeks"

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: { start_date: "2026-10-01", end_date: "2026-10-19" }
    assert_response :success
    assert_includes response.body, new_person.email
    assert_includes response.body, old_person.email

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: { start_date: "2026-10-17", end_date: "2026-10-19" }
    assert_response :success
    assert_includes response.body, new_person.email
    refute_includes response.body, old_person.email

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: { start_date: "2026-10-01", end_date: "2026-10-03", name_or_email: old_person.email }
    assert_includes response.body, old_person.email
    refute_includes response.body, new_person.email
  end

  test "who agreed filters people by agreed terms or privacy" do
    sign_in @admin
    switch_to_workspace(@admin_root)
    root = RecordingStudio.create_root_recording!(@workspace, actor: recording_write_actor)
    terms = publish_live_kind!(root, kind: "terms_and_condition", title: "Filter terms", slug: "ft-#{SecureRandom.hex(3)}")
    privacy = publish_live_kind!(root, kind: "privacy_policy", title: "Filter privacy", slug: "fp-#{SecureRandom.hex(3)}")
    terms_only = User.create!(
      email: "terms-only-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    privacy_only = User.create!(
      email: "privacy-only-#{SecureRandom.hex(3)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    RecordingStudioTermsAndConditions.accept!(terms_only, terms, { "source" => "clickwrap" })
    RecordingStudioTermsAndConditions.accept!(privacy_only, privacy, { "source" => "clickwrap" })

    window = { start_date: "2026-10-01", end_date: Date.current.iso8601 }

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: window.merge(agreed_terms: "yes")
    assert_response :success
    assert_includes response.body, terms_only.email
    refute_includes response.body, privacy_only.email

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: window.merge(agreed_privacy: "yes")
    assert_includes response.body, privacy_only.email
    refute_includes response.body, terms_only.email

    get "/admin/screens/recording_studio_terms_acceptances/table",
        params: window.merge(agreed_terms: "no")
    assert_includes response.body, privacy_only.email
    refute_includes response.body, terms_only.email
  end

  private

  def clear_terms_on_write_workspace!
    library = RecordingStudioTermsAndConditions.library_root
    return if library.blank?

    RecordingStudio::Recording.where(
      root_recording_id: library.id,
      recordable_type: RecordingStudioTermsAndConditions::Terms.name,
      trashed_at: nil
    ).update_all(trashed_at: Time.current)
  end

  def stamp_acceptance!(actor, recording, at:)
    terms = recording.recordable
    RecordingStudioTermsAndConditions::Acceptance.create!(
      actor: actor,
      terms_recording_id: recording.id,
      terms_id: terms.id,
      accepted_at: at,
      body_digest: RecordingStudioTermsAndConditions::BodyDigest.call(terms.body),
      provenance: { "source" => "admin_terms_test" }
    )
  end

  def publish_live_kind!(_root, kind:, title:, slug:)
    recording = terms_library(@admin).record(RecordingStudioTermsAndConditions::Terms, actor: @admin) do |terms|
      terms.title = title
      terms.body = "Bring headphones."
      terms.kind = kind
    end
    publish_terms!(recording, slug: slug)
    recording
  end

  def first_table_row_count
    table = css_select("table").find do |candidate|
      headers = candidate.css("thead th").map(&:text)
      headers.include?("Open") || headers.include?("Person")
    end
    return 0 unless table

    table.css("tbody tr").size
  end
end
