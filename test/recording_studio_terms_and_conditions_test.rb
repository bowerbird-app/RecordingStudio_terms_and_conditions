# frozen_string_literal: true

require "test_helper"

class RecordingStudioTermsAndConditionsTest < Minitest::Test
  def test_version_matches_release
    assert_equal "0.36.0", ::RecordingStudioTermsAndConditions::VERSION
  end

  def test_engine_exists
    assert_kind_of Class, ::RecordingStudioTermsAndConditions::Engine
  end

  def test_gemspec_pins_recording_studio_4_2
    gemspec = File.read(File.expand_path("../recording_studio_terms_and_conditions.gemspec", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"'
    assert_includes gemspec, 'spec.add_dependency "flat_pack", ">= 0.2.4"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_accessible", ">= 0.44.0", "< 2.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_admin", ">= 2.25.0", "< 3.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_metrics", ">= 0.9.0", "< 2.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_moveable", ">= 5.0", "< 7.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio_publishable", ">= 1.0.0", "< 2.0"'
    refute_includes gemspec, "recording_studio_user"
  end

  def test_gemspec_excludes_cursor_config
    spec = Gem::Specification.load(File.expand_path("../recording_studio_terms_and_conditions.gemspec", __dir__))
    cursor_files = spec.files.select { |path| path == ".cursor" || path.split("/").include?(".cursor") }

    assert_empty cursor_files, "gemspec must not package .cursor/ (got #{cursor_files.inspect})"
  end

  def test_cursor_environment_is_repo_managed_without_snapshot
    path = File.expand_path("../.cursor/environment.json", __dir__)
    json = JSON.parse(File.read(path))

    assert_equal "recording-studio-terms-and-conditions", json["name"]
    assert_equal ".cursor/install.sh", json["install"]
    assert_equal ".cursor/start.sh", json["start"]
    refute json.key?("snapshot"), "snapshot pins a Personal build and skips install"
    refute json.key?("agentCanUpdateSnapshot")
  end

  def test_cursor_install_still_fetches_skills
    install_script = File.read(File.expand_path("../.cursor/install.sh", __dir__))

    assert_includes install_script, "fetch-skills.sh"
  end

  # The pin lines are the strings the Gemfile must contain, so they stay on one line.
  # rubocop:disable Layout/LineLength
  def test_dummy_gemfile_pins_verified_4x_github_tags
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))

    assert_includes gemfile, 'gem "recording_studio", "~> 7.8", github: "bowerbird-app/RecordingStudio", tag: "v7.8.0"'
    assert_includes root_gemfile, 'gem "recording_studio", "~> 7.8", github: "bowerbird-app/RecordingStudio", tag: "v7.8.0"'
    assert_includes gemfile, 'gem "recording_studio_accessible", "~> 0.64", github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.64.0"'
    assert_includes root_gemfile, 'gem "recording_studio_accessible", "~> 0.64", github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.64.0"'
    assert_includes gemfile, 'gem "recording_studio_attachable", "~> 0.34", github: "bowerbird-app/RecordingStudio_attachable", tag: "v0.34.0"'
    assert_includes root_gemfile, 'gem "recording_studio_attachable", "~> 0.34", github: "bowerbird-app/RecordingStudio_attachable", tag: "v0.34.0"'
    assert_includes gemfile, 'gem "recording_studio_publishable", "~> 1.15", github: "bowerbird-app/RecordingStudio_publishable", tag: "v1.15.1"'
    assert_includes root_gemfile, 'gem "recording_studio_publishable", "~> 1.15", github: "bowerbird-app/RecordingStudio_publishable", tag: "v1.15.1"'
    assert_includes gemfile, 'gem "recording_studio_broadcasts", "~> 0.7", github: "bowerbird-app/RecordingStudio_broadcasts", tag: "v0.7.0"'
    assert_includes gemfile, 'gem "recording_studio_admin", "~> 2.25", github: "bowerbird-app/RecordingStudio_admin", tag: "v2.25.0"'
    assert_includes root_gemfile, 'gem "recording_studio_admin", "~> 2.25", github: "bowerbird-app/RecordingStudio_admin", tag: "v2.25.0"'
    assert_includes gemfile, 'gem "recording_studio_api", "~> 1.21", github: "bowerbird-app/RecordingStudio_api", tag: "v1.21.2"'
    assert_includes root_gemfile, 'gem "recording_studio_api", "~> 1.21", github: "bowerbird-app/RecordingStudio_api", tag: "v1.21.2"'
    assert_includes gemfile, 'gem "recording_studio_moveable", "~> 6.1", github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.1.0"'
    assert_includes root_gemfile, 'gem "recording_studio_moveable", "~> 6.1", github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.1.0"'
    assert_includes gemfile, 'gem "recording_studio_icons", "~> 0.5", github: "bowerbird-app/RecordingStudio_icons", tag: "v0.5.0"'
    assert_includes gemfile, 'gem "redis", "~> 5.3"'
    gemspec = File.read(File.expand_path("../recording_studio_terms_and_conditions.gemspec", __dir__))
    refute_includes gemspec, "recording_studio_api"
    assert_includes gemfile, 'gem "recording_studio_metrics", "~> 0.10", github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.10.0"'
    assert_includes root_gemfile, 'gem "recording_studio_metrics", "~> 0.10", github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.10.0"'
    assert_includes gemfile, 'gem "recording_studio_logs", "~> 0.9", github: "bowerbird-app/RecordingStudio_logs", tag: "v0.9.0"'
    assert_includes root_gemfile, 'gem "recording_studio_logs", "~> 0.9", github: "bowerbird-app/RecordingStudio_logs", tag: "v0.9.0"'
    assert_includes gemfile, 'gem "recording_studio_trashable", "~> 1.3", github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.3.0"'
    assert_includes root_gemfile, 'gem "recording_studio_trashable", "~> 1.3", github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.3.0"'
    assert_match(/recording_studio_trashable.*,\n\s+require: false/, gemfile)
    assert_match(/recording_studio_trashable.*,\n\s+require: false/, root_gemfile)
    assert_includes gemfile, 'gem "recording_studio_user", "~> 0.47", github: "bowerbird-app/RecordingStudio_users", tag: "v0.47.5"'
    refute_includes root_gemfile, "recording_studio_user"
    assert_includes gemfile, 'gem "puma", "8.1.2"'
    assert_includes root_gemfile, 'gem "puma", "8.1.2"'
    assert_includes gemfile, 'gem "msgpack", ">= 1.8.7"'
    refute_includes gemfile, "0b1d229693041093200420b318154ff07acca33e"
    refute_includes root_gemfile, "0b1d229693041093200420b318154ff07acca33e"
    assert_includes gemfile, 'gem "recording_studio_root_switchable", "~> 0.17", github: "bowerbird-app/RecordingStudio_root_switchable", tag: "v0.17.0"'
    assert_includes gemfile, 'gem "recording_studio_cache", "~> 0.8", github: "bowerbird-app/RecordingStudio_cache", tag: "v0.8.0"'
    assert_includes root_gemfile, 'gem "recording_studio_cache", "~> 0.8", github: "bowerbird-app/RecordingStudio_cache", tag: "v0.8.0"'
    assert_includes gemfile, 'gem "flat_pack", "~> 0.2", github: "bowerbird-app/flatpack", tag: "v0.2.33"'
    assert_includes root_gemfile, 'gem "flat_pack", "~> 0.2", github: "bowerbird-app/flatpack", tag: "v0.2.33"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_Internationalization", tag: "v0.3.0"'
    refute_includes gemspec, "recording_studio_internationalization"
    refute_includes gemfile, "recording_studio/v3.0.0"
    refute_includes gemfile, 'tag: "v0.1.133"'
    refute_includes gemfile, 'tag: "v0.5.3"'
    refute_includes gemfile, 'tag: "0.3.1"'
    notifications_line = gemfile.lines.find { |line| line.include?('gem "recording_studio_notifications"') }
    assert_includes notifications_line, 'gem "recording_studio_notifications", "~> 0.32", github: "bowerbird-app/RecordingStudio_notifications", tag: "v0.32.1"'
    refute_includes notifications_line, "require: false"
  end
  # rubocop:enable Layout/LineLength

  def test_dummy_users_confirmable_schema_skips_confirmation_for_seeded_users
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio_user.rb", __dir__))
    seeds = File.read(File.expand_path("dummy/db/seeds.rb", __dir__))
    helper = File.read(File.expand_path("dummy/test/test_helper.rb", __dir__))

    refute_includes initializer, "password_registration_confirmation"
    %w[confirmation_token confirmed_at confirmation_sent_at unconfirmed_email registered_with].each do |column|
      assert_includes schema, column
    end
    assert_includes schema, "create_table \"recording_studio_user_otp_challenges\""
    assert_includes schema, "create_table \"recording_studio_user_password_failures\""
    assert_includes schema, "create_table \"recording_studio_user_sign_in_locks\""
    assert_includes schema, "create_table \"recording_studio_user_sign_in_links\""
    assert_includes schema, "pending_profile_attributes"
    assert_includes schema, "title_key"
    assert_includes seeds, "skip_confirmation!"
    assert_includes helper, "skip_confirmation!"
  end

  def test_dummy_schema_includes_accessible_depends_on_recording_id
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20260911024811_add_depends_on_recording_id_to_recording_studio_accesses.rb",
        __dir__
      )
    )

    assert_includes schema, 't.uuid "depends_on_recording_id"'
    assert_includes schema, "index_recording_studio_accesses_on_depends_on_recording_id"
    assert_includes schema, 't.string "role", default: "view", null: false'
    assert_includes schema, "create_table \"recording_studio_access_invitations\""
    assert_includes schema, "create_table \"recording_studio_attachable_libraries\""
    assert_includes schema, "create_table \"recording_studio_attachable_placements\""
    refute_includes schema, 't.string "category"'
    refute_includes schema, "index_rstac_terms_on_category"
    refute_includes schema, "change_note"
    assert_includes migration, "add_column :recording_studio_accesses, :depends_on_recording_id, :uuid"
  end

  def test_template_does_not_ship_copied_core_hooks_or_base_service
    lib = File.expand_path("../lib/recording_studio_terms_and_conditions", __dir__)

    refute File.exist?(File.join(lib, "hooks.rb"))
    refute File.exist?(File.join(lib, "services/base_service.rb"))
    refute File.exist?(File.join(lib, "services/example_service.rb"))
  end

  def test_template_example_capability_is_gone_and_terms_capability_stays_opt_in
    lib = File.expand_path("../lib/recording_studio_terms_and_conditions", __dir__)
    entry = File.read(File.expand_path("../lib/recording_studio_terms_and_conditions.rb", __dir__))

    refute File.exist?(File.join(lib, "capabilities/example.rb"))
    refute_includes entry, "capabilities/example"
    refute RecordingStudio.registered_capabilities.key?(:example)
    assert_empty RecordingStudio.configuration.enabled_recordable_types_for(:example)

    terms_capability = File.read(File.join(lib, "capabilities/terms_and_conditions.rb"))
    assert_includes terms_capability, "RecordingStudio::Capabilities.include_for(:terms_and_conditions, **)"
    refute_includes terms_capability, "enable_capability"
    refute_includes terms_capability, "set_capability_options"
    refute RecordingStudio.capability_enabled?(:terms_and_conditions, for: "Folder")
    refute RecordingStudio.capability_enabled?(:terms_and_conditions, for: "Page")
    assert_empty RecordingStudio.configuration.enabled_recordable_types_for(:terms_and_conditions)
  end

  def test_terms_recordable_opts_into_publishable
    terms_source = File.read(File.expand_path("../app/models/recording_studio_terms_and_conditions/terms.rb", __dir__))
    acceptance_source = File.read(
      File.expand_path("../app/models/recording_studio_terms_and_conditions/acceptance.rb", __dir__)
    )

    assert_includes terms_source, 'label: "Terms"'
    assert_includes terms_source, 'self.table_name = "recording_studio_terms_and_conditions_terms"'
    assert_includes terms_source, 'DEFAULT_KIND = "terms_and_condition"'
    assert_includes terms_source, "privacy_policy"
    refute_includes terms_source, "DEFAULT_CATEGORY"
    refute_includes terms_source, "category_unique_in_workspace"
    refute_includes terms_source, "change_note"
    assert_includes terms_source, "RecordingStudio::Capabilities::Publishable.to"
    assert_includes terms_source, 'public_controller: "recording_studio_terms_and_conditions/published_terms"'
    assert_includes terms_source, 'path: "/terms/:uuid/:slug"'
    assert_includes terms_source, '"/privacy/:uuid/:slug"'
    assert_includes terms_source, "seo: true"
    refute_includes terms_source, "seo: false"
    assert_includes terms_source, "enable_capability(:accessible, on: self)"
    assert_includes acceptance_source, 'self.table_name = "recording_studio_terms_and_conditions_acceptances"'
    assert_includes acceptance_source, "def receipt_contract"
    assert_includes acceptance_source, "body_digest"
    refute_includes acceptance_source, "recording_studio_recordable"
  end

  def test_engine_keeps_product_migrations_and_drops_template_pages
    migrate_dir = File.expand_path("../db/migrate", __dir__)
    names = Dir.children(migrate_dir)

    refute_includes names, "20250101000001_create_recording_studio_terms_and_conditions_pages.rb"
    assert names.grep(/create_recording_studio_terms_and_conditions_terms/).any?
    assert names.grep(/create_recording_studio_terms_and_conditions_acceptances/).any?
    assert names.grep(/add_provenance_to_recording_studio_terms_and_conditions_acceptances/).any?
    assert names.grep(/add_body_digest_to_recording_studio_terms_and_conditions_acceptances/).any?
    create = File.read(File.join(migrate_dir, names.grep(/create_.*_acceptances/).first))
    provenance = File.read(File.join(migrate_dir, names.grep(/add_provenance_to_.*_acceptances/).first))
    unique = File.read(File.join(migrate_dir, names.grep(/unique_per_actor_and_version/).first))
    refute names.grep(/add_change_note_to_recording_studio_terms_and_conditions_terms/).any?
    refute names.grep(/add_category_to_recording_studio_terms_and_conditions_terms/).any?
    refute names.grep(/rename_kind_to_category_on_recording_studio_terms/).any?
    assert names.grep(/remove_category_and_change_note_from_recording_studio_terms/).any?
    assert names.grep(/add_kind_to_recording_studio_terms_and_conditions_terms/).any?
    create_terms_name = names.grep(/create_recording_studio_terms_and_conditions_terms/).first
    create_terms = File.read(File.join(migrate_dir, create_terms_name))
    refute_includes create_terms, "category"
    refute_includes create_terms, "change_note"
    kind_migration = File.read(File.join(migrate_dir, names.grep(/add_kind_to_recording_studio_terms/).first))
    assert_includes kind_migration, "terms_and_condition"
    assert_includes kind_migration, ":kind"
    assert_includes create, "unique: true"
    assert_includes create, "index_rstac_acceptances_on_actor_and_version"
    refute_includes provenance, "index_rstac_acceptances_on_actor_and_version"
    assert_includes unique, "unique: true"
    assert_includes unique, "if_exists: true"
    refute_includes unique, "UPDATE"
    refute File.read(File.join(migrate_dir, names.grep(/body_digest/).first)).include?("UPDATE")
  end

  def test_module_exposes_terms_acceptance_helpers
    source = File.read(File.expand_path("../lib/recording_studio_terms_and_conditions.rb", __dir__))

    assert_includes source, "def current_published_for(kind:"
    refute_includes source, "def current_published_for(root"
    refute_includes source, "category:"
    refute_includes source, "def current_published_by_category(root)"
    assert_includes source, "def current_published_by_kind"
    refute_includes source, "def current_published_by_kind(root)"
    assert_includes source, "def pending_published_for(actor)"
    refute_includes source, "def pending_published_for(actor, root)"
    assert_includes source, "def pending_published_list(actor, *)"
    refute_includes source, "def pending_published_list(actor, root)"
    assert_includes source, "def accepted?(actor, kind:"
    refute_includes source, "def accepted?(actor, root"
    assert_includes source, "def requires_acceptance?(actor)"
    refute_includes source, "def requires_acceptance?(actor, root)"
    assert_includes source, "def reaccepting?(actor)"
    refute_includes source, "def reaccepting?(actor, root)"
    assert_includes source, "def reaccepting_actors_for(recording_id:, terms_id:)"
    assert_includes source, "def accepted_any?(actor)"
    assert_includes source, "class NotLive < StandardError"
    helpers = %i[
      current_published_for
      current_published_by_kind
      pending_published_for
      pending_published_list
      accepted?
      requires_acceptance?
      accept!
      reaccepting?
      reaccepting_actors_for
      accepted_any?
    ]
    helpers.each do |helper|
      assert_includes RecordingStudioTermsAndConditions.singleton_methods, helper
    end
    refute_includes RecordingStudioTermsAndConditions.singleton_methods, :current_published_by_category
    assert_operator RecordingStudioTermsAndConditions::NotLive, :<, StandardError
    acceptance = File.read(
      File.expand_path("../lib/recording_studio_terms_and_conditions/terms_acceptance.rb", __dir__)
    )
    assert_includes acceptance, "currently_published?"
    assert_includes acceptance, "(publish_sort_key(recording) <=> publish_sort_key(winner)) != 1"
    refute_includes acceptance, "publish_sort_key(recording) <= publish_sort_key(winner)"
    assert_includes acceptance, "raise NotLive"
    refute_includes acceptance, "category:"
    refute_includes acceptance, "def current_published_by_category"
    refute_includes acceptance, "required_categories"
    assert_includes acceptance, "current_published_by_kind"
    assert_includes acceptance, "def accepted_any?(actor)"
    assert_includes acceptance, "Terms::KINDS"
    assert_includes acceptance, "Terms::CLICKWRAP_KINDS"
    assert_includes acceptance, "Terms.clickwrap?"
    assert File.exist?(engine_path("lib/recording_studio_terms_and_conditions/kind_presence.rb"))
    refute File.exist?(engine_path("lib/recording_studio_terms_and_conditions/category_uniqueness.rb"))
    refute File.exist?(engine_path("lib/recording_studio_terms_and_conditions/category_coverage.rb"))
  end

  def test_dummy_app_uses_recording_studio_default_layout
    application_controller_path = File.expand_path("dummy/app/controllers/application_controller.rb", __dir__)
    controller_source = File.read(application_controller_path)

    assert_includes controller_source, "recording_studio_layout"
    refute_includes controller_source, "UsesDefaultLayout"
    assert_includes controller_source, '"recording_studio/default_layout"'
    assert_includes controller_source, "devise_controller? ? \"application\""
    refute_includes controller_source, "flat_pack_sidebar"
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack_sidebar.html.erb", __dir__))
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))
    refute File.exist?(File.expand_path("dummy/app/views/devise/sessions/new.html.erb", __dir__))

    dummy_routes = File.read(File.expand_path("dummy/config/routes.rb", __dir__))
    assert_includes dummy_routes, "recording_studio_user_auth_for :users"
    assert_includes dummy_routes, "skip: %i[sessions registrations passwords]"
    assert_includes dummy_routes, "mount RecordingStudioUser::Engine"

    agree_helper_page = File.read(File.expand_path("dummy/app/views/agree_helpers/show.html.erb", __dir__))
    assert_includes agree_helper_page, "FlatPack::CodeBlock::Component"
    assert_includes agree_helper_page, "recording_studio_terms_continue_notice"
    refute_includes agree_helper_page, "Join"
    assert_includes agree_helper_page, "FlatPack::Button::Component"
    assert_includes agree_helper_page, 't("dummy.agree_helper.continue", default: "Continue")'
    assert_includes agree_helper_page, 't("dummy.agree_helper.accept", default: "Accept")'
    assert_includes agree_helper_page, "recording_studio_terms_agree_button"
    assert_includes agree_helper_page, 'source, "clickwrap"'
    assert_includes agree_helper_page, 'source, "continue_notice"'
  end

  def test_dummy_default_layout_head_loads_flatpack_application
    head = File.read(File.expand_path("dummy/app/views/recording_studio/_default_layout_head.html.erb", __dir__))
    layout = File.read(File.expand_path("dummy/app/views/layouts/recording_studio/default_layout.html.erb", __dir__))

    assert_includes head, 'stylesheet_link_tag "flat_pack/application"'
    assert_includes layout, 'stylesheet_link_tag "flat_pack/application"'
    assert_includes layout, 'stylesheet_link_tag "tailwind"'
    assert_includes layout, "dummy_document_attributes"
    assert_includes layout, "dummy_language_selector"
    refute_includes layout, "dummy_top_nav"
    refute_includes layout, "skip_top_nav"
    assert_includes layout, "with_back"
    assert_includes layout, "with_close"
    assert_includes layout, "with_item"
    refute_includes layout, "right_slot"
    refute_includes layout, "secondary_anchor_href"
    refute_includes layout, "page_nav_options"
    refute_includes layout, "url: back_url"
    refute_includes layout, "url: anchor_url"
    refute_includes layout, "max-w-3xl"
    refute_includes layout, "publishable_head_tags"
    assert_includes layout, "content_for(:document_title)"
    assert_includes layout, "content_for(:og_title)"
    assert_includes layout, "content_for(:og_url)"
    assert_includes layout, "skip_page_nav"
    assert_includes layout, "publishable_document_title"
    assert_includes layout, "page_nav_button_group"
    assert_includes layout, "layout_heading"

    helper = File.read(File.expand_path("dummy/app/helpers/application_helper.rb", __dir__))
    refute_includes helper, "def dummy_top_nav"
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack/_top_nav.html.erb", __dir__))
  end

  def test_agree_and_admin_views_skip_card_wrappers_and_echoed_tick_copy
    views = "app/views/recording_studio_terms_and_conditions"
    agree = engine_source("#{views}/acceptances/show.html.erb")
    admin_index = engine_source("#{views}/admin/terms/index.html.erb")
    admin_show = engine_source("#{views}/admin/terms/show.html.erb")
    admin_new = engine_source("#{views}/admin/terms/new.html.erb")
    public_show = engine_source("#{views}/published_terms/show.html.erb")
    controller = engine_source(
      "app/controllers/recording_studio_terms_and_conditions/application_controller.rb"
    )
    terms_model = engine_source("app/models/recording_studio_terms_and_conditions/terms.rb")

    assert_includes controller, "recording_studio_layout { RecordingStudioTermsAndConditions.configuration.layout }"
    assert_includes controller, 'layout "recording_studio/default_layout"'
    assert_includes terms_model, 'public_layout: "recording_studio/default_layout"'
    refute File.exist?(engine_path("app/views/layouts/recording_studio_terms_and_conditions/public.html.erb"))

    refute_includes agree, "FlatPack::Card::Component"
    refute_includes agree, "recording_studio_terms_agree("
    refute_includes agree, "recording_studio_terms_continue_notice"
    refute_includes agree, "mb-6"
    assert_includes agree, "agree_documents.each_with_index"
    refute_includes agree, "link: false"
    assert_includes agree, 'terms_copy("accept.view_terms")'
    assert_includes agree, "terms_accept_page_title"
    refute_includes agree, "terms_heading_date"
    refute_includes agree, "FlatPack::SectionTitle::Component"
    refute_includes agree, "terms_version_date"
    assert_includes agree, "published_terms/document"
    assert_includes agree, "terms_skip_page_nav"
    refute_includes agree, "terms_page_nav"
    assert_includes agree, "FlatPack::Button::Component"
    assert_includes agree, "FlatPack::Modal::Component"
    assert_includes agree, "max-w-xl"
    assert_includes agree, "pt-8"
    assert_includes agree, "justify-center"
    assert_includes agree, "items-center"
    assert_includes agree, 'class: "text-center"'
    refute_includes agree, "justify-end"
    refute_includes agree, "FlatPack::Collapse::Component"
    assert_includes agree, "terms_accept_page_title(@terms, reaccepting: @reaccepting)"
    assert_includes agree, 'text: terms_copy("accept.view_terms")'
    refute_includes agree, "terms_agree_heading(document)"
    refute_includes agree, "title: terms_agree_heading"
    refute_includes agree, 'title: "Terms"'
    refute_includes agree, "-mt-5 mb-6"
    helper = engine_source("app/helpers/recording_studio_terms_and_conditions/agree_helper.rb")
    continue_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/continue_notice_helper.rb")
    scroll_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/scroll_to_end_helper.rb")
    assert_includes helper, "include ScrollToEndHelper"
    assert_includes helper, "def recording_studio_terms_agree"
    refute_includes helper, "def recording_studio_terms_continue_notice"
    assert_includes continue_helper, "def recording_studio_terms_continue_notice"
    assert_includes continue_helper, "size: :xs"
    assert_includes continue_helper, "link: true"
    assert_includes continue_helper, 'class: "mt-3 mb-3"'
    refute_includes continue_helper, "mb-6"
    assert_includes continue_helper, "text-xs"
    assert_includes continue_helper, "surface-muted-content-color"
    assert_includes continue_helper, "continue_notice"
    assert_includes continue_helper, "FlatPack::Modal::Component"
    assert_includes continue_helper, "terms_standalone_document"
    assert_includes continue_helper, "color-primary"
    assert_includes continue_helper, "underline"
    assert_includes continue_helper, ":button"
    refute_includes continue_helper, 'href: "#'
    refute_includes continue_helper, "title: terms_agree_heading"
    refute_includes continue_helper, "terms_content(terms.body)"
    document = engine_source("#{views}/published_terms/_document.html.erb")
    assert_includes document, "FlatPack::PageTitle::Component"
    assert_includes document, "terms_heading_date"
    assert_includes document, "terms_content"
    assert_includes document, 'terms_copy("accept.heading_fallback")'
    assert_includes helper, "pending: nil"
    assert_includes helper, "recording_studio_terms_agree_label"
    copy_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/agree_copy_helper.rb")
    assert_includes copy_helper, "def terms_agree_heading"
    assert_includes copy_helper, "def terms_accept_page_title"
    assert_includes copy_helper, 'Copy.t("accept.updated.terms")'
    assert_includes copy_helper, 'Copy.t("accept.first.terms")'
    refute_includes copy_helper, 'Copy.t("accept.updated.privacy")'
    refute_includes copy_helper, 'Copy.t("accept.updated.both")'
    refute_includes copy_helper, 'Copy.t("accept.first.both")'
    locales = engine_source("config/locales/en.yml")
    assert_includes locales, "We have updated our terms and conditions."
    refute_includes locales, "We have updated our privacy policy."
    refute_includes locales, "We have updated our terms and conditions and privacy policy."
    refute_includes locales, "Terms and Conditions and Privacy Policy"
    assert_includes copy_helper, "def terms_users_subtitle"
    refute_includes copy_helper, "def terms_agree_subtitle"
    assert_includes helper, "requires_acceptance?"
    assert_includes helper, "link_terms: false"
    assert_includes scroll_helper, "def recording_studio_terms_scroll_to_end"
    assert_includes scroll_helper, "def recording_studio_terms_agree_button"
    assert_includes scroll_helper, "require_scroll_to_end"
    controller_js = engine_source(
      "app/javascript/recording_studio_terms_and_conditions/controllers/scroll_to_end_controller.js"
    )
    assert_includes controller_js, "shouldLockAgree"
    assert_includes controller_js, "sentinelIsObservable"
    assert_includes controller_js, "IntersectionObserver"
    assert_includes helper, "class: \"mt-3 mb-6\""
    refute_includes helper, "class: \"my-3\""
    assert_includes helper, "Copy.t(\"agree.terms\")"
    refute_includes helper, "Read the full terms"
    refute_includes helper, "form_with"
    application_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/application_helper.rb")
    assert_includes application_helper, "include TablePaginationHelper"
    assert_includes application_helper, "include DocumentNavHelper"
    assert_includes application_helper, "layout_heading:"
    assert_includes application_helper, "include ContinueNoticeHelper"
    pagination_helper = engine_source(
      "app/helpers/recording_studio_terms_and_conditions/table_pagination_helper.rb"
    )
    assert_includes pagination_helper, "def terms_table_pagination"
    assert_includes pagination_helper, "FlatPack::Pagination::Component"
    base_controller = engine_source(
      "app/controllers/recording_studio_terms_and_conditions/admin/base_controller.rb"
    )
    assert_includes base_controller, "include ::Pagy::Backend"
    table_page = engine_source("lib/recording_studio_terms_and_conditions/table_page.rb")
    assert_includes table_page, "SIZE = 25"
    assert_includes table_page, "def paginate_table"
    assert_includes table_page, "overflow: :last_page"
    date_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/terms_date_helper.rb")
    assert_includes application_helper, "include PublishedHeadTagsHelper"
    assert_includes application_helper, "include TermsDateHelper"
    assert_includes application_helper, "def terms_skip_page_nav"
    assert_includes application_helper, "skip_page_nav"
    assert_includes date_helper, "def terms_calendar_date"
    assert_includes date_helper, "def terms_heading_date"
    assert_includes date_helper, "%e %b %Y"
    refute_includes date_helper, "def terms_reaccept_notice"
    assert_includes application_helper, "def terms_content"
    assert_includes application_helper, "def terms_admin_hub_path"
    assert_includes application_helper, "FlatPack::Content::Component"
    refute_includes application_helper, "flat-pack-content-editor-content"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "helper RecordingStudioTermsAndConditions::ApplicationHelper"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "helper RecordingStudioTermsAndConditions::TermsDateHelper"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "CategoryUniqueness.install!"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/configuration.rb"), "agree_helpers"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/gate.rb"), "gate_exempt_controllers"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/gate.rb"), "pending_published_list"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/gate.rb"), "live_terms_on?"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/gate.rb"), "first_root_with_live_terms"
    refute_includes agree, "help_text"
    refute_includes agree, "Read them, tick the box"
    refute_includes agree, "FlatPack::Alert::Component"
    refute_includes agree, "terms_reaccept_notice"
    refute_includes agree, "terms_reaccept_alert_title"
    assert_includes agree, "space-y-4"
    assert_includes agree, "@reaccepting"
    assert_includes agree, 'text: terms_copy("accept.continue")'
    refute_includes agree, "Agree again"
    refute_includes copy_helper, "def terms_reaccept_alert_title"
    refute_includes public_show, "FlatPack::Card::Component"
    refute_includes public_show, "<article>"
    assert_includes public_show, "published_terms/document"
    refute_includes public_show, "-mt-5 mb-6"
    assert_includes admin_index, 'terms_register_nav("New"'
    assert_includes admin_index, "layout_heading: true"
    refute_includes admin_index, "page_title.slot"
    assert_includes admin_index, 'title: "Published"'
    refute_includes admin_index, 'title: "Category"'
    refute_includes admin_index, 'title: "Coverage"'
    refute_includes admin_index, 'name: "category"'
    refute_includes admin_index, "category_select_options"
    assert_includes admin_index, "terms_admin_hub_path"
    assert_includes admin_index, 'title: "Terms and Conditions"'
    assert_includes admin_index, 'terms_copy("kinds.terms")'
    refute_includes admin_index, '|| "Terms and Conditions"'
    assert_includes admin_index, "icon: :plus"
    refute_includes admin_index, 'text: "Write terms"'
    assert_includes admin_show, "terms_document_page"
    assert_includes admin_show, "current: :current"
    assert_includes admin_show, "terms_version_label"
    assert_includes admin_show, '"Live"'
    assert_includes admin_show, '"Draft"'
    assert_includes admin_show, 'text: "View live page"'
    assert_includes admin_show, "Not published yet"
    assert_includes admin_show, "terms_content"
    refute_includes admin_show, "FlatPack::PageTitle::Component"
    refute_includes admin_show, "kind_label"
    assert_includes engine_source("#{views}/admin/terms/text.html.erb"), "terms_content"
    assert_includes engine_source("#{views}/admin/terms/text.html.erb"), "terms_document_nav"
    changes = engine_source("#{views}/admin/terms/changes.html.erb")
    assert_includes changes, "terms_document_page"
    assert_includes changes, "current: :changes"
    assert_includes changes, "terms_release_hold"
    assert_includes changes, 'text: "Release"'
    assert_includes changes, "style: :primary"
    assert_includes admin_show, "terms_publishable_quick_actions"
    refute_includes admin_show, 'text: "Publish"'
    refute_includes admin_show, "Public page"
    assert_includes public_show, "publishable_preview_badge"
    assert_includes public_show, "terms_published_head_tags"
    assert_includes public_show, "content_for :head"
    assert_includes public_show, "@terms&.title.presence"
    assert_includes public_show, "layout_heading"
    assert_includes public_show, "heading: false"
    refute_includes public_show, '|| "Terms"'
    refute_includes public_show, "publishable_document_title"
    refute_includes public_show, "seo_head_tags"
    assert_includes application_helper, "def terms_publishable_quick_actions"
    assert_includes application_helper, "EnsureChild"
    assert_includes controller, "RecordingStudioPublishable::ApplicationHelper"
    document_nav = engine_source("app/helpers/recording_studio_terms_and_conditions/document_nav_helper.rb")
    assert_includes document_nav, "register_page_nav"
    assert_includes document_nav, '[:current, "Current"]'
    assert_includes document_nav, '[:edit, "Edit"]'
    assert_includes document_nav, '[:changes, "Unreleased changes"]'
    assert_includes document_nav, '[:history, "Agreement history"]'
    assert_includes document_nav, "def terms_document_subtitle"
    assert_includes document_nav, "casecmp?"
    assert_includes document_nav, "FlatPack::Badge::Component"
    refute_includes admin_show, "Who agreed"
    refute_includes admin_show, 'text: "Edit sections"'
    refute_includes admin_show, "snapshot"
    users = engine_source("#{views}/admin/term_users/index.html.erb")
    version = engine_source("#{views}/admin/term_users/show.html.erb")
    assert_includes users, "terms_document_page"
    assert_includes users, "current: :history"
    assert_includes users, "terms_users_subtitle"
    assert_includes users, "terms_current_agreement_count"
    assert_includes users, "terms_table_pagination"
    assert_includes version, "Nobody has agreed to this version yet."
    refute_includes version, "ticks the box"
    refute_includes engine_source("app/helpers/recording_studio_terms_and_conditions/agree_copy_helper.rb"),
                    "ticked the box"
    assert_includes engine_source("config/routes.rb"), 'controller: "term_users"'
    refute_includes admin_new, "FlatPack::Card::Component"
    refute_includes admin_new, "card.footer"
    assert_includes admin_new, 'class="inline-block"'
    assert_includes admin_new, "terms_admin_hub_path"
    refute_includes admin_new, "skip_top_nav"
    assert_includes admin_new, "New Terms and Conditions"
    refute_includes admin_new, "Write terms"
    sections_index = engine_source("#{views}/admin/sections/index.html.erb")
    section_show = engine_source("#{views}/admin/sections/show.html.erb")
    section_edit = engine_source("#{views}/admin/sections/edit.html.erb")
    reorder = engine_source("#{views}/admin/shared/_reorder_modal.html.erb")
    clause_edit = engine_source("#{views}/admin/clauses/edit.html.erb")
    assert_includes sections_index, "terms_document_page"
    assert_includes sections_index, "current: :edit"
    assert_includes sections_index, 'text: "Section"'
    assert_includes sections_index, 'icon: "plus"'
    refute_includes sections_index, 'text: "Add section"'
    assert_includes sections_index, "Reorder"
    assert_includes sections_index, "FlatPack::Grid::Component"
    assert_includes sections_index, "FlatPack::Card::Component"
    assert_includes sections_index, "border: :default"
    assert_includes sections_index, 'text: "Edit section name"'
    assert_includes sections_index, 'text: "Edit clauses"'
    assert_includes sections_index, 'text: "Delete"'
    assert_includes sections_index, "destructive: true"
    assert_includes sections_index, 'turbo_confirm: "Remove this section?"'
    refute_includes section_show, "section[heading]"
    refute_includes section_show, "Save heading"
    refute_includes section_show, "edit_admin_term_section_path"
    refute_includes section_show, 'text: "Remove"'
    refute_includes section_show, "Remove this section?"
    assert_includes section_show, "FlatPack::Grid::Component"
    assert_includes section_show, "FlatPack::Card::Component"
    assert_includes section_show, "border: :default"
    assert_includes section_show, "leading: clause.number"
    assert_includes section_show, "terms_body(clause.body)"
    assert_includes section_show, 'text: "Edit clause"'
    assert_includes section_show, "edit_admin_term_clause_path"
    assert_includes section_show, 'text: "Delete"'
    assert_includes section_show, "destructive: true"
    assert_includes section_show, 'turbo_confirm: "Remove this clause?"'
    assert_includes section_show, "terms_clause_preview(clause.body)"
    assert_includes section_edit, "section[heading]"
    assert_includes section_edit, 'text: "Save"'
    assert_includes section_edit, 'text: "Cancel"'
    refute_includes section_edit, "style: :primary"
    assert_includes reorder, "moving_recording_id"
    assert_includes reorder, "target_position"
    assert_includes reorder, "orderable: true"
    refute_includes clause_edit, "clause[title]"
    refute_includes clause_edit, "FlatPack::Card::Component"
    assert_includes clause_edit, 'class="inline-block"'
    refute File.exist?(engine_path("#{views}/admin/terms/edit.html.erb"))
    refute_includes admin_show, "FlatPack::Card::Component"
    assert_includes admin_index, "FlatPack::Table::Component"
    assert_includes admin_index, "terms_table_pagination"
    assert_includes admin_index, "terms_rows"
    assert_includes admin_index, 'title: "Open"'
    refute_includes admin_index, "min_width: :lg"
    form = engine_source("#{views}/admin/terms/_form.html.erb")
    assert_includes form, "terms_body_editor"
    assert_includes form, "FlatPack::Select::Component"
    assert_includes form, "terms[kind]"
    assert_includes form, "kind_label_for"
    refute_includes form, "terms[category]"
    refute_includes form, "change_note"
    refute_includes form, "category_select_options"
    assert_includes form, "gap-6"
    assert_includes form, "flat-pack-input-wrapper]:border-0"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/sample_terms.rb"), "Using the booth"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/sample_terms.rb"),
                    'TITLE = "Terms and Conditions v1.0"'
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/sample_terms.rb"),
                    "When something breaks"
    dummy_seeds = File.read(File.expand_path("dummy/db/seeds.rb", __dir__))
    assert_includes dummy_seeds, 'slug: "terms-and-conditions"'
    assert_includes dummy_seeds, 'slug: "privacy-policy"'
    assert_includes dummy_seeds, "KIND_PRIVACY"
    refute_includes dummy_seeds, "studio-terms"
    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))
    assert_includes importmap, "@tiptap/core"
    assert_includes importmap, "flat_pack/tiptap"
    assert_includes importmap, "recording_studio_terms_and_conditions/controllers"
    assert_includes importmap, "File.expand_path"
    assert_includes importmap, 'pin "@hotwired/turbo-rails", to: "turbo.min.js"'
    application_js = File.read(File.expand_path("dummy/app/javascript/application.js", __dir__))
    assert_includes application_js, 'import "@hotwired/turbo-rails"'
    accept = engine_source("#{views}/acceptances/show.html.erb")
    refute_includes accept, "recording_studio_terms_scroll_to_end"
    assert_includes accept, "recording_studio_terms_agree_button"
    assert_includes accept, "require_scroll_to_end: false"
    app_controller = engine_source("app/controllers/recording_studio_terms_and_conditions/application_controller.rb")
    assert_includes app_controller, "ensure_flatpack_application_stylesheet"
    assert_includes app_controller, 'stylesheet_link_tag("flat_pack/application"'
    scroll_helper = engine_source("app/helpers/recording_studio_terms_and_conditions/scroll_to_end_helper.rb")
    assert_includes scroll_helper, "style: :primary"
    controller_js = "app/javascript/recording_studio_terms_and_conditions/controllers/scroll_to_end_controller.js"
    assert File.exist?(engine_path(controller_js))
  end

  def test_dummy_login_layout_keeps_flatpack_assets_without_tight_main_offset
    application_layout = File.read(File.expand_path("dummy/app/views/layouts/application.html.erb", __dir__))

    assert_includes application_layout, "dummy_document_attributes"
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/variables"'
    assert_includes application_layout, "javascript_importmap_tags"
    assert_includes application_layout, "min-h-screen"
    refute_includes application_layout, "mt-28"
    refute_includes application_layout, "flat_pack_sidebar"
  end

  def test_dummy_tailwind_keeps_flatpack_theme_selection_in_flatpack
    tailwind_source = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))

    assert_includes tailwind_source, '@import "./bundled_sources.css"'
    assert_includes tailwind_source, "vendor/engines"
    refute_includes tailwind_source, "/usr/local"
    refute_includes tailwind_source, "hostedtoolcache"
    refute_includes tailwind_source, "@theme"
    refute_includes tailwind_source, ":root {"
    refute_includes tailwind_source, "--color-fp-primary"
  end

  def test_recording_studio_keeps_strict_recordable_declarations_enabled
    initializer_path = File.expand_path("dummy/config/initializers/recording_studio.rb", __dir__)
    initializer_source = File.read(initializer_path)

    assert_includes initializer_source, "config.require_recordable_declarations = true"
    assert_includes initializer_source, "AdminRoot"
    assert_includes initializer_source, "RecordingStudioTermsAndConditions::Terms"
    assert_includes initializer_source, "RecordingStudioUser::People"
    assert_includes initializer_source, "RecordingStudioPublishable::Publishable"
    assert_includes initializer_source, "config.authorize_write"
    assert_includes initializer_source, "AccessCreationContext"
    assert_includes initializer_source, "RecordingStudioAccessible.authorized?"
    refute_match(/authorize_write\s*=\s*->\(actor:, \*\*\) \{ actor\.present\? \}/, initializer_source)
    assert_includes initializer_source, "RecordingStudioUser::Profile"
    refute_includes initializer_source, "config.include_children"
    refute_includes initializer_source, "config.features."
    refute_includes initializer_source, "v3"
  end

  def test_dummy_readme_explains_dummy_app_purpose
    readme_path = File.expand_path("dummy/README.md", __dir__)
    readme_source = File.read(readme_path)

    assert_includes readme_source, "This Rails app exists to validate the Recording Studio Terms and Conditions addon"
    assert_includes readme_source, "/recording_studio"
    assert_includes readme_source, "redirects to `/`"
    refute_includes readme_source, "flat_pack_sidebar"
  end

  def test_product_readme_is_the_addon_guide
    readme = File.read(File.expand_path("../README.md", __dir__))

    internals_docs = File.join("docs", %w[gem template].join("_"))
    old_module = %w[Gem Template].join

    assert_includes readme, "RecordingStudio"
    assert_includes readme, "recording_studio_terms_and_conditions"
    assert_includes readme, "RecordingStudioTermsAndConditions"
    assert_includes readme, "https://github.com/bowerbird-app/RecordingStudio_terms_and_conditions"
    assert_includes readme, "recording-studio-gems"
    assert_includes readme, "require_scroll_to_end"
    assert_includes readme, "Upgrading from 0.3.x"
    assert_includes readme, "pending_published_list"
    assert_includes readme, "accept_pending"
    assert_includes readme, "TermsAndConditions.to"
    assert_includes readme, "published.recording_studio_terms_and_conditions"
    assert_includes readme, "reaccepting_actors_for"
    assert_includes readme, "terms_reacceptance"
    assert_includes readme, "Rails.error.report"
    assert_includes readme, "no foreign key to users"
    assert_includes readme, "host's N+1"
    assert_includes readme, "authorize_write"
    assert_includes readme, "MIGRATION_NOTES.md"
    assert_includes readme, "recording_studio.terms_and_conditions"
    refute_includes readme, "come later"
    assert_includes readme, "#{internals_docs}/"
    assert_includes readme, "v6.5.0"
    assert_includes readme, "v6.3.0"
    assert_includes readme, "v0.1.341"
    assert_includes readme, "v2.9.1"
    assert_includes readme, "v0.12.3"
    assert_includes readme, "v0.12.2"
    assert_includes readme, "v0.3.1"
    assert_includes readme, "v0.18.1"
    assert_includes readme, "v0.11.5"
    assert_includes readme, "v0.31.0"
    assert_includes readme, "v0.24.2"
    assert_includes readme, "v0.24.1"
    assert_includes readme, "v0.27.1"
    assert_includes readme, "v0.27.0"
    assert_includes readme, "v0.7.0"
    assert_includes readme, "recording_studio_metrics"
    assert_includes readme, "v0.2.0"
    assert_includes readme, "/recording_studio_api/apis/operations/v1/metrics/terms_acceptances/total"
    refute_includes readme, "Internal template"
    refute_includes readme, old_module
    refute_includes readme, "v0.1.133"
    refute_includes readme, "v3 declarations"
    refute_includes readme, "RecordingStudio v3"
    refute_includes readme, "ExampleService"
    refute_includes readme, "recording_studio/v3.0.0"
  end

  def test_product_gemspec_points_at_this_repo
    gemspec = File.read(File.expand_path("../recording_studio_terms_and_conditions.gemspec", __dir__))
    template_repo = "RecordingStudio_#{%w[gem template].join('_')}"

    assert_includes gemspec, 'spec.name        = "recording_studio_terms_and_conditions"'
    assert_includes gemspec, "https://github.com/bowerbird-app/RecordingStudio_terms_and_conditions"
    refute_includes gemspec, "internal template"
    refute_includes gemspec, "addon template for Rails engines"
    refute_includes gemspec, template_repo
    refute_includes gemspec, "https://github.com/bowerbird-app/recording_studio_terms_and_conditions"
    refute_includes gemspec, "come later"
    assert_includes gemspec, "clickwrap Agree screen"
    assert_includes gemspec, "Publishable public URL"
  end

  def test_dummy_home_page_uses_demo_title_only
    view_path = File.expand_path("dummy/app/views/home/index.html.erb", __dir__)
    view_source = File.read(view_path)

    assert_includes view_source, 'title: "Terms demo"'
    assert_includes view_source, 'subtitle: "This dummy app is the browser-facing demo surface for the addon."'
    assert_includes view_source, 'text: "Admin"'
    assert_includes view_source, 'text: "Terms and Condition page"'
    assert_includes view_source, 'text: "Privacy Policy page"'
    assert_includes view_source, 'text: "Helper"'
    assert_includes view_source, "dummy_published_page_url"
    assert_includes view_source, "dummy_page_nav"
    refute_includes view_source, "FlatPack::Card::Component"
    refute_includes view_source, 'text: "Write terms"'
    refute_includes view_source, 'title: "Demo"'
    refute_includes view_source, "FlatPack::Breadcrumb::Component"
  end

  def test_dummy_docs_pages_use_minimal_flatpack_documentation_components
    docs_view_paths = Dir[File.expand_path("dummy/app/views/docs/*.html.erb", __dir__)].reject do |view_path|
      File.basename(view_path).start_with?("_")
    end
    refute_empty docs_view_paths

    docs_view_paths.each do |view_path|
      view_source = File.read(view_path)

      assert_includes view_source, "dummy_page_nav"
      assert_includes view_source, "FlatPack::PageTitle::Component"
      refute_includes view_source, "FlatPack::Card::Component"
      refute_includes view_source, "FlatPack::Breadcrumb::Component"
    end

    methods_view = File.read(File.expand_path("dummy/app/views/docs/methods.html.erb", __dir__))
    assert_includes methods_view, "FlatPack::SectionTitle::Component"
    assert_includes methods_view, "FlatPack::CodeBlock::Component"

    gem_views_view = File.read(File.expand_path("dummy/app/views/docs/gem_views.html.erb", __dir__))
    assert_includes gem_views_view, "FlatPack::Table::Component"
    assert_includes gem_views_view, "FlatPack::Pagination::Component"
    refute_includes gem_views_view, "FlatPack::List::Component"

    recordable_types_view = File.read(File.expand_path("dummy/app/views/docs/recordable_types.html.erb", __dir__))
    assert_includes recordable_types_view, "FlatPack::List::Component"
    refute_includes recordable_types_view, "v3 parent/root"

    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_dummy_recordings_tree_view_omits_structure_section_copy
    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))

    assert_includes recordings_tree_view, 'title: "Recordings tree"'
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    recording_tree_partial = File.read(File.expand_path("dummy/app/views/docs/_recording_tree_node.html.erb", __dir__))
    assert_includes recording_tree_partial, "parent_builder.node"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_engine_ships_clickwrap_and_admin_views
    engine_root = File.expand_path("..", __dir__)

    views = "app/views/recording_studio_terms_and_conditions"
    assert File.exist?(File.join(engine_root, views, "acceptances/show.html.erb"))
    assert File.exist?(File.join(engine_root, views, "admin/terms/index.html.erb"))
    assert File.exist?(File.join(engine_root, views, "admin/term_users/index.html.erb"))
    assert File.exist?(File.join(engine_root, views, "published_terms/show.html.erb"))
    assert File.exist?(File.join(engine_root, views, "published_terms/_document.html.erb"))
    routes = File.read(File.join(engine_root, "config/routes.rb"))
    assert_includes routes, "resource :acceptance"
    assert_includes routes, 'request.script_name}/acceptance"'
    assert_includes routes, "resources :terms"
    admin_rb = File.join(engine_root, "lib/recording_studio_terms_and_conditions/admin.rb")
    over_time = File.join(engine_root, "lib/recording_studio_terms_and_conditions/admin/acceptances_over_time.rb")
    admin = File.read(admin_rb) + File.read(over_time)
    assert_includes admin, 'key "terms"'
    assert_includes admin, "paginate per_page: 25"
    assert_includes admin, 'text: "All versions"'
    assert_includes admin, 'text: "New"'
    assert_includes admin, 'title "Who agreed"'
    refute_includes admin, 'text: "View"'
    refute_includes admin, "column :actions"
    assert_includes admin, 'title: "Agreed terms"'
    assert_includes admin, 'title: "Agreed privacy"'
    assert_includes admin, 'text: "Terms and Condition page"'
    assert_includes admin, 'text: "Privacy Policy page"'
    assert_includes admin, 'text: "Edit Terms"'
    assert_includes admin, 'text: "Edit Privacy Policy"'
    assert_includes admin, "style: :secondary"
    refute_includes admin, "link :write"
    assert_includes admin, 'text: "Admin Sections"'
    assert_includes admin, 'title "Terms and Conditions"'
    assert_includes admin, 'title "All versions"'
    refute_includes admin, "Old versions"
    assert_includes admin, 'title "Users"'
    assert_includes admin, 'title "Terms and conditions"'
    assert_includes admin, 'title "Privacy Policy"'
    assert_includes admin, "users agreed"
    refute_includes admin, 'title "Live"'
    refute_includes admin, 'title "Agrees"'
    assert_includes admin, "access_avatars false"
    assert_includes admin, 'widget "widgets.terms.terms_agreed", view_variant: :card'
    assert_includes admin, 'widget "widgets.terms.privacy_agreed", view_variant: :card'
    assert_includes admin, 'widget "widgets.terms.acceptances_over_time"'
    assert_includes admin, "terms_acceptances.over_time"
    assert_includes admin, 'link_label "Who agreed"'
    assert_includes admin, 'title "Agrees over time"'
    assert_includes admin, "filter :name_or_email"
    assert_includes admin, "filter :date_range, field: :accepted_at"
    assert_includes admin, "default: AcceptancesOverTime::DEFAULT_WINDOW"
    assert_includes admin, "DEFAULT_WINDOW = :last_4_weeks"
    assert_includes admin, "CHART_WINDOW = :last_30_days"
    assert_includes admin, "xaxis: { labels: { show: false } }"
    assert_includes admin, "filter :agreed_terms"
    assert_includes admin, "filter :agreed_privacy"
    assert_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "/screens/recording_studio_terms"
    refute_includes admin, "view_variant: :compact"
    assert_includes admin, "class TermsResource"
    assert_includes admin, 'admin_action "terms.show"'
    assert_includes admin, 'admin_action "terms.edit"'
    assert_includes admin, 'admin_action "terms.users"'
    assert_includes admin, "register_resource(TermsResource)"
    assert_includes admin, "register_widget!"
    assert_includes admin, "reset_definition_constants!"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "reset_definition_constants!"
    assert_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/base_controller.rb"),
                    "AdminActionAuditing"
    base_controller = engine_source("app/controllers/recording_studio_terms_and_conditions/admin/base_controller.rb")
    refute_includes base_controller, "Api::AdminGate"
    refute_includes base_controller, "const_missing"
    assert_includes base_controller, 'Copy.t("errors.not_allowed"'
    handlers = engine_source("lib/recording_studio_terms_and_conditions/api/admin_handlers.rb")
    refute_includes handlers, "const_missing"
    assert_includes handlers, 'FORBIDDEN = "You\'re not allowed to do this action"'
    assert_includes handlers, 'Copy.t("errors.not_allowed", default: FORBIDDEN)'
    assert_includes engine_source("config/locales/en.yml"),
                    "You're not allowed to do this action"
    refute_includes base_controller, "return true unless defined?(RecordingStudioAccessible)"
    assert_includes base_controller, "return false unless defined?(RecordingStudioAccessible)"
    assert_includes base_controller, "RecordingStudioAccessible.authorized?"
    refute_includes base_controller, "RecordingStudioAccessible.admin?"
    assert_includes base_controller, "library_root"
    assert_includes base_controller, "def terms_scope"
    refute_includes base_controller, "parent_recording_id: nil"
    people = engine_source("app/controllers/recording_studio_terms_and_conditions/admin/people_controller.rb")
    assert_includes people, "authorize_terms_resource!(:users, record: terms_scope.first)"
    assert_includes people, "terms_scope.select(:id)"
    refute_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "def terms_scope"
    assert_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "perform_recording_studio_admin_action!"
    assert_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "Outline.release"
    refute_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "TermsWrite.call"
    assert File.exist?(engine_path("lib/recording_studio_terms_and_conditions/terms_write.rb"))
    assert File.exist?(engine_path("lib/recording_studio_terms_and_conditions/terms_create.rb"))
    assert_includes engine_source("app/controllers/recording_studio_terms_and_conditions/admin/terms_controller.rb"),
                    "TermsCreate.call"
    assert File.exist?(engine_path("lib/recording_studio_terms_and_conditions/sole_live.rb"))
    assert File.exist?(engine_path("lib/recording_studio_terms_and_conditions/published.rb"))
    published = engine_source("lib/recording_studio_terms_and_conditions/published.rb")
    assert_includes published, "SoleLive.call"
    assert_includes published, "Rails.error.report"
    assert_includes published, "idempotency_key"
    assert_includes published, "created_claim?"
    assert_includes published, "instrument_terms_event"
    assert_includes published, "SoleLive.write_actor_for"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/terms_acceptance.rb"),
                    "def terms_recordings_for"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/sole_live.rb"),
                    "def self.terms_recordings_for"
    sole_live = engine_source("lib/recording_studio_terms_and_conditions/sole_live.rb")
    assert_includes sole_live, "RecordingStudio::ActorRequired"
    refute_includes sole_live, "filter_map(&:actor)"
    refute_includes sole_live, "events.reorder"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/terms_write.rb"), "fork_draft"
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/sole_live.rb"), "status: \"draft\""
    assert_includes engine_source("lib/recording_studio_terms_and_conditions/terms_acceptance.rb"),
                    "sibling_terms_recording_ids"
    refute File.exist?(engine_path("lib/recording_studio_terms_and_conditions/admin_widget_card.rb"))
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "AdminWidgetCard"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions.rb"),
                    "admin_widget_card"
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "FlatpackButtonHrefFromUrl"
    refute File.exist?(engine_path("lib/recording_studio_terms_and_conditions/flatpack_button_href_from_url.rb"))
    refute_includes engine_source("lib/recording_studio_terms_and_conditions/engine.rb"),
                    "HideAdminAccessAvatars"
    refute File.exist?(engine_path("lib/recording_studio_terms_and_conditions/hide_admin_access_avatars.rb"))
    refute_includes engine_source("lib/recording_studio_terms_and_conditions.rb"),
                    "hide_admin_access_avatars"
    assert_includes admin, 'admin_screen_path("recording_studio_terms")'
    assert_includes admin, "column :published"
    refute_includes admin, "column :category"
    assert_includes admin, "column :kind"
    assert_includes admin, "kind_label"
    refute_includes admin, "category_label"
    assert_includes admin, "admin_write_path"
    assert_includes admin, "admin_hub_path"
    dummy_routes = File.read(File.join(engine_root, "test/dummy/config/routes.rb"))
    assert_includes dummy_routes, "mount RecordingStudioTermsAndConditions::Engine"
    assert_includes dummy_routes, "mount RecordingStudioPublishable::Engine"
    assert_includes dummy_routes, "recording_studio_admin_for :admin"
    assert File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/gate.rb"))
    assert File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/forces_acceptance.rb"))
    refute File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/users_auth_redirect.rb"))
    assert File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/acceptance_gate_installer.rb"))
    assert File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/signup_registration.rb"))
    refute File.exist?(File.join(engine_root, "lib/recording_studio_terms_and_conditions/signup_acceptance.rb"))
    extra_fields = "app/views/recording_studio_user/auth/registrations/_extra_fields.html.erb"
    refute File.exist?(File.join(engine_root, extra_fields))
    signup_notice = "app/views/recording_studio_terms_and_conditions/_signup_notice.html.erb"
    assert File.exist?(File.join(engine_root, signup_notice))
    skill = File.join(engine_root, ".github/skills/recording-studio-terms-and-conditions/SKILL.md")
    assert File.exist?(skill)
    assert_includes File.read(skill), "recording-studio-gems"
    assert_includes File.read(skill), "Upgrade (0.4.x → 0.5.0)"
    assert_includes File.read(skill), "Upgrade (0.5.0 → 0.6.0)"
    assert_includes File.read(skill), "Upgrade (0.6.0 → 0.6.1)"
    assert_includes File.read(skill), "Upgrade (0.6.1 → 0.6.2)"
    assert_includes File.read(skill), "Upgrade (0.6.2 → 0.6.3)"
    assert_includes File.read(skill), "Upgrade (0.6.3 → 0.6.4)"
    assert_includes File.read(skill), "Upgrade (0.6.4 → 0.6.5)"
    assert_includes File.read(skill), "Upgrade (0.6.5 → 0.6.6)"
    assert_includes File.read(skill), "Upgrade (0.6.6 → 0.7.0)"
    assert_includes File.read(skill), "Upgrade (0.7.0 → 0.7.1)"
    assert_includes File.read(skill), "Upgrade (0.7.1 → 0.7.2)"
    assert_includes File.read(skill), "Upgrade (0.7.2 → 0.7.3)"
    assert_includes File.read(skill), "Upgrade (0.7.3 → 0.7.7)"
    assert_includes File.read(skill), "Upgrade (0.7.7 → 0.7.8)"
    assert_includes File.read(skill), "Upgrade (0.8.1 → 0.9.0)"
    assert_includes File.read(skill), "Upgrade (0.7.8 → 0.8.0)"
    assert_includes File.read(skill), "v0.12.2"
    assert_includes File.read(skill), "mt-3 mb-3"
    assert_includes File.read(skill), "mt-3 mb-6"
    assert_includes File.read(skill), "link: false"
    signup_notice_source = File.read(File.join(engine_root, signup_notice))
    assert_includes signup_notice_source, "recording_studio_terms_continue_notice"
    assert_includes signup_notice_source, "pending_published_list"
    refute_includes signup_notice_source, "recording_studio_terms_agree("
    engine = File.read(File.join(engine_root, "lib/recording_studio_terms_and_conditions/engine.rb"))
    refute_includes engine, "prepend_view_path"
    refute_includes engine, "SignupAcceptance"
    refute_includes engine, "SignupRegistration"
    refute_includes engine, "signup_notice_partials"
    registration = File.read(File.join(engine_root, "lib/recording_studio_terms_and_conditions/signup_registration.rb"))
    refute_includes registration, "RecordingStudioUser"
    refute_includes registration, "signup_notice_partials"
    refute_includes registration, "after_registration"
    assert_includes registration, '"source" => "signup"'
    assert_includes registration, "NotLive"
    users_initializer = File.read(
      File.join(engine_root, "test/dummy/config/initializers/recording_studio_user.rb")
    )
    host_initializer = File.read(
      File.join(
        engine_root,
        "lib/generators/recording_studio_terms_and_conditions/install/templates/" \
        "recording_studio_terms_and_conditions_initializer.rb"
      )
    )
    notice = 'config.signup_notice_partials << "recording_studio_terms_and_conditions/signup_notice"'
    hook = "config.after_registration(RecordingStudioTermsAndConditions::SignupRegistration)"
    assert_includes users_initializer, notice
    assert_includes users_initializer, hook
    refute_includes host_initializer, "RecordingStudioUser"
    assert_includes host_initializer, "config.gate_exempt_controllers"
    assert_includes host_initializer, "config.actor_name_search"
    dummy_terms = File.read(
      File.join(engine_root, "test/dummy/config/initializers/recording_studio_terms_and_conditions.rb")
    )
    assert_includes dummy_terms, "config.gate_exempt_controllers"
    assert_includes dummy_terms, "config.actor_name_search"
    assert_includes dummy_terms, "recording_studio_user/auth"
    assert_includes File.read(skill), '{ "source" => "continue_notice" }'
    assert_includes File.read(skill), "root_for_signup"
  end

  def test_zero_four_upgrade_docs_match_shipped_behavior
    changelog = File.read(File.expand_path("../CHANGELOG.md", __dir__))
    notes = File.read(File.expand_path("../MIGRATION_NOTES.md", __dir__))
    readme = File.read(File.expand_path("../README.md", __dir__))

    assert_includes changelog, "## [0.36.0]"
    assert_includes changelog, "Upgrade notes (0.35.0 → 0.36.0)"
    assert_includes changelog, "noindex,nofollow"
    assert_includes changelog, "first_published_at"
    assert_includes changelog, "compare/v0.36.0...HEAD"
    assert_includes changelog, "compare/v0.35.0...v0.36.0"
    assert_includes changelog, "## [0.35.0]"
    assert_includes changelog, "Upgrade notes (0.34.0 → 0.35.0)"
    assert_includes changelog, "audience: :user"
    assert_includes changelog, "compare/v0.34.0...v0.35.0"
    assert_includes changelog, "## [0.34.0]"
    assert_includes changelog, "Upgrade notes (0.33.0 → 0.34.0)"
    assert_includes changelog, "terms_reacceptance"
    assert_includes changelog, "compare/v0.33.0...v0.34.0"
    assert_includes changelog, "## [0.33.0]"
    assert_includes changelog, "Upgrade notes (0.32.0 → 0.33.0)"
    assert_includes changelog, "compare/v0.32.0...v0.33.0"
    assert_includes changelog, "## [0.32.0]"
    assert_includes changelog, "Upgrade notes (0.31.0 → 0.32.0)"
    assert_includes changelog, "compare/v0.31.0...v0.32.0"
    assert_includes changelog, "## [0.31.0]"
    assert_includes changelog, "Upgrade notes (0.30.0 → 0.31.0)"
    assert_includes changelog, "compare/v0.30.0...v0.31.0"
    assert_includes changelog, "## [0.30.0]"
    assert_includes changelog, "Upgrade notes (0.29.0 → 0.30.0)"
    assert_includes changelog, "compare/v0.29.0...v0.30.0"
    assert_includes changelog, "Agree and continue"
    assert_includes changelog, "## [0.29.0]"
    assert_includes changelog, "Upgrade notes (0.28.3 → 0.29.0)"
    assert_includes changelog, "compare/v0.28.3...v0.29.0"
    assert_includes changelog, "register_page_nav"
    assert_includes changelog, "## [0.28.3]"
    assert_includes changelog, "Upgrade notes (0.28.2 → 0.28.3)"
    assert_includes changelog, "compare/v0.28.2...v0.28.3"
    assert_includes changelog, "access_avatars false"
    assert_includes changelog, "## [0.28.2]"
    assert_includes changelog, "Upgrade notes (0.28.1 → 0.28.2)"
    assert_includes changelog, "compare/v0.28.1...v0.28.2"
    assert_includes changelog, "kinds.terms"
    assert_includes changelog, "## [0.28.1]"
    assert_includes changelog, "Upgrade notes (0.28.0 → 0.28.1)"
    assert_includes changelog, "compare/v0.28.0...v0.28.1"
    assert_includes changelog, "## [0.28.0]"
    assert_includes changelog, "Upgrade notes (0.27.0 → 0.28.0)"
    assert_includes changelog, "compare/v0.27.0...v0.28.0"
    assert_includes changelog, "## [0.27.0]"
    assert_includes changelog, "Upgrade notes (0.26.2 → 0.27.0)"
    assert_includes changelog, "compare/v0.26.2...v0.27.0"
    assert_includes changelog, "## [0.26.2]"
    assert_includes changelog, "Upgrade notes (0.26.1 → 0.26.2)"
    assert_includes changelog, "compare/v0.26.1...v0.26.2"
    assert_includes changelog, "## [0.26.1]"
    assert_includes changelog, "Upgrade notes (0.26.0 → 0.26.1)"
    assert_includes changelog, "compare/v0.26.0...v0.26.1"
    assert_includes changelog, "## [0.26.0]"
    assert_includes changelog, "Upgrade notes (0.25.1 → 0.26.0)"
    assert_includes changelog, "compare/v0.25.1...v0.26.0"
    assert_includes changelog, "## [0.25.1]"
    assert_includes changelog, "Upgrade notes (0.25.0 → 0.25.1)"
    assert_includes changelog, "compare/v0.25.0...v0.25.1"
    assert_includes changelog, "## [0.25.0]"
    assert_includes changelog, "Upgrade notes (0.24.0 → 0.25.0)"
    assert_includes changelog, "compare/v0.24.0...v0.25.0"
    assert_includes changelog, "## [0.24.0]"
    assert_includes changelog, "Upgrade notes (0.23.0 → 0.24.0)"
    assert_includes changelog, "compare/v0.23.0...v0.24.0"
    assert_includes changelog, "## [0.23.0]"
    assert_includes changelog, "Upgrade notes (0.22.0 → 0.23.0)"
    assert_includes changelog, "compare/v0.22.0...v0.23.0"
    assert_includes changelog, "## [0.22.0]"
    assert_includes changelog, "Upgrade notes (0.21.0 → 0.22.0)"
    assert_includes changelog, "compare/v0.21.0...v0.22.0"
    assert_includes changelog, "< 2.0"
    assert_includes changelog, "Moveable moves from `< 6.0` to `< 7.0`"
    assert_includes changelog, "## [0.21.0]"
    assert_includes changelog, "Upgrade notes (0.20.0 → 0.21.0)"
    assert_includes changelog, "compare/v0.20.0...v0.21.0"
    assert_includes changelog, "## [0.20.0]"
    assert_includes changelog, "Upgrade notes (0.19.1 → 0.20.0)"
    assert_includes changelog, "## [0.19.1]"
    assert_includes changelog, "Upgrade notes (0.19.0 → 0.19.1)"
    assert_includes changelog, "compare/v0.19.1...v0.20.0"
    assert_includes changelog, "## [0.19.0]"
    assert_includes changelog, "Upgrade notes (0.18.0 → 0.19.0)"
    assert_includes changelog, "compare/v0.19.0...v0.19.1"
    assert_includes changelog, "## [0.18.0]"
    assert_includes changelog, "Upgrade notes (0.17.0 → 0.18.0)"
    assert_includes changelog, "compare/v0.18.0...v0.19.0"
    assert_includes notes, "Upgrade from 0.35.0 to 0.36.0"
    assert_includes notes, "Upgrade from 0.34.0 to 0.35.0"
    assert_includes notes, "Upgrade from 0.33.0 to 0.34.0"
    assert_includes notes, "Upgrade from 0.32.0 to 0.33.0"
    assert_includes notes, "Upgrade from 0.31.0 to 0.32.0"
    assert_includes notes, "Upgrade from 0.30.0 to 0.31.0"
    assert_includes notes, "Upgrade from 0.29.0 to 0.30.0"
    assert_includes notes, "Upgrade from 0.28.3 to 0.29.0"
    assert_includes notes, "page_nav_button_group"
    assert_includes notes, "Upgrade from 0.28.2 to 0.28.3"
    assert_includes notes, "access_avatars false"
    assert_includes notes, "Upgrade from 0.28.1 to 0.28.2"
    assert_includes notes, "kinds.privacy"
    assert_includes notes, "Upgrade from 0.28.0 to 0.28.1"
    assert_includes notes, "Upgrade from 0.27.0 to 0.28.0"
    assert_includes notes, "Upgrade from 0.26.2 to 0.27.0"
    assert_includes notes, "Upgrade from 0.26.1 to 0.26.2"
    assert_includes notes, "Upgrade from 0.26.0 to 0.26.1"
    assert_includes notes, "Upgrade from 0.25.1 to 0.26.0"
    assert_includes notes, "Upgrade from 0.25.0 to 0.25.1"
    assert_includes notes, "Upgrade from 0.24.0 to 0.25.0"
    assert_includes notes, "McpCopy.tool_names(api: :operations)"
    assert_includes notes, "Upgrade from 0.23.0 to 0.24.0"
    assert_includes notes, "users_after_auth_path"
    assert_includes readme, "Upgrading from 0.35.0"
    assert_includes readme, "Upgrading from 0.34.0"
    assert_includes readme, "Upgrading from 0.33.0"
    assert_includes readme, "Upgrading from 0.32.0"
    assert_includes readme, "Upgrading from 0.31.0"
    assert_includes readme, "Upgrading from 0.30.0"
    assert_includes readme, "Upgrading from 0.29.0"
    assert_includes readme, "Upgrading from 0.28.3"
    assert_includes readme, "register_page_nav"
    assert_includes readme, "Upgrading from 0.28.2"
    assert_includes readme, "Upgrading from 0.28.1"
    assert_includes readme, "kinds.terms"
    assert_includes readme, "Upgrading from 0.28.0"
    assert_includes readme, "Upgrading from 0.27.0"
    assert_includes readme, "Upgrading from 0.26.2"
    assert_includes readme, "Upgrading from 0.26.1"
    assert_includes readme, "Upgrading from 0.26.0"
    assert_includes readme, "Upgrading from 0.25.1"
    assert_includes readme, "Upgrading from 0.25.0"
    assert_includes readme, "Upgrading from 0.24.0"
    assert_includes readme, "Upgrading from 0.23.0"
    assert_includes notes, "Upgrade from 0.22.0 to 0.23.0"
    assert_includes notes, "signup_notice_partials"
    assert_includes readme, "Upgrading from 0.22.0"
    assert_includes notes, "Upgrade from 0.21.0 to 0.22.0"
    assert_includes notes, "Moveable is capped at `< 7.0`"
    assert_includes readme, "Upgrading from 0.21.0"
    assert_includes notes, "Upgrade from 0.20.0 to 0.21.0"
    assert_includes notes, "Upgrade from 0.19.1 to 0.20.0"
    assert_includes notes, "create_root_recording!"
    assert_includes readme, "Upgrading from 0.20.0"
    assert_includes readme, "Upgrading from 0.19.1"
    assert_includes notes, "Upgrade from 0.18.0 to 0.19.0"
    assert_includes readme, "Upgrading from 0.18.0"
    assert_includes changelog, "## [0.17.0]"
    assert_includes changelog, "Upgrade notes (0.16.0 → 0.17.0)"
    assert_includes changelog, "compare/v0.17.0...v0.18.0"
    assert_includes changelog, "## [0.16.0]"
    assert_includes changelog, "Upgrade notes (0.15.0 → 0.16.0)"
    assert_includes changelog, "compare/v0.16.0...v0.17.0"
    assert_includes changelog, "[0.16.0]:"
    assert_includes changelog, "## [0.15.0]"
    assert_includes changelog, "Upgrade notes (0.14.2 → 0.15.0)"
    assert_includes changelog, "[0.15.0]:"
    assert_includes changelog, "## [0.14.2]"
    assert_includes changelog, "Upgrade notes (0.14.1 → 0.14.2)"
    assert_includes changelog, "[0.14.2]:"
    assert_includes changelog, "## [0.14.0]"
    assert_includes changelog, "## [0.11.0]"
    assert_includes changelog, "Upgrade notes (0.10.1 → 0.11.0)"
    assert_includes changelog, "## [0.10.0]"
    assert_includes changelog, "## [0.9.0]"
    assert_includes changelog, "## [0.8.1]"
    assert_includes changelog, "## [0.8.0]"
    assert_includes changelog, "## [0.7.8]"
    assert_includes changelog, "## [0.7.7]"
    assert_includes changelog, "## [0.7.3]"
    assert_includes changelog, "## [0.7.2]"
    assert_includes changelog, "## [0.7.1]"
    assert_includes changelog, "v0.12.2"
    assert_includes changelog, "## [0.7.0]"
    assert_includes changelog, "mt-3 mb-3"
    assert_includes changelog, "mt-3 mb-6"
    assert_includes changelog, "## [0.6.6]"
    assert_includes changelog, "## [0.6.5]"
    assert_includes changelog, "## [0.6.4]"
    assert_includes changelog, "## [0.6.3]"
    assert_includes changelog, "## [0.6.2]"
    assert_includes changelog, "## [0.6.1]"
    assert_includes changelog, "## [0.6.0]"
    assert_includes changelog, "Upgrade notes (0.9.0 → 0.10.0)"
    assert_includes changelog, "Upgrade notes (0.8.1 → 0.9.0)"
    assert_includes changelog, "Upgrade notes (0.8.0 → 0.8.1)"
    assert_includes changelog, "Upgrade notes (0.7.8 → 0.8.0)"
    assert_includes changelog, "Upgrade notes (0.7.7 → 0.7.8)"
    assert_includes changelog, "Upgrade notes (0.7.3 → 0.7.7)"
    assert_includes changelog, "Upgrade notes (0.7.2 → 0.7.3)"
    assert_includes changelog, "Upgrade notes (0.7.1 → 0.7.2)"
    assert_includes changelog, "Upgrade notes (0.7.0 → 0.7.1)"
    assert_includes changelog, "Upgrade notes (0.6.6 → 0.7.0)"
    assert_includes changelog, "Upgrade notes (0.6.5 → 0.6.6)"
    assert_includes changelog, "Upgrade notes (0.6.4 → 0.6.5)"
    assert_includes changelog, "Upgrade notes (0.6.3 → 0.6.4)"
    assert_includes changelog, "Upgrade notes (0.6.2 → 0.6.3)"
    assert_includes changelog, "Upgrade notes (0.6.1 → 0.6.2)"
    assert_includes changelog, "Upgrade notes (0.6.0 → 0.6.1)"
    assert_includes changelog, "root_for_signup"
    assert_includes changelog, '"source" => "continue_notice"'
    assert_includes changelog, "## [0.5.0]"
    assert_includes changelog, "## [0.4.1]"
    assert_includes changelog, "Upgrade notes (0.5.0 → 0.6.0)"
    assert_includes changelog, "config.app_name"
    assert_includes changelog, "recording_studio_terms_continue_notice"
    assert_includes changelog, "continue_notice"
    assert_includes notes, "skip_page_nav"
    assert_includes readme, "recording_studio_terms_continue_notice"
    assert_includes changelog, "Upgrade notes (0.4.x → 0.5.0)"
    assert_includes changelog, "QuickActions"
    assert_includes changelog, "v0.3.1"
    assert_includes changelog, "forks a new draft"
    assert_includes changelog, "Upgrade notes (0.4.0 → 0.4.1)"
    assert_includes changelog, "+ Access"
    assert_includes notes, "Upgrade from 0.10.1 to 0.11.0"
    assert_includes notes, "Upgrade from 0.9.0 to 0.10.0"
    assert_includes notes, "Upgrade from 0.8.1 to 0.9.0"
    assert_includes notes, "Upgrade from 0.7.8 to 0.8.0"
    assert_includes notes, "Upgrade from 0.7.7 to 0.7.8"
    assert_includes notes, "Upgrade from 0.7.3 to 0.7.7"
    assert_includes notes, "Upgrade from 0.7.2 to 0.7.3"
    assert_includes notes, "Upgrade from 0.7.1 to 0.7.2"
    assert_includes notes, "v0.12.2"
    assert_includes notes, "Upgrade from 0.7.0 to 0.7.1"
    assert_includes notes, "mt-3 mb-3"
    assert_includes notes, "mt-3 mb-6"
    assert_includes notes, "Upgrade from 0.6.6 to 0.7.0"
    assert_includes notes, "Upgrade from 0.6.5 to 0.6.6"
    assert_includes notes, "Upgrade from 0.6.4 to 0.6.5"
    assert_includes notes, "Upgrade from 0.6.3 to 0.6.4"
    assert_includes notes, "Upgrade from 0.6.2 to 0.6.3"
    assert_includes notes, "Upgrade from 0.6.1 to 0.6.2"
    assert_includes notes, "Upgrade from 0.6.0 to 0.6.1"
    assert_includes notes, "Upgrade from 0.5.0 to 0.6.0"
    assert_includes readme, "Upgrading from 0.7.8"
    assert_includes readme, "Upgrading from 0.7.7"
    assert_includes readme, "Upgrading from 0.7.3"
    assert_includes readme, "Upgrading from 0.7.2"
    assert_includes readme, "Upgrading from 0.7.1"
    assert_includes readme, "v0.12.2"
    assert_includes readme, "Upgrading from 0.7.0"
    assert_includes readme, "mt-3 mb-3"
    assert_includes readme, "mt-3 mb-6"
    assert_includes readme, "Upgrading from 0.6.6"
    assert_includes readme, "Upgrading from 0.6.5"
    assert_includes readme, "Upgrading from 0.6.4"
    assert_includes readme, "Upgrading from 0.6.3"
    assert_includes readme, "Upgrading from 0.6.2"
    assert_includes readme, "Upgrading from 0.6.1"
    assert_includes readme, "Upgrading from 0.6.0"
    assert_includes notes, "Upgrade from 0.4.x to 0.5.0"
    assert_includes notes, "Upgrade from 0.4.0 to 0.4.1"
    assert_includes readme, "Upgrading from 0.5.0"
    assert_includes readme, "Upgrading from 0.4.x"
    assert_includes readme, "Upgrading from 0.4.0"
    assert_includes changelog, "body_digest"
    assert_includes changelog, "NotLive"
    assert_includes changelog, "required_categories"
    assert_includes changelog, "api_key"
    assert_includes notes, "Upgrade from 0.3.x to 0.4.0"
    assert_includes notes, "change_note"
    assert_includes notes, "pending_published_list"
    assert_includes readme, "Upgrading from 0.3.x"
    refute_includes changelog, "enable_feature_x = true"
  end

  def test_engine_does_not_ship_a_home_view
    view_path = File.expand_path("../app/views/recording_studio_terms_and_conditions/home/index.html.erb", __dir__)

    refute File.exist?(view_path)
  end

  private

  def engine_path(relative)
    File.expand_path(File.join("..", relative), __dir__)
  end

  def engine_source(relative)
    File.read(engine_path(relative))
  end
end
