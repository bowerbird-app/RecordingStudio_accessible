# frozen_string_literal: true

require "recording_studio"
require "action_mailer"
require "recording_studio_accessible/version"
require "recording_studio_accessible/copy"
require "recording_studio_accessible/hooks"
require "recording_studio_accessible/errors"
require "recording_studio_accessible/grant_context"
require "recording_studio_accessible/before_access_grant"
require "recording_studio_accessible/compatibility"
RecordingStudioAccessible::Compatibility.register_access_capability!
RecordingStudioAccessible::Compatibility.register_action_audiences_capability!
require "recording_studio_accessible/shared_root_access"
require "recording_studio_accessible/access_creation_context"
require "recording_studio_accessible/access_creation_guard"
require "recording_studio_accessible/access_recording_creation_guard"
require "recording_studio_accessible/access_request_creation_context"
require "recording_studio_accessible/access_request_creation_guard"
require "recording_studio_accessible/access_request_recording_creation_guard"
require "recording_studio_accessible/access_request_query"
require "recording_studio_accessible/administered_recordings"
require "recording_studio_accessible/access_request_index"
require "recording_studio_accessible/shared_with"
require "recording_studio_accessible/access_request_reviewers"
require "recording_studio_accessible/access_recording_dependent_lifecycle"
require "recording_studio_accessible/dependent_access"
require "recording_studio_accessible/access_management_policy"
require "recording_studio_accessible/action_registry"
require "recording_studio_accessible/audience_write_context"
require "recording_studio_accessible/audience_creation_guard"
require "recording_studio_accessible/audience_recording_creation_guard"
require "recording_studio_accessible/audience_registry"
require "recording_studio_accessible/action_audiences"
require "recording_studio_accessible/audience_query"
require "recording_studio_accessible/audience_resolver"
require "recording_studio_accessible/audience_authorization"
require "recording_studio_accessible/actor_type"
require "recording_studio_accessible/check_registry"
require "recording_studio_accessible/registry_class_methods"
require "recording_studio_accessible/navigation_url_safety"
require "recording_studio_accessible/role_set"
require "recording_studio_accessible/role_declaration"
require "recording_studio_accessible/roles"
require "recording_studio_accessible/roles_for"
require "recording_studio_accessible/role_ceiling"
require "recording_studio_accessible/batch_roles"
require "recording_studio_accessible/grant_role_cache"
require "recording_studio_accessible/authorization_class_methods"
require "recording_studio_accessible/root_ids_api"
require "recording_studio_accessible/recording_ids_api"
require "recording_studio_accessible/configuration"
require "recording_studio_accessible/admin_root"
require "recording_studio_accessible/authorization"
require "recording_studio_accessible/direct_access_query"
require "recording_studio_accessible/actors_with_access"
require "recording_studio_accessible/access_grant_list"
require "recording_studio_accessible/last_admin_guard"
require "recording_studio_accessible/services/base_service"
require "recording_studio_accessible/authorization_service"
require "recording_studio_accessible/services/access_record_lifecycle"
require "recording_studio_accessible/services/access_grant_writer"
require "recording_studio_accessible/services/access_grant_integrity"
require "recording_studio_accessible/services/self_delegated_grant"
require "recording_studio_accessible/services/grant_recording_access"
require "recording_studio_accessible/services/bootstrap_owner_access"
require "recording_studio_accessible/services/update_recording_access"
require "recording_studio_accessible/services/revoke_recording_access"
require "recording_studio_accessible/services/invite_known_actor"
require "recording_studio_accessible/services/invite_unclosed"
require "recording_studio_accessible/services/invite_access"
require "recording_studio_accessible/services/accept_access_invitation"
require "recording_studio_accessible/services/revoke_access_invitation"
require "recording_studio_accessible/services/deleted_access_events"
require "recording_studio_accessible/services/void_dependent_accesses"
require "recording_studio_accessible/services/set_audience"
require "recording_studio_accessible/services/set_audience_constraint"
require "recording_studio_accessible/access_request_roles"
require "recording_studio_accessible/access_request_transitions"
require "recording_studio_accessible/access_request_copy"
require "recording_studio_accessible/access_management_copy"
require "recording_studio_accessible/access_request_continuation"
require "recording_studio_accessible/access_request_gate"
require "recording_studio_accessible/access_request_gate_metadata"
require "recording_studio_accessible/services/request_access"
require "recording_studio_accessible/services/transition_access_request"
require "recording_studio_accessible/services/approve_access_request"
require "recording_studio_accessible/services/deny_access_request"
require_relative "../app/jobs/recording_studio_accessible/void_dependent_accesses_job"
require_relative "../app/helpers/recording_studio_accessible/copy_helper"
require_relative "../app/mailers/recording_studio_accessible/access_granted_mailer"
require_relative "../app/mailers/recording_studio_accessible/access_invitation_mailer"
require_relative "../app/mailers/recording_studio_accessible/access_request_submitted_mailer"
require "recording_studio_accessible/access_request_submitted_notifier"
require "recording_studio_accessible/access_request_api"
require_relative "../app/controllers/concerns/recording_studio_accessible/controller_auth"

require "recording_studio_accessible/access_writers"
require "recording_studio_accessible/engine"

module RecordingStudioAccessible
  extend RegistryClassMethods
  extend AccessRequestApi
  extend AccessWriters
  extend RootIdsApi
  extend RecordingIdsApi
  extend AdminRoot

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration) if block_given?
    end

    def role_for(actor:, recording:)
      Authorization.role_for(actor: actor, recording: recording)
    end

    # Actors who hold an effective role on the recording at or above
    # minimum_role. Each entry is an ActorAccess (actor, role). Role is the
    # strongest effective role, matching role_for. Invitations and audience
    # gates are not included.
    def actors_with_access(recording:, minimum_role: :view, actor_types: nil)
      ActorsWithAccess.new(recording, actor_types: actor_types).entries(minimum_role: minimum_role)
    end

    def authorized?(actor:, recording:, role:)
      Authorization.allowed?(actor: actor, recording: recording, role: role)
    end

    def authorized_for_any_role?(actor:, recording:, roles:)
      return false unless actor && recording

      RecordingStudio::Services::AccessResolver.new(actor: actor, recording: recording).any_role?(roles)
    end

    def authorized_for_role?(actor:, recording:, role:)
      authorized_for_any_role?(actor: actor, recording: recording, roles: [role])
    end

    def roles_for(...)
      RolesFor.call(...)
    end

    def role_valid_for?(recording, role)
      Roles.allowed?(recording, role)
    end

    def role_through(actor:, through:, recording:, controller: nil)
      Authorization.role_through(actor: actor, through: through, recording: recording, controller: controller)
    end

    def authorized_through?(actor:, through:, recording:, role:, controller: nil)
      Authorization.allowed_through?(
        actor: actor,
        through: through,
        recording: recording,
        role: role,
        controller: controller
      )
    end

    def grant_access(recording:, actor:, role:, manager_actor: nil, depends_on: nil, source: :grant)
      Services::GrantRecordingAccess.call(
        recording: recording,
        actor: actor,
        role: role,
        manager_actor: manager_actor,
        depends_on: depends_on,
        source: source
      )
    end

    def invite_access(recording:, email:, role:, manager_actor: nil, controller: nil)
      Services::InviteAccess.call(
        recording: recording,
        email: email,
        role: role,
        manager_actor: manager_actor,
        controller: controller
      )
    end

    def accept_access_invitation(invitation:, actor:, controller: nil)
      Services::AcceptAccessInvitation.call(invitation: invitation, actor: actor, controller: controller)
    end

    def revoke_access_invitation(invitation:, manager_actor:)
      Services::RevokeAccessInvitation.call(invitation: invitation, manager_actor: manager_actor)
    end

    # Grant the first :admin on an empty owned root, or on an empty
    # accessible child under a shared root.
    #
    # Use this when creating a new Workspace (`shared: false`) or a new
    # accessible child such as a Profile / MessageGroup under a shared
    # forest. Shared roots themselves are rejected. After a successful
    # bootstrap, use grant_access for further invites.
    def bootstrap_owner_access!(recording:, actor:)
      Services::BootstrapOwnerAccess.call(
        recording: recording,
        actor: actor
      )
    end

    def root_recordings_for(actor:, minimum_role: nil)
      Authorization.root_recordings_for(actor: actor, minimum_role: minimum_role)
    end

    def root_recording_ids_for(actor:, minimum_role: nil)
      Authorization.root_recording_ids_for(actor: actor, minimum_role: minimum_role)
    end

    def recordings_for(actor:, parent_recording:, minimum_role: nil, recordable_type: nil)
      Authorization.recordings_for(
        actor: actor,
        parent_recording: parent_recording,
        minimum_role: minimum_role,
        recordable_type: recordable_type
      )
    end

    def recording_ids_for(actor:, parent_recording:, minimum_role: nil, recordable_type: nil)
      Authorization.recording_ids_for(
        actor: actor,
        parent_recording: parent_recording,
        minimum_role: minimum_role,
        recordable_type: recordable_type
      )
    end

    def access_recordings_for(recording, actor_types: nil)
      Authorization.access_recordings_for(recording, actor_types: actor_types)
    end

    def access_recordings_for_actor(recording:, actor:)
      Authorization.access_recordings_for_actor(recording: recording, actor: actor)
    end

    def access_grants_for(actor:, role: nil) = Authorization.access_grants_for(actor:, role:)
  end

  module SharedWithApi
    def shared_with(actor:, cursor: nil) = SharedWith.page(actor:, cursor:)
  end
  extend SharedWithApi

  # Only an explicit true is eligible. A truthy non-true return is not.
  module AccessActorEligibility
    def access_actor_eligible?(actor)
      callable = configuration.access_actor_eligible
      return false unless callable.respond_to?(:call)

      callable.call(actor) == true
    rescue StandardError => e
      warn_access_actor_eligible(actor, e)
      false
    end

    private

    def warn_access_actor_eligible(actor, error)
      return unless defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger

      Rails.logger.warn(
        "[RecordingStudioAccessible] access_actor_eligible failed: #{error.class} (#{access_actor_log_label(actor)})"
      )
    rescue StandardError
      nil
    end

    def access_actor_log_label(actor)
      return "actor nil" if actor.nil?

      type = actor.class.name
      id = actor.id if actor.respond_to?(:id)
      id.nil? ? type.to_s : "#{type} id=#{id}"
    end
  end
  extend AccessActorEligibility
end
