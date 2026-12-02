# frozen_string_literal: true

require "recording_studio_accessible/extracted/recording_studio/services/access_resolver"
require "recording_studio_accessible/extracted/recording_studio/services/batch_ancestor_records"

module RecordingStudioAccessible
  # Effective role for many recordings, matching role_for for each one.
  #
  # Saved recordings share one ancestor query and one grant query. Dependent
  # grants then use AccessGrantLookup's manager preload. A seed whose walk
  # hits a cycle or the depth cap uses AccessPath for that recording only.
  # AccessPath already rescues TreeWalkError into the in-memory parent walk.
  #
  # A raised error from the shared read denies every recording in the call.
  # It does not fall through to role_for.
  class BatchRoles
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

      assign_roles(list)
    rescue StandardError
      denied(list)
    end

    private

    attr_reader :actor

    def assign_roles(list)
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
      resolver.resolve_role&.to_sym
    end

    def denied(list)
      list.to_h { |recording| [recording, nil] }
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
  private_constant :BatchRolePaths, :PreparedPath
end
