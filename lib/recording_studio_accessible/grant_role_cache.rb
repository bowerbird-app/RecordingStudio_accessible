# frozen_string_literal: true

module RecordingStudioAccessible
  class GrantRoleCache
    BUCKET = :recording_studio_accessible_resolved_grants

    Snapshot = Struct.new(:role, :nodes, keyword_init: true) do
      def meets?(recording, minimum_role)
        return false unless recording
        return false if closed_custom_role?(recording, minimum_role)

        nodes.any? do |node, roles|
          roles.any? { |role| RoleRegistry.meets?(node, role, minimum_role) }
        end
      end

      private

      def closed_custom_role?(recording, role)
        RoleRegistry.custom_name?(role) && !RoleRegistry.declares?(recording, role)
      end
    end

    class << self
      def fetch(actor:, recording:)
        entries = request_entries
        key = key_for(actor, recording)
        return yield if entries.nil? || key.nil?

        entries[key] ||= yield
      end

      def write(actor:, recording:, snapshot:)
        entries = request_entries
        key = key_for(actor, recording)
        return if entries.nil? || key.nil? || snapshot.nil?

        entries[key] = snapshot
      end

      def snapshot_from(resolver)
        role, nodes = resolver.resolved_grant
        Snapshot.new(role: role&.to_sym, nodes: nodes)
      end

      private

      def request_entries
        cache = query_cache
        return unless cache

        cache.compute_if_absent(BUCKET) { {} }
      end

      def query_cache
        return unless defined?(ActiveRecord::Base)

        cache = ActiveRecord::Base.connection_pool.query_cache
        return unless cache.respond_to?(:compute_if_absent) && cache.enabled?

        cache
      rescue StandardError
        nil
      end

      def key_for(actor, recording)
        actor_id = id_for(actor)
        recording_id = id_for(recording)
        return if actor_id.nil? || recording_id.nil?

        [
          ActorType.for(actor),
          actor_id,
          recording_id,
          foreign_id(recording, :parent_recording_id),
          foreign_id(recording, :root_recording_id)
        ]
      end

      def id_for(record)
        return unless record.respond_to?(:id)

        record.id.presence&.to_s
      end

      def foreign_id(recording, name)
        return unless recording.respond_to?(name)

        recording.public_send(name).presence&.to_s
      end
    end
  end
end
