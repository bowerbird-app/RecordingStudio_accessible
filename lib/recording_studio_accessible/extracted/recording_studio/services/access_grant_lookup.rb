# frozen_string_literal: true

module RecordingStudio
  module Services
    class AccessGrantLookup
      def initialize(actor:, recordings:, access_recordings: nil)
        @actor = actor
        @recordings = Array(recordings).compact
        @access_recordings = access_recordings
      end

      def role_for(recording)
        RecordingStudio::AccessRoles.strongest(roles_for(recording))
      end

      def roles_for(recording)
        Array(roles_by_parent_id[recording&.id])
      end

      private

      attr_reader :actor, :recordings, :access_recordings

      def roles_by_parent_id
        @roles_by_parent_id ||= load_roles_by_parent_id
      end

      def load_roles_by_parent_id
        return {} unless actor && (recordings.any? || access_recordings)

        rows = grant_rows.to_a
        managers = preload_manager_recordings(rows)
        rows.each_with_object({}) do |access_recording, roles|
          store_role(roles, access_recording, managers)
        end
      end

      def grant_rows
        return access_recordings unless access_recordings.nil?

        RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(
          recordings: recordings,
          actor: actor
        )
      end

      def store_role(roles, access_recording, manager_recordings)
        role = access_recording.recordable&.role.to_s.strip
        return if role.empty?
        return unless effective_grant?(access_recording, manager_recordings)

        parent_id = access_recording.parent_recording_id
        bucket = (roles[parent_id] ||= [])
        bucket << role unless bucket.include?(role)
      end

      def effective_grant?(access_recording, manager_recordings)
        RecordingStudioAccessible::DependentAccess.effective?(
          access_recording,
          manager_recordings: manager_recordings
        )
      end

      # One query per dependency hop. A manager row the query does not return
      # stays out of the hash, and effective? denies that grant.
      def preload_manager_recordings(rows)
        loaded = {}
        pending = manager_ids_for(rows)
        seen = {}
        while (pending = pending.reject { |id| seen[id] }).any?
          pending.each { |id| seen[id] = true }
          batch = manager_batch(pending)
          batch.each { |recording| remember_manager(loaded, recording) }
          pending = manager_ids_for(batch)
        end
        loaded
      end

      def remember_manager(loaded, recording)
        return if recording.id.blank?

        loaded[recording.id.to_s] = recording
      end

      def manager_ids_for(rows)
        Array(rows).filter_map { |row| depends_on_id(row)&.to_s }.uniq
      end

      def depends_on_id(recording)
        access = recording.respond_to?(:recordable) ? recording.recordable : nil
        return unless access.respond_to?(:depends_on_recording_id)

        access.depends_on_recording_id.presence
      end

      def manager_batch(ids)
        return [] unless defined?(::RecordingStudio::Recording)
        return [] unless RecordingStudio::Recording.respond_to?(:unscoped)

        RecordingStudio::Recording.unscoped.where(id: ids).includes(:recordable, :parent_recording).to_a
      rescue StandardError
        []
      end
    end
  end
end
