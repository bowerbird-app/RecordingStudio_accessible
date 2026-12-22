# frozen_string_literal: true

RecordingStudioAccessible.configure do |config|
  config.access_actor_types = [ "User", "Workspace" ]

  config.admin_root_resolver = lambda do
    staff = StaffRoot.find_by(name: "Staff")
    next unless staff

    RecordingStudio.root_recording_for(staff)
  end

  # Required. The demo grants among its own users. Hosts should scope this
  # to the people the current actor may grant.
  config.access_management_actor_scope = lambda do |_controller|
    User.order(:email)
  end

  config.authorize_actor_through = lambda do |actor:, through:, **|
    case through
    when Workspace
      workspace_root = RecordingStudio.create_root_recording!(
        through,
        actor: actor,
        impersonator: nil,
        metadata: {}
      )

      RecordingStudioAccessible.authorized?(
        actor: actor,
        recording: workspace_root,
        role: :view
      )
    else
      actor == through
    end
  end

  config.avatar_resolver = lambda do |access_holder|
    case access_holder
    when User
      email = access_holder.email.to_s.strip
      next if email.blank?

      {
        name: email.split("@").first.tr("._-", " ").squish.titleize,
        alt: email,
        href: "/users/#{access_holder.id}"
      }
    when Workspace
      name = access_holder.name.to_s.strip
      next if name.blank?

      { name: name, alt: name }
    end
  end

  config.access_invitation_sign_in_url_resolver = lambda do |controller:, token:, **|
    controller.main_app.new_invitation_signup_path(token)
  end

  # Titles and links for Shared with me. Nil, or a blank title or url, hides the row.
  config.shared_item_resolver = lambda do |recording|
    recordable = recording&.recordable
    helpers = Rails.application.routes.url_helpers
    case recordable
    when Folder
      { title: recordable.name, url: helpers.workspace_path(recordable.workspace) }
    when Page
      workspace = recordable.folder&.workspace
      next unless workspace

      { title: recordable.title, url: helpers.workspace_path(workspace) }
    when MessageGroup
      { title: recordable.name, url: helpers.message_groups_path }
    end
  end

  config.access_management_copy = lambda do |recording:, **|
    recordable = recording&.recordable
    next unless recordable.is_a?(Workspace) && recordable.name == "Teams"

    { scope: "featured_in.teams" }
  end

  if ENV["RECORDING_STUDIO_ACCESSIBLE_GRANT_REFUSED_DEMO"] == "1"
    config.before_access_grant = lambda do |context|
      next if context.previous_role.present?

      raise RecordingStudioAccessible::GrantRefused.new(
        "You've filled every seat. Free one up, or pick a larger plan.",
        redirect_to: "/plans"
      )
    end
  end
end

Rails.application.config.to_prepare do
  RecordingStudioAccessible.configuration.register_access_request_gate(:read, AccessRequestReasonGate)
  RecordingStudioAccessible.configuration.register_access_request_gate(:default, AccessRequestReasonGate)

  if defined?(RecordingStudioApi::ApiClient)
    types = Array(RecordingStudioAccessible.configuration.access_actor_types)
    unless types.include?("RecordingStudioApi::ApiClient")
      RecordingStudioAccessible.configuration.access_actor_types = types + [ "RecordingStudioApi::ApiClient" ]
    end
  end
end

# -- Demo: action authorization registry -----------------------------------
# Two example actions registered to demo the ActionRegistry:
# - :manage_workspace — allowed for the current demo admin
# - :export_data — intentionally denied for the current demo admin so the UI
#   shows one approved action and one denied action
RecordingStudioAccessible.register_action(
  :manage_workspace,
  label: "Manage workspace",
  description: "Edit workspace name, delete the workspace, or manage billing.",
  source: "recording_studio_accessible_demo",
  recording_required: true
)

RecordingStudioAccessible.register_action(
  :export_data,
  label: "Export data",
  description: "Export all workspace data as a ZIP archive.",
  source: "recording_studio_accessible_demo",
  recording_required: true
)

# Reusable check used by both action policies.
RecordingStudioAccessible.define_check(:workspace_admin) do |actor:, **|
  workspace = Workspace.order(:name).first
  next false unless workspace
  next false unless actor.present?

  root = RecordingStudio.create_root_recording!(
    workspace,
    actor: actor,
    impersonator: nil,
    metadata: {}
  )
  next false unless root

  RecordingStudioAccessible.authorized?(actor: actor, recording: root, role: :admin)
end

RecordingStudioAccessible.define_check(:demo_exporter) do |actor:, **|
  actor&.email.to_s.strip.casecmp?("exporter@admin.com")
end

RecordingStudioAccessible.define_action(:manage_workspace) do |actor:, **|
  RecordingStudioAccessible.check(:workspace_admin, actor: actor)
end

RecordingStudioAccessible.define_action(:export_data) do |actor:, recording:, **|
  recording.present? && RecordingStudioAccessible.check(:demo_exporter, actor: actor)
end
