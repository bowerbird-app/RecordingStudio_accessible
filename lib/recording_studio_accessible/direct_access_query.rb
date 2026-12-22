# frozen_string_literal: true

module RecordingStudioAccessible
  module DirectAccessQuery
    ACCESS_JOIN_SQL = <<~SQL.squish.freeze
      INNER JOIN recording_studio_accesses
        ON recording_studio_accesses.id = recording_studio_recordings.recordable_id
    SQL

    class << self
      def access_recordings_for(recording, actor_types: nil)
        recordings = active_recordings_scope
                     .where(parent_recording_id: recording.id)
                     .where(recordable_type: "RecordingStudio::Access")
        filter_by_actor_types(recordings, actor_types)
      end

      def access_recordings_for_actor(recording:, actor:)
        return RecordingStudio::Recording.none unless actor

        access_recordings_for(recording)
          .joins(ACCESS_JOIN_SQL)
          .where(recording_studio_accesses: actor_filter(actor))
          .order(created_at: :desc, id: :desc)
      end

      def access_recordings_for_actor_in(recordings:, actor:)
        return RecordingStudio::Recording.none unless actor

        parent_ids = parent_recording_ids(recordings)
        return RecordingStudio::Recording.none if parent_ids.is_a?(Array) && parent_ids.empty?

        active_recordings_scope
          .where(parent_recording_id: parent_ids, recordable_type: "RecordingStudio::Access")
          .joins(ACCESS_JOIN_SQL)
          .where(recording_studio_accesses: actor_filter(actor))
          .includes(:recordable)
          .order(created_at: :desc, id: :desc)
      end

      # Kept Access recordings whose parent is in the set. One query for the
      # whole set, plus a preload of the Access rows. Callers pass the same
      # recordings AccessPath uses for role_for.
      def access_recordings_for_parents(recordings, actor_types: nil)
        parent_ids = Array(recordings).filter_map { |recording| recording.respond_to?(:id) ? recording.id : nil }
        parent_ids.uniq!
        return RecordingStudio::Recording.none if parent_ids.empty?

        loaded = active_recordings_scope
                 .where(parent_recording_id: parent_ids, recordable_type: "RecordingStudio::Access")
                 .preload(:recordable)
        filter_by_actor_types(loaded, actor_types)
      end

      def access_recordings_depending_on(recording_id)
        return RecordingStudio::Recording.none if recording_id.blank?
        return RecordingStudio::Recording.none unless RecordingStudioAccessible::DependentAccess.column_available?

        active_recordings_scope
          .where(recordable_type: "RecordingStudio::Access")
          .joins(ACCESS_JOIN_SQL)
          .where(recording_studio_accesses: { depends_on_recording_id: recording_id })
      end

      private

      def active_recordings_scope
        RecordingStudio::Recording.unscoped.kept
      end

      # A relation stays a subquery so a large child set is not loaded first.
      # An array of recordings still becomes the parent ids, as before.
      def parent_recording_ids(recordings)
        return recordings.reselect(:id) if recordings.respond_to?(:reselect) && !recordings.is_a?(Array)

        Array(recordings).filter_map(&:id)
      end

      def actor_filter(actor)
        { actor_type: RecordingStudioAccessible::ActorType.for(actor), actor_id: actor.id }
      end

      def filter_by_actor_types(recordings, actor_types)
        types = RecordingStudioAccessible::ActorType.filter_names(actor_types)
        return recordings if types.nil?
        return RecordingStudio::Recording.none if types.empty?

        recordings.joins(ACCESS_JOIN_SQL).where(recording_studio_accesses: { actor_type: types })
      end
    end
  end
end
