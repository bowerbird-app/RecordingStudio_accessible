# frozen_string_literal: true

# Query count and wall time for role_for and allowed? when one actor holds
# several dependent grants along one recording path.
#
# Run from the dummy app, on the same rows, before and after the lookup change:
#
#   bin/rails runner script/benchmark_dependent_grants.rb
#
# The first run creates two trees (5 grants and 25 grants) and later runs reuse
# them. Each sample is one cold check: the query cache is cleared, then the
# check runs inside a request-style cache. SQL counts skip schema, transaction,
# and cache hits. Wall time is the median of 5 samples after one warmup.

COUNTS = [5, 25].freeze
RUNS = 5

module BenchDependentGrants
  module_function

  def run
    ActiveRecord::Base.logger = nil
    Rails.logger.level = :error if Rails.logger
    ActiveJob::Base.queue_adapter = :test
    silence_query_tags!

    rows = COUNTS.map { |count| bench(count) }
    print_table(rows)
    print_repeats(rows.last)
  end

  def silence_query_tags!
    return unless defined?(ActiveRecord::QueryLogs)

    ActiveRecord::QueryLogs.define_singleton_method(:call) { |sql, _connection = nil| sql }
  end

  def bench(count)
    tree = ensure_tree(count)
    leaf = RecordingStudio::Recording.find(tree.fetch(:leaf_id))
    actor = User.find(tree.fetch(:actor_id))
    path = RecordingStudio::Services::AccessPath.new(recording: leaf).build
    unless path.lookup_recordings.size == count
      raise "expected #{count} lookup recordings, got #{path.lookup_recordings.size}"
    end

    role = RecordingStudioAccessible.role_for(actor: actor, recording: leaf)
    allowed = RecordingStudioAccessible.authorized?(actor: actor, recording: leaf, role: :view)
    raise "expected :view, got #{role.inspect}" unless role == :view
    raise "expected allowed?" unless allowed

    {
      grants: count,
      role_for: sample { RecordingStudioAccessible.role_for(actor: actor, recording: fresh(tree[:leaf_id])) },
      allowed: sample { RecordingStudioAccessible.authorized?(actor: actor, recording: fresh(tree[:leaf_id]), role: :view) }
    }
  end

  def fresh(id)
    RecordingStudio::Recording.find(id)
  end

  def sample
    time_once { yield }
    samples = RUNS.times.map { time_once { yield } }
    counts = samples.map { |sample| sample[:queries] }.uniq
    raise "query count moved across runs: #{counts.inspect}" if counts.size > 1

    {
      queries: counts.first,
      wall_ms: median(samples.map { |sample| sample[:wall_ms] }),
      cached: samples.map { |sample| sample[:cached] }.max,
      sql: samples.first[:sql]
    }
  end

  def time_once
    GC.start
    ActiveRecord::Base.connection.clear_query_cache
    sql = []
    cached = 0
    result = nil
    started = nil
    callback = lambda do |*args|
      payload = ActiveSupport::Notifications::Event.new(*args).payload
      if payload[:cached]
        cached += 1
        next
      end
      next if payload[:name] == "SCHEMA" || payload[:name] == "TRANSACTION"

      sql << payload[:sql].to_s.squish
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActiveRecord::Base.cache do
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        result = yield
      end
    end
    wall_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000.0
    { queries: sql.size, wall_ms: wall_ms, cached: cached, sql: sql, result: result }
  end

  def median(values)
    ordered = values.sort
    ordered[ordered.length / 2]
  end

  def ensure_tree(count)
    name = "Dependent grant bench #{count}"
    workspace = Workspace.find_by(name: name)
    existing = existing_tree(workspace, count) if workspace
    return existing if existing

    owner = user("dep-bench-#{count}-owner@example.com")
    Current.actor = owner
    workspace ||= Workspace.create!(name: name)
    root = RecordingStudio.root_recording_for(workspace) || create_root!(workspace, owner)
    RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: owner)
    nodes = [root, *chain(root, count - 1, owner)]
    raise "built #{nodes.size} nodes for #{count}" unless nodes.size == count

    actor = user("dep-bench-#{count}-subject@example.com")
    nodes.each_with_index do |node, index|
      manager = user("dep-bench-#{count}-manager-#{index}@example.com")
      manager_grant = grant!(recording: node, actor: manager, role: :admin, manager_actor: owner)
      grant!(recording: node, actor: actor, role: :view, manager_actor: owner, depends_on: manager_grant)
    end

    { leaf_id: nodes.last.id, actor_id: actor.id }
  end

  def existing_tree(workspace, count)
    root = RecordingStudio.root_recording_for(workspace)
    return if root.nil?

    nodes = [root]
    current = root
    (count - 1).times do
      current = folder_child(current)
      return if current.nil?

      nodes << current
    end
    return if folder_child(nodes.last)

    actor = User.find_by(email: "dep-bench-#{count}-subject@example.com")
    return if actor.nil?

    grants = RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(
      recordings: nodes, actor: actor
    ).to_a
    return unless grants.size == count
    return unless grants.all? { |grant| grant.recordable.depends_on_recording_id.present? }

    { leaf_id: nodes.last.id, actor_id: actor.id }
  end

  def chain(root, length, actor)
    folder = root.recordable.folders.find_by(name: "Bench") ||
             root.recordable.folders.create!(name: "Bench", summary: "Bench", position: 0)
    first = find_folder(root, folder) || root.record(folder, parent_recording: root, actor: actor)
    nodes = [first]
    parent = first
    (length - 1).times do
      parent = insert_child(parent: parent, root: root, recordable_id: folder.id)
      nodes << parent
    end
    nodes
  end

  def create_root!(recordable, actor)
    RecordingStudio.create_root_recording!(recordable, actor: actor, impersonator: nil, metadata: {})
  end

  def find_folder(parent, folder)
    RecordingStudio::Recording.unscoped.kept.find_by(
      parent_recording_id: parent.id, recordable_type: "Folder", recordable_id: folder.id
    )
  end

  def folder_child(parent)
    RecordingStudio::Recording.unscoped.kept.where(
      parent_recording_id: parent.id, recordable_type: "Folder"
    ).order(:created_at, :id).first
  end

  def insert_child(parent:, root:, recordable_id:)
    connection = ActiveRecord::Base.connection
    now = Time.current
    id = SecureRandom.uuid
    connection.exec_insert(<<~SQL.squish, "SQL", [])
      INSERT INTO recording_studio_recordings
        (id, recordable_type, recordable_id, parent_recording_id, root_recording_id, created_at, updated_at)
      VALUES
        (#{connection.quote(id)}, 'Folder', #{connection.quote(recordable_id)},
         #{connection.quote(parent.id)}, #{connection.quote(root.id)},
         #{connection.quote(now)}, #{connection.quote(now)})
    SQL
    RecordingStudio::Recording.find(id)
  end

  def grant!(recording:, actor:, role:, manager_actor:, depends_on: nil)
    result = RecordingStudioAccessible.grant_access(
      recording: recording, actor: actor, role: role, manager_actor: manager_actor, depends_on: depends_on
    )
    raise result.error if result.failure?

    result.value
  end

  def user(email)
    found = User.find_by(email: email)
    return found if found

    User.create!(email: email, password: "Password", password_confirmation: "Password")
  end

  def print_table(rows)
    puts
    puts "| grants | role_for queries | role_for ms | allowed? queries | allowed? ms |"
    puts "| --- | --- | --- | --- | --- |"
    rows.each do |row|
      puts format(
        "| %d | %d | %.2f | %d | %.2f |",
        row[:grants],
        row[:role_for][:queries],
        row[:role_for][:wall_ms],
        row[:allowed][:queries],
        row[:allowed][:wall_ms]
      )
    end
    puts
    puts "cached hits during measured runs: " \
         "role_for #{rows.map { |row| row[:role_for][:cached] }.inspect}, " \
         "allowed? #{rows.map { |row| row[:allowed][:cached] }.inspect}"
  end

  def print_repeats(row)
    puts
    puts "Repeated statements during one role_for of #{row[:grants]} grants:"
    histogram(row[:role_for][:sql]).first(12).each do |sql, count|
      puts format("%4d  %s", count, sql)
    end
  end

  def histogram(statements)
    statements.map { |sql| fingerprint(sql) }.tally.sort_by { |_sql, count| -count }
  end

  def fingerprint(sql)
    sql.gsub(/'[0-9a-f-]{36}'/i, "?").gsub(/\$\d+/, "?").gsub(/\b\d+\b/, "?").gsub(/\s+/, " ")
  end
end

BenchDependentGrants.run
