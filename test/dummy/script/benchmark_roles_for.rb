# frozen_string_literal: true

# Query count and wall time for role_for, roles_for, and authorized?.
#
# Run from the dummy app:
#
#   bin/rails runner script/benchmark_roles_for.rb
#
# The first run creates two trees and later runs reuse them:
#
# 1. A chain of 50 folders under one root. The actor's role on every node is
#    admin, inherited from the root.
# 2. A press center folder under one workspace, with 50 sibling pages. The
#    actor's role on every page is admin, inherited from the root.
#
# Each sample is one cold request: the query cache is cleared, then the work
# runs inside a request-style cache. SQL counts skip schema, transaction, and
# cache hits. Wall time is the median of 5 samples after one warmup.
#
# Sibling workloads:
# - looped role_for, one call per page
# - repeated authorized?(:view, :edit, :admin) and role_for on the same page
# - bulk roles_for
# - roles_for, then role_for and authorized?(:view) on each page
#
# The script exits unless RAILS_ENV is development or test.

COUNTS = [10, 50].freeze
RUNS = 5
SIBLING_COUNT = 50
REPEAT_CHECKS = 10

module BenchRolesFor
  module_function

  def run
    refuse_outside_development_or_test!
    ActiveRecord::Base.logger = nil
    Rails.logger.level = :error if Rails.logger
    ActiveJob::Base.queue_adapter = :test
    silence_query_tags!
    chain = ensure_chain_tree
    siblings = ensure_sibling_tree
    chain_rows = COUNTS.map { |count| bench_chain(chain, count) }
    sibling_rows = COUNTS.map { |count| bench_siblings(siblings, count) }
    print_chain_table(chain_rows)
    print_sibling_table(sibling_rows)
  end

  def refuse_outside_development_or_test!
    return if development_or_test?

    abort "script/benchmark_roles_for.rb runs only in development or test"
  end

  def development_or_test?
    return false unless defined?(Rails) && Rails.respond_to?(:env)

    Rails.env.development? || Rails.env.test?
  end

  def silence_query_tags!
    return unless defined?(ActiveRecord::QueryLogs)

    ActiveRecord::QueryLogs.define_singleton_method(:call) { |sql, _connection = nil| sql }
  end

  def bench_chain(tree, count)
    actor = User.find(tree.fetch(:actor_id))
    targets = tree.fetch(:node_ids).last(count).map { |id| RecordingStudio::Recording.find(id) }
    raise "expected #{count} recordings, got #{targets.size}" unless targets.size == count

    single = sample { targets.each { |recording| RecordingStudioAccessible.role_for(actor: actor, recording: recording) } }
    batch = sample { RecordingStudioAccessible.roles_for(actor: actor, recordings: targets) }
    batch[:result].each do |recording, role|
      raise "expected :admin for #{recording.id}, got #{role.inspect}" unless role == :admin
    end

    { recordings: count, role_for: single, roles_for: batch }
  end

  def bench_siblings(tree, count)
    actor = User.find(tree.fetch(:actor_id))
    targets = tree.fetch(:page_ids).first(count).map { |id| RecordingStudio::Recording.find(id) }
    raise "expected #{count} pages, got #{targets.size}" unless targets.size == count

    page = targets.first
    looped = sample { loop_role_for(actor, targets) }
    repeated = sample { repeat_checks(actor, page) }
    batch = sample { RecordingStudioAccessible.roles_for(actor: actor, recordings: targets) }
    warmed = sample { batch_then_checks(actor, targets) }
    assert_admin_roles!(batch[:result])
    assert_admin_roles!(warmed[:result])

    {
      recordings: count,
      looped: looped,
      repeated: repeated,
      roles_for: batch,
      warmed: warmed
    }
  end

  def loop_role_for(actor, targets)
    targets.each do |recording|
      role = RecordingStudioAccessible.role_for(actor: actor, recording: recording)
      raise "expected :admin for #{recording.id}, got #{role.inspect}" unless role == :admin
    end
  end

  def repeat_checks(actor, recording)
    REPEAT_CHECKS.times do
      %i[view edit admin].each do |role|
        allowed = RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)
        raise "expected #{role} on #{recording.id}" unless allowed
      end
      found = RecordingStudioAccessible.role_for(actor: actor, recording: recording)
      raise "expected :admin for #{recording.id}, got #{found.inspect}" unless found == :admin
    end
  end

  def batch_then_checks(actor, targets)
    roles = RecordingStudioAccessible.roles_for(actor: actor, recordings: targets)
    targets.each do |recording|
      found = RecordingStudioAccessible.role_for(actor: actor, recording: recording)
      raise "expected :admin for #{recording.id}, got #{found.inspect}" unless found == :admin

      allowed = RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :view)
      raise "expected view on #{recording.id}" unless allowed
    end
    roles
  end

  def assert_admin_roles!(roles)
    roles.each do |recording, role|
      raise "expected :admin for #{recording.id}, got #{role.inspect}" unless role == :admin
    end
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
      result: samples.last[:result]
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
    { queries: sql.size, wall_ms: wall_ms, cached: cached, result: result }
  end

  def median(values)
    ordered = values.sort
    ordered[ordered.length / 2]
  end

  def ensure_chain_tree
    name = "Roles for bench"
    workspace = Workspace.find_by(name: name)
    existing = existing_chain_tree(workspace) if workspace
    return existing if existing

    owner = user("roles-for-bench-owner@example.com")
    Current.actor = owner
    workspace ||= Workspace.create!(name: name)
    root = RecordingStudio.root_recording_for(workspace) || create_root!(workspace, owner)
    RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: owner)
    actor = user("roles-for-bench-actor@example.com")
    grant!(recording: root, actor: actor, role: :admin, manager_actor: owner)
    nodes = [root, *chain(root, 49)]
    raise "built #{nodes.size} nodes" unless nodes.size == 50

    { actor_id: actor.id, node_ids: nodes.map(&:id) }
  end

  def existing_chain_tree(workspace)
    root = RecordingStudio.root_recording_for(workspace)
    return if root.nil?

    nodes = [root]
    current = root
    49.times do
      current = folder_child(current)
      return if current.nil?

      nodes << current
    end
    return if folder_child(nodes.last)

    actor = User.find_by(email: "roles-for-bench-actor@example.com")
    return if actor.nil?
    return unless RecordingStudioAccessible.role_for(actor: actor, recording: nodes.last) == :admin

    { actor_id: actor.id, node_ids: nodes.map(&:id) }
  end

  def ensure_sibling_tree
    name = "Roles for sibling bench"
    workspace = Workspace.find_by(name: name)
    existing = existing_sibling_tree(workspace) if workspace
    return existing if existing

    owner = user("roles-for-bench-owner@example.com")
    Current.actor = owner
    workspace ||= Workspace.create!(name: name)
    root = RecordingStudio.root_recording_for(workspace) || create_root!(workspace, owner)
    RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: owner)
    actor = user("roles-for-bench-actor@example.com")
    grant!(recording: root, actor: actor, role: :admin, manager_actor: owner)
    folder = workspace.folders.find_by(name: "Press center") ||
             workspace.folders.create!(name: "Press center", summary: "Press center", position: 0)
    center = child_recording(folder, root)
    pages = SIBLING_COUNT.times.map { |index| sibling_page(folder, center, index) }
    raise "built #{pages.size} pages" unless pages.size == SIBLING_COUNT

    { actor_id: actor.id, page_ids: pages.map(&:id) }
  end

  def existing_sibling_tree(workspace)
    root = RecordingStudio.root_recording_for(workspace)
    return if root.nil?

    folder = workspace.folders.find_by(name: "Press center")
    return if folder.nil?

    center = RecordingStudio::Recording.unscoped.kept.find_by(
      parent_recording_id: root.id, recordable_type: "Folder", recordable_id: folder.id
    )
    return if center.nil?

    pages = RecordingStudio::Recording.unscoped.kept.where(
      parent_recording_id: center.id, recordable_type: "Page"
    ).order(:created_at, :id).limit(SIBLING_COUNT).to_a
    return if pages.size != SIBLING_COUNT

    actor = User.find_by(email: "roles-for-bench-actor@example.com")
    return if actor.nil?
    return unless RecordingStudioAccessible.role_for(actor: actor, recording: pages.last) == :admin

    { actor_id: actor.id, page_ids: pages.map(&:id) }
  end

  def sibling_page(folder, center, index)
    page = folder.pages.find_by(title: "Sibling #{index}") ||
           folder.pages.create!(title: "Sibling #{index}", summary: "Sibling", position: index)
    child_recording(page, center)
  end

  def child_recording(recordable, parent)
    found = RecordingStudio::Recording.unscoped.kept.find_by(
      parent_recording_id: parent.id,
      recordable_type: recordable.class.name,
      recordable_id: recordable.id
    )
    return found if found

    RecordingStudio.root_recording_or_self(parent).record(
      recordable,
      parent_recording: parent,
      actor: Current.actor
    )
  end

  def chain(root, length)
    folder = root.recordable.folders.find_by(name: "Bench") ||
             root.recordable.folders.create!(name: "Bench", summary: "Bench", position: 0)
    parent = root
    nodes = []
    length.times do
      parent = insert_child(parent: parent, root: root, recordable_id: folder.id)
      nodes << parent
    end
    nodes
  end

  def create_root!(recordable, actor)
    RecordingStudio.create_root_recording!(recordable, actor: actor, impersonator: nil, metadata: {})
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

  def grant!(recording:, actor:, role:, manager_actor:)
    result = RecordingStudioAccessible.grant_access(
      recording: recording, actor: actor, role: role, manager_actor: manager_actor
    )
    raise result.error if result.failure?

    result.value
  end

  def user(email)
    found = User.find_by(email: email)
    return found if found

    User.create!(email: email, password: "Password", password_confirmation: "Password")
  end

  def print_chain_table(rows)
    puts
    puts "chain"
    puts "| recordings | role_for queries | role_for ms | roles_for queries | roles_for ms |"
    puts "| --- | --- | --- | --- | --- |"
    rows.each do |row|
      puts format(
        "| %d | %d | %.2f | %d | %.2f |",
        row[:recordings],
        row[:role_for][:queries],
        row[:role_for][:wall_ms],
        row[:roles_for][:queries],
        row[:roles_for][:wall_ms]
      )
    end
    puts
    puts "cached hits during measured chain runs: " \
         "role_for #{rows.map { |row| row[:role_for][:cached] }.inspect}, " \
         "roles_for #{rows.map { |row| row[:roles_for][:cached] }.inspect}"
  end

  def print_sibling_table(rows)
    puts
    puts "siblings"
    puts "| pages | looped role_for q | looped ms | repeated checks q | repeated ms | " \
         "roles_for q | roles_for ms | roles_for then checks q | roles_for then checks ms |"
    puts "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"
    rows.each do |row|
      puts format(
        "| %d | %d | %.2f | %d | %.2f | %d | %.2f | %d | %.2f |",
        row[:recordings],
        row[:looped][:queries],
        row[:looped][:wall_ms],
        row[:repeated][:queries],
        row[:repeated][:wall_ms],
        row[:roles_for][:queries],
        row[:roles_for][:wall_ms],
        row[:warmed][:queries],
        row[:warmed][:wall_ms]
      )
    end
    puts
    puts "cached hits during measured sibling runs: " \
         "looped #{rows.map { |row| row[:looped][:cached] }.inspect}, " \
         "repeated #{rows.map { |row| row[:repeated][:cached] }.inspect}, " \
         "roles_for #{rows.map { |row| row[:roles_for][:cached] }.inspect}, " \
         "warmed #{rows.map { |row| row[:warmed][:cached] }.inspect}"
  end
end

BenchRolesFor.run
