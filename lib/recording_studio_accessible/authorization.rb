# frozen_string_literal: true

module RecordingStudioAccessible
  module Authorization
    MISSING_ROOT_IDS = "authorization service does not implement authorized_root_recording_ids; " \
                       "refusing to return a root set"
    MISSING_RECORDING_IDS = "authorization service does not implement authorized_recording_ids; " \
                            "refusing to return a recording set"
    MISSING_RECORDINGS = "authorization service does not implement authorized_recordings; " \
                         "refusing to return a recording relation"

    class << self
      def role_for(actor:, recording:)
        authorization_service.role_for(actor: actor, recording: recording)
      end

      def roles_for(actor:, recordings:)
        RecordingStudioAccessible::BatchRoles.call(actor: actor, recordings: recordings)
      end

      def allowed?(actor:, recording:, role:)
        authorization_service.allowed?(actor: actor, recording: recording, role: role)
      end
      alias authorized? allowed?

      def allowed_through?(actor:, through:, recording:, role:, controller: nil)
        authorization_service.allowed_through?(
          actor: actor,
          through: through,
          recording: recording,
          role: role,
          controller: controller
        )
      end
      alias authorized_through? allowed_through?

      def role_through(actor:, through:, recording:, controller: nil)
        authorization_service.role_through(
          actor: actor,
          through: through,
          recording: recording,
          controller: controller
        )
      end

      def root_recordings_for(actor:, minimum_role: nil)
        authorization_service.root_recordings_for(actor: actor, minimum_role: minimum_role)
      end

      def root_recording_ids_for(actor:, minimum_role: nil)
        authorization_service.root_recording_ids_for(actor: actor, minimum_role: minimum_role)
      end

      def authorized_root_recording_ids(actor:, role: :view)
        service = authorization_service
        unless service.respond_to?(:authorized_root_recording_ids)
          raise RecordingStudioAccessible::Error, MISSING_ROOT_IDS
        end

        service.authorized_root_recording_ids(actor: actor, role: role)
      end

      def authorized_root_recording_ids_supported?
        authorization_service.respond_to?(:authorized_root_recording_ids)
      end

      def authorized_recording_ids(actor:, root:, role: :view, recordable_type: nil)
        service = authorization_service
        unless service.respond_to?(:authorized_recording_ids)
          raise RecordingStudioAccessible::Error, MISSING_RECORDING_IDS
        end

        service.authorized_recording_ids(actor: actor, root: root, role: role, recordable_type: recordable_type)
      end

      def authorized_recording_ids_supported?
        authorization_service.respond_to?(:authorized_recording_ids)
      end

      def authorized_recordings(actor:, root:, scope: nil, role: :view, recordable_type: nil)
        service = authorization_service
        raise RecordingStudioAccessible::Error, MISSING_RECORDINGS unless service.respond_to?(:authorized_recordings)

        scope ||= RecordingStudio::Recording.all
        service.authorized_recordings(
          actor: actor, root: root, scope: scope, role: role, recordable_type: recordable_type
        )
      end

      def authorized_recordings_supported?
        authorization_service.respond_to?(:authorized_recordings)
      end

      def recordings_for(actor:, parent_recording:, minimum_role: nil, recordable_type: nil)
        authorization_service.recordings_for(
          actor: actor,
          parent_recording: parent_recording,
          minimum_role: minimum_role,
          recordable_type: recordable_type
        )
      end

      def recording_ids_for(actor:, parent_recording:, minimum_role: nil, recordable_type: nil)
        authorization_service.recording_ids_for(
          actor: actor,
          parent_recording: parent_recording,
          minimum_role: minimum_role,
          recordable_type: recordable_type
        )
      end

      def access_recordings_for(recording, actor_types: nil)
        authorization_service.access_recordings_for(recording, actor_types: actor_types)
      end

      def access_recordings_for_actor(recording:, actor:)
        authorization_service.access_recordings_for_actor(recording: recording, actor: actor)
      end

      def access_grants_for(actor:, role: nil) = authorization_service.access_grants_for(actor:, role:)

      private

      def authorization_service
        RecordingStudioAccessible::AuthorizationService
      end
    end
  end
end
