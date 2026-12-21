# frozen_string_literal: true

return unless defined?(RecordingStudioApi)

RecordingStudio.enable_capability(:api_access_point, on: "Workspace")

RecordingStudioApi.configure do |config|
  config.documentation_enabled = true
  config.documentation_access = :public
  config.openapi_title = "Terms dummy API"
  config.rate_limit_oauth_enabled = false
  config.rate_limit_api_pre_auth_enabled = false
  config.rate_limit_api_enabled = false
  config.rate_limit_fail_closed = false
  config.api_management_authorization_required = false
  config.api_request_logging_enabled = false

  config.api :operations do |api|
    api.openapi_title = "Operations API"
    api.api_versions = %w[v1]
    api.default_access = :read_only
    api.api_management_authorization_required = false
    api.documentation_enabled = false
    api.api_request_logging_enabled = false
  end
end

RecordingStudioApi.register_default_resource_actions!(api: :operations)
RecordingStudioApi.register_default_capability_actions!(api: :operations)

RecordingStudioApi.register_recordable_type_api(
  "Workspace",
  operations: %i[index show],
  serializer: ->(workspace, **) { { name: workspace.name } },
  output_keys: %i[name],
  capability_actions: %i[
    terms_pending_published_list
    terms_current_published_for
    terms_accepted
  ],
  auto_capability_actions: false
)

RecordingStudioApi.register_recordable_type_api(
  "Workspace",
  api: :operations,
  operations: %i[index show],
  serializer: ->(workspace, **) { { name: workspace.name } },
  output_keys: %i[name],
  capability_actions: %i[terms_documents],
  auto_capability_actions: false
)

RecordingStudioApi.register_recordable_type_api(
  "AdminRoot",
  api: :operations,
  operations: %i[index show],
  serializer: ->(admin_root, **) { { name: admin_root.name } },
  output_keys: %i[name],
  capability_actions: %i[
    terms_documents
    terms_create
    terms_update
    terms_outline
    terms_section
    terms_clause
    terms_changes
    terms_preview
    terms_add_section
    terms_edit_section
    terms_move_section
    terms_remove_section
    terms_add_clause
    terms_edit_clause
    terms_move_clause
    terms_remove_clause
    terms_release
    terms_update_publishing
  ],
  auto_capability_actions: false
)

RecordingStudioApi.register_recordable_type_api(
  "RecordingStudioTermsAndConditions::Terms",
  api: :operations,
  operations: %i[show],
  serializer: ->(terms, **) { { title: terms.title, kind: terms.kind } },
  output_keys: %i[title kind],
  capability_actions: %i[
    terms_outline
    terms_section
    terms_clause
    terms_changes
    terms_preview
    terms_add_section
    terms_edit_section
    terms_move_section
    terms_remove_section
    terms_add_clause
    terms_edit_clause
    terms_move_clause
    terms_remove_clause
    terms_release
    terms_update_publishing
  ],
  auto_capability_actions: false
)
