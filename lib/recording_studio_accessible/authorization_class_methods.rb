# frozen_string_literal: true

require "recording_studio_accessible/extracted/recording_studio/access_roles"
require_relative "authorization_class_methods/ranked_grant_sql"
require_relative "authorization_class_methods/child_list"
require_relative "authorization_class_methods/root_ids"
require_relative "authorized_recording_ids"
require_relative "authorization_class_methods/recording_ids"
require_relative "effective_root_ids"

module RecordingStudioAccessible
  module AuthorizationClassMethods
    include RankedGrantSql

    def role_for(actor:, recording:)
      return nil unless actor

      call(actor: actor, recording: recording).value
    end

    def allowed?(actor:, recording:, role:)
      return false unless actor && recording && valid_role?(role)
      return false if closed_custom_role?(recording, role)

      call(actor: actor, recording: recording, role: role).value
    end

    def allowed_through?(actor:, through:, recording:, role:, controller: nil)
      return false unless actor && through && recording && valid_role?(role)

      return false unless RecordingStudioAccessible.configuration.authorize_actor_through?(
        actor: actor,
        through: through,
        recording: recording,
        role: role,
        controller: controller
      )

      allowed?(actor: through, recording: recording, role: role)
    end

    def role_through(actor:, through:, recording:, controller: nil)
      return nil unless actor && through && recording

      return nil unless RecordingStudioAccessible.configuration.authorize_actor_through?(
        actor: actor,
        through: through,
        recording: recording,
        controller: controller
      )

      role_for(actor: through, recording: recording)
    end

    def root_recordings_for(actor:, minimum_role: nil)
      return [] unless actor

      root_recordings_relation_for(actor: actor, minimum_role: minimum_role).to_a
    end

    def root_recording_ids_for(actor:, minimum_role: nil)
      return [] unless actor

      root_recordings_relation_for(actor: actor, minimum_role: minimum_role).pluck(:id)
    end

    def access_recordings_for(recording, actor_types: nil)
      RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(recording, actor_types: actor_types)
    end

    def access_recordings_for_actor(recording:, actor:)
      RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor(recording: recording, actor: actor)
    end

    # Kept Access recordings for this actor on every root. `role` keeps
    # grants at that rank or higher. Unknown roles and a nil actor are none.
    def access_grants_for(actor:, role: nil)
      return RecordingStudio::Recording.none unless actor

      root_access_recordings_for(actor: actor, minimum_role: role)
    end

    private

    def root_recordings_relation_for(actor:, minimum_role:)
      root_access_recordings = root_access_recordings_for(actor: actor, minimum_role: minimum_role)
      return RecordingStudio::Recording.none unless root_access_recordings.exists?

      relation = RecordingStudio::Recording.unscoped
                                           .where(id: effective_root_recording_ids(root_access_recordings))
                                           .distinct
      exclude_shared_roots(relation)
    end

    def effective_root_recording_ids(root_access_recordings)
      return root_access_recordings.select(:root_recording_id) unless DependentAccess.column_available?

      EffectiveRootIds.relation_for(root_access_recordings)
    end

    def exclude_shared_roots(relation)
      return relation unless defined?(::RecordingStudio) && RecordingStudio.respond_to?(:shared_root_types)

      shared_root_types = RecordingStudio.shared_root_types
      return relation if shared_root_types.empty?

      relation.where.not(recordable_type: shared_root_types)
    end

    def root_access_recordings_for(actor:, minimum_role:)
      access_scope = access_scope_for(actor: actor, minimum_role: minimum_role)
      return RecordingStudio::Recording.none unless access_scope

      active_recordings_scope
        .where(recordable_type: "RecordingStudio::Access")
        .where.not(root_recording_id: nil)
        .where(recordable_id: access_scope.select(:id))
    end

    def access_scope_for(actor:, minimum_role:)
      scope = RecordingStudio::Access.where(
        actor_type: RecordingStudioAccessible::ActorType.for(actor),
        actor_id: actor.id
      )
      return scope if minimum_role.blank?

      return nil unless RecordingStudio::AccessRoles.value_for(minimum_role)
      return scope.where(ranked_on_parent_sql(minimum_role)) if RecordingStudioAccessible::RoleRegistry.custom?

      names = RecordingStudio::AccessRoles.names_at_or_above(minimum_role)
      return nil if names.empty?

      scope.where(role: names)
    end

    def active_recordings_scope
      RecordingStudio::Recording.unscoped.kept
    end

    def valid_role?(role)
      RecordingStudio::AccessRoles.value_for(role).present?
    end

    def closed_custom_role?(recording, role)
      RecordingStudioAccessible::RoleRegistry.custom_name?(role) &&
        !RecordingStudioAccessible::RoleRegistry.declares?(recording, role)
    end
  end
end
