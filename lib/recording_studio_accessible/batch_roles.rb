# frozen_string_literal: true

require "recording_studio_accessible/extracted/recording_studio/services/access_resolver"
require "recording_studio_accessible/extracted/recording_studio/services/batch_ancestor_records"

module RecordingStudioAccessible
  # Effective role for many recordings, matching role_for for each one.
  #
  # Saved recordings are read in chunks of CHUNK_SIZE. Each chunk shares one
  # ancestor query and one grant query. Dependent grants then use
  # AccessGrantLookup's manager preload. A seed whose walk hits a cycle or
  # the depth cap uses AccessPath for that recording only. AccessPath already
  # rescues TreeWalkError into the in-memory parent walk.
  #
  # before_service runs once per distinct recording before that shared read,
  # so a hook that changes grants is visible to the read. around_service and
  # after_service then run once per distinct recording with the role from the
  # read. The hook sees that role, not another copy's hook result. A raising
  # hook, or an around_service hook that does not return a Result, raises out
  # of this call the same way it raises out of role_for.
  #
  # Two objects with one id and different parent or root ids are nil. They
  # stay out of the read and out of the service hooks, so the last copy
  # cannot grant a role the other copy does not have.
  #
  # A raised error from the shared read denies every recording in the call
  # and is logged with the error class and the actor class and id. The log
  # does not include the error message. The call does not fall through to
  # role_for.
  class BatchRoles
    # One ancestor read and one grant read per chunk. A longer list uses
    # the next chunk. The role for each recording stays the same.
    CHUNK_SIZE = 100

    def self.call(actor:, recordings:)
      new(actor: actor, recordings: recordings).call
    end

    def initialize(actor:, recordings:)
      @actor = actor
      @recordings = recordings
    end

    def call
      list = Array(@recordings)
      return {} if list.empty?
      return denied(list) unless actor

      publish(list)
    end

    private

    attr_reader :actor

    def publish(list)
      ambiguous = AmbiguousRecordingIds.for(list)
      resolvable = list.reject { |recording| ambiguous.include?(recording) }
      run_befores(resolvable)
      resolved = read_roles(resolvable)
      return denied(list) unless resolved

      deliver(list, resolved, ambiguous)
    end

    def read_roles(list)
      return {} if list.empty?

      list.each_slice(CHUNK_SIZE).with_object({}) do |slice, roles|
        roles.merge!(roles_for_slice(slice))
      end
    rescue StandardError => e
      log_read_failure(e)
      nil
    end

    def run_befores(list)
      each_distinct(list) do |recording|
        AuthorizationService.send(:run_before_for_batch, actor: actor, recording: recording)
      end
    end

    def deliver(list, resolved, ambiguous)
      hooked = {}
      each_distinct(list) { |recording| hooked[recording] = hooked_role(recording, resolved, ambiguous) }
      hooked
    end

    def hooked_role(recording, resolved, ambiguous)
      return if ambiguous.include?(recording)

      AuthorizationService.send(
        :deliver_resolved_role,
        actor: actor,
        recording: recording,
        role: resolved[recording]
      )
    end

    def each_distinct(list)
      seen = {}
      list.each do |recording|
        next if seen[recording]

        seen[recording] = true
        yield recording
      end
    end

    def roles_for_slice(list)
      paths = BatchRolePaths.new(list).to_h
      lookup = grant_lookup(paths)
      list.to_h { |recording| [recording, role_on(recording, paths[recording], lookup)] }
    end

    def grant_lookup(paths)
      nodes = paths.each_value.flat_map { |path| Array(path) }.uniq
      RecordingStudio::Services::AccessGrantLookup.new(actor: actor, recordings: nodes)
    end

    def role_on(recording, path, lookup)
      return nil if path.nil?

      resolver = RecordingStudio::Services::AccessResolver.new(
        actor: actor,
        recording: recording,
        path: PreparedPath.new(path),
        lookup: lookup
      )
      snapshot = GrantRoleCache.snapshot_from(resolver)
      GrantRoleCache.write(actor: actor, recording: recording, snapshot: snapshot)
      snapshot.role
    end

    def denied(list)
      list.to_h { |recording| [recording, nil] }
    end

    def log_read_failure(error)
      return unless defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger

      Rails.logger.error("[RecordingStudioAccessible] roles_for failed: #{error.class} (#{actor_label})")
    rescue StandardError
      nil
    end

    def actor_label
      return "actor nil" if actor.nil?

      type = actor.class.name
      return type.to_s unless actor.respond_to?(:id) && actor.id.present?

      "#{type} id=#{actor.id}"
    end
  end

  # Same-id rows whose unsaved parent or root differs. Fail closed: nil,
  # rather than letting Active Record's id hash keep the last role.
  class AmbiguousRecordingIds
    def self.for(recordings)
      new(recordings)
    end

    def initialize(recordings)
      @ids = conflicting_ids(Array(recordings))
    end

    def include?(recording)
      id = placement_id(recording)
      !id.nil? && @ids.include?(id)
    end

    private

    def conflicting_ids(recordings)
      grouped(recordings).each_with_object({}) do |(id, rows), conflicts|
        conflicts[id] = true if conflict?(rows)
      end
    end

    def grouped(recordings)
      recordings.each_with_object({}) do |recording, groups|
        id = placement_id(recording)
        next if id.nil?

        (groups[id] ||= []) << recording
      end
    end

    def conflict?(rows)
      rows.size > 1 && !same_placement?(rows)
    end

    def same_placement?(rows)
      one_value?(rows) { |recording| foreign_id(recording, :parent_recording_id) } &&
        one_value?(rows) { |recording| foreign_id(recording, :root_recording_id) }
    end

    def one_value?(rows, &)
      rows.map(&).uniq.size == 1
    end

    def placement_id(recording)
      return unless recording.respond_to?(:id)

      recording.id.presence&.to_s
    end

    def foreign_id(recording, name)
      return unless recording.respond_to?(name)

      recording.public_send(name).presence&.to_s
    end
  end

  # One lookup path per recording. Identity keys so two unsaved rows stay apart.
  class BatchRolePaths
    def initialize(recordings)
      @recordings = recordings
    end

    def to_h
      built = {}.compare_by_identity
      pending = []
      walks = ancestor_walks
      each_recording { |recording| store_path(built, pending, recording, walks) }
      attach_roots(built, pending)
    end

    private

    def each_recording
      seen = {}.compare_by_identity
      @recordings.each do |recording|
        next if seen[recording]

        seen[recording] = true
        yield recording
      end
    end

    def store_path(built, pending, recording, walks)
      ancestors = sql_ancestors(recording, walks)
      if ancestors
        pending << [recording, ancestors]
      else
        built[recording] = single_lookup(recording)
      end
    end

    def sql_ancestors(recording, walks)
      return unless sql_walk?(recording)

      walk = walks[parent_id_of(recording)]
      return unless walk && !walk[:walk_error]

      walk[:recordings]
    end

    def attach_roots(built, pending)
      roots = load_roots(pending)
      pending.each do |recording, ancestors|
        built[recording] = lookup_nodes(recording, ancestors, roots)
      end
      built
    end

    def ancestor_walks
      parent_ids = @recordings.filter_map { |recording| parent_id_of(recording) if sql_walk?(recording) }
      parent_ids.uniq!
      return {} if parent_ids.empty?

      RecordingStudio::Services::BatchAncestorRecords.load(parent_ids)
    end

    def sql_walk?(recording)
      recording.respond_to?(:ancestors) && recording.respond_to?(:persisted?) && recording.persisted?
    end

    def single_lookup(recording)
      RecordingStudio::Services::AccessPath.new(recording: recording).build.lookup_recordings
    end

    def load_roots(pending)
      ids = pending.filter_map { |recording, ancestors| missing_root_id(recording, ancestors) }
      ids.uniq!
      return {} if ids.empty?

      RecordingStudio::Recording.where(id: ids).index_by { |recording| recording.id.to_s }
    end

    def missing_root_id(recording, ancestors)
      root_id = root_id_of(recording)
      return if root_id.blank?
      return if recording.id.to_s == root_id
      return if Array(ancestors).any? { |row| row.id.to_s == root_id }

      root_id
    end

    def lookup_nodes(recording, ancestors, roots_by_id)
      path = [recording, *Array(ancestors)].compact
      (path + [root_node(recording, path, roots_by_id)]).compact.uniq
    end

    def root_node(recording, path, roots_by_id)
      root_id = root_id_of(recording)
      return recording if root_id.blank?

      on_path = path.find { |row| row.id.to_s == root_id }
      return on_path if on_path
      return recording if recording.id.to_s == root_id

      roots_by_id[root_id] || recording
    end

    def root_id_of(recording)
      return unless recording.respond_to?(:root_recording_id)

      recording.root_recording_id.presence&.to_s
    end

    def parent_id_of(recording)
      return unless recording.respond_to?(:parent_recording_id)

      recording.parent_recording_id.presence&.to_s
    end
  end

  # AccessResolver asks the path for lookup_recordings.
  class PreparedPath
    def initialize(recordings)
      @lookup_recordings = recordings
    end

    attr_reader :lookup_recordings
  end
  private_constant :BatchRolePaths, :PreparedPath, :AmbiguousRecordingIds
end
