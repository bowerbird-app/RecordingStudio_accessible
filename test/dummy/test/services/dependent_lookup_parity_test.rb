# frozen_string_literal: true

require_relative "../test_helper"

class DependentLookupParityTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @admin = create_user("lookup-parity-admin@example.com")
    Current.actor = @admin
    @workspace = Workspace.create!(name: "Lookup Parity")
    @root = create_root_recording(@workspace)
    folder = Folder.create!(workspace: @workspace, name: "Lookup", summary: "Lookup", position: 0)
    @folder = create_child_recording(recordable: folder, parent_recording: @root)
    create_direct_access_recording(actor: @admin, role: :admin, parent_recording: @root)
    @other_root = create_root_recording(Workspace.create!(name: "Lookup Parity Other"))
  end

  teardown do
    Current.actor = nil
  end

  test "preloaded role_for matches a per row check for each dependent case" do
    direct = create_user("lookup-parity-direct@example.com")
    inherited = create_user("lookup-parity-inherited@example.com")
    active = create_user("lookup-parity-active@example.com")
    trashed = create_user("lookup-parity-trashed@example.com")
    revoked = create_user("lookup-parity-revoked@example.com")
    off_root = create_user("lookup-parity-off-root@example.com")
    weaker = create_user("lookup-parity-weaker@example.com")
    chained = create_user("lookup-parity-chained@example.com")
    cycle_actor = create_user("lookup-parity-cycle@example.com")
    covered = create_user("lookup-parity-covered@example.com")

    create_direct_access_recording(actor: direct, role: :view, parent_recording: @folder)
    create_direct_access_recording(actor: inherited, role: :edit, parent_recording: @root)
    grant_dependent(actor: active, role: :view, manager_role: :edit)
    trashed_manager, = grant_dependent(actor: trashed, role: :view, manager_role: :edit)
    revoked_manager, revoked_grant = grant_dependent(actor: revoked, role: :view, manager_role: :admin)
    off_root_manager, = grant_dependent(actor: off_root, role: :view, manager_role: :edit)
    weaker_manager, = grant_dependent(actor: weaker, role: :edit, manager_role: :admin)
    grant_chain(actor: chained)
    grant_cycle(actor: cycle_actor)
    grant_dependent(actor: covered, role: :view, manager_role: :edit, parent: @folder)
    create_direct_access_recording(actor: covered, role: :admin, parent_recording: @root)

    trashed_manager.update_column(:trashed_at, Time.current)
    off_root_manager.update_column(:root_recording_id, @other_root.id)
    update_stored_role!(weaker_manager, :view)
    revoke_manager!(revoked_manager)

    assert_equal revoked_grant.id, RecordingStudio::Recording.unscoped.find_by(id: revoked_grant.id)&.id

    assert_parity direct, @folder, :view
    assert_parity inherited, @folder, :edit
    assert_parity active, @folder, :view
    assert_parity trashed, @folder, nil
    assert_parity revoked, @folder, nil
    assert_parity off_root, @folder, nil
    assert_parity weaker, @folder, nil
    assert_parity chained, @folder, :view
    assert_parity cycle_actor, @folder, nil
    assert_parity covered, @folder, :admin
  end

  test "role_for loads manager recordings once per hop" do
    actor = create_user("lookup-parity-width@example.com")
    nodes = [@root, @folder]
    parent = @folder
    6.times do |index|
      parent = insert_child(parent)
      nodes << parent
      raise "chain broke at #{index}" if parent.nil?
    end

    nodes.each_with_index do |node, index|
      manager = create_user("lookup-parity-width-manager-#{index}@example.com")
      manager_grant = grant_on(node, actor: manager, role: :admin)
      grant_on(node, actor: actor, role: :view, depends_on: manager_grant)
    end

    leaf = nodes.last
    assert_parity actor, leaf, :view
    sql = sql_during { RecordingStudioAccessible.role_for(actor: actor, recording: leaf) }
    manager_loads = sql.count { |statement| statement.include?('"recording_studio_recordings"."id" IN') }
    single_loads = sql.count { |statement| single_recording_load?(statement) }

    assert_operator manager_loads, :>=, 1, sql.grep(/recording_studio_recordings/).join("\n")
    assert_operator single_loads, :<=, nodes.size, "single=#{single_loads} nodes=#{nodes.size}"
  end

  test "a manager that is not an access recording stays denied" do
    actor = create_user("lookup-parity-not-access@example.com")
    _manager, grant = grant_dependent(actor: actor, role: :view, manager_role: :edit)
    point_at(grant, @folder)

    assert_parity actor, @folder, nil
  end

  test "a dangling or hard deleted manager stays denied" do
    deleted = create_user("lookup-parity-deleted@example.com")
    dangling = create_user("lookup-parity-dangling@example.com")
    manager, = grant_dependent(actor: deleted, role: :view, manager_role: :edit)
    _kept, grant = grant_dependent(actor: dangling, role: :view, manager_role: :edit)
    hard_delete_recording!(manager)
    point_at(grant, Struct.new(:id).new(SecureRandom.uuid))

    assert_nil RecordingStudio::Recording.unscoped.find_by(id: manager.id)
    assert_parity deleted, @folder, nil
    assert_parity dangling, @folder, nil
  end

  test "a broken middle hop in a chain of three stays denied" do
    trashed_actor = create_user("lookup-parity-mid-trash@example.com")
    revoked_actor = create_user("lookup-parity-mid-revoke@example.com")
    off_root_actor = create_user("lookup-parity-mid-root@example.com")
    trashed_middle = grant_three(trashed_actor)
    revoked_middle = grant_three(revoked_actor)
    off_root_middle = grant_three(off_root_actor)

    trashed_middle.update_column(:trashed_at, Time.current)
    revoke_manager!(revoked_middle)
    off_root_middle.update_column(:root_recording_id, @other_root.id)

    assert_parity trashed_actor, @folder, nil
    assert_parity revoked_actor, @folder, nil
    assert_parity off_root_actor, @folder, nil
  end

  test "a trashed grant stays denied" do
    actor = create_user("lookup-parity-trashed-grant@example.com")
    _manager, grant = grant_dependent(actor: actor, role: :view, manager_role: :edit)
    grant.update_column(:trashed_at, Time.current)

    assert RecordingStudio::Recording.unscoped.find(grant.id).trashed_at
    assert_parity actor, @folder, nil
  end

  test "a denied edit or admin dependent stays denied for view edit and admin" do
    edit_actor = create_user("lookup-parity-denied-edit@example.com")
    admin_actor = create_user("lookup-parity-denied-admin@example.com")
    edit_manager, = grant_dependent(actor: edit_actor, role: :edit, manager_role: :admin)
    admin_manager, = grant_dependent(actor: admin_actor, role: :admin, manager_role: :admin)
    edit_manager.update_column(:trashed_at, Time.current)
    admin_manager.update_column(:trashed_at, Time.current)

    assert_parity edit_actor, @folder, nil
    assert_parity admin_actor, @folder, nil
  end

  test "child list membership matches the per row role" do
    actor = create_user("lookup-parity-children@example.com")
    kept = add_folder("Kept child")
    dropped = add_folder("Dropped child")
    dropped_manager, = grant_dependent(actor: actor, role: :view, manager_role: :edit, parent: dropped)
    grant_dependent(actor: actor, role: :view, manager_role: :edit, parent: kept)
    dropped_manager.update_column(:trashed_at, Time.current)

    assert_parity actor, kept, :view
    assert_parity actor, dropped, nil

    listed = RecordingStudioAccessible.recordings_for(actor: actor, parent_recording: @root).pluck(:id).sort
    children = RecordingStudio::Recording.where(parent_recording_id: @root.id).to_a
    by_lookup = children.select { |child| RecordingStudioAccessible.role_for(actor: actor, recording: child) }.map(&:id).sort
    by_row = children.select { |child| role_without_preload(actor, child) }.map(&:id).sort

    assert_equal by_row, by_lookup, "child roles diverged"
    assert_equal by_row, listed, "child list diverged from the per row role"
    assert_equal [kept.id], listed
  end

  test "manager preload issues one query per dependency hop" do
    actor = create_user("lookup-parity-hops@example.com")
    top = grant_on(@folder, actor: create_user("lookup-parity-hop-top@example.com"), role: :admin)
    mid = grant_on(@folder, actor: create_user("lookup-parity-hop-mid@example.com"), role: :edit, depends_on: top)
    low = grant_on(@folder, actor: create_user("lookup-parity-hop-low@example.com"), role: :edit, depends_on: mid)
    grant_on(@folder, actor: actor, role: :view, depends_on: low)
    manager_ids = [low.id, mid.id, top.id]

    assert_parity actor, @folder, :view
    events = sql_events_during { RecordingStudioAccessible.role_for(actor: actor, recording: @folder) }
    loads = events.count { |payload| manager_preload?(payload, manager_ids) }
    detail = events.map { |payload| [payload[:sql].to_s.squish, bind_text(payload)].join(" ") }
                   .grep(/recording_studio_recordings/).join("\n")

    assert_equal manager_ids.size, loads, detail
  end

  private

  def assert_parity(actor, recording, expected)
    via_lookup = RecordingStudioAccessible.role_for(actor: actor, recording: recording)
    via_row = role_without_preload(actor, recording)
    detail = "#{actor.email} lookup=#{via_lookup.inspect} row=#{via_row.inspect}"
    if via_lookup.nil? || via_row.nil?
      assert_nil via_lookup, detail
      assert_nil via_row, detail
    else
      assert_equal via_row, via_lookup, detail
    end
    if expected.nil?
      assert_nil via_lookup, detail
    else
      assert_equal expected, via_lookup, detail
    end
    if expected
      assert RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: expected), actor.email
    else
      %i[view edit admin].each do |role|
        refute RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role), actor.email
      end
    end
  end

  def role_without_preload(actor, recording)
    path = RecordingStudio::Services::AccessPath.new(recording: recording).build
    grants = RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(
      recordings: path.lookup_recordings, actor: actor
    ).to_a
    best_name = nil
    best_rank = nil
    path.lookup_recordings.each do |node|
      grants.each do |grant|
        next unless grant.parent_recording_id == node.id
        next unless RecordingStudioAccessible::DependentAccess.effective?(grant)

        role = grant.recordable.role
        rank = RecordingStudioAccessible::RoleRegistry.rank_on(node, role)
        next unless rank
        next if best_rank && rank <= best_rank

        best_name = role
        best_rank = rank
      end
    end
    best_name&.to_sym
  end

  def grant_dependent(actor:, role:, manager_role:, parent: @folder)
    holder = create_user("lookup-parity-holder-#{actor.email}")
    manager_grant = grant_on(parent, actor: holder, role: manager_role)
    grant = grant_on(parent, actor: actor, role: role, depends_on: manager_grant)
    [manager_grant, grant]
  end

  def grant_chain(actor:)
    holder = create_user("lookup-parity-chain-holder@example.com")
    middle_actor = create_user("lookup-parity-chain-middle@example.com")
    top = grant_on(@folder, actor: holder, role: :admin)
    middle = grant_on(@folder, actor: middle_actor, role: :edit, depends_on: top)
    grant_on(@folder, actor: actor, role: :view, depends_on: middle)
  end

  def grant_three(actor)
    holder = create_user("lookup-parity-three-holder-#{actor.email}")
    middle_actor = create_user("lookup-parity-three-middle-#{actor.email}")
    top = grant_on(@folder, actor: holder, role: :admin)
    middle = grant_on(@folder, actor: middle_actor, role: :edit, depends_on: top)
    grant_on(@folder, actor: actor, role: :view, depends_on: middle)
    middle
  end

  def add_folder(name)
    folder = Folder.create!(workspace: @workspace, name: name, summary: name, position: 0)
    create_child_recording(recordable: folder, parent_recording: @root)
  end

  def hard_delete_recording!(recording)
    RecordingStudio::Event.where(recording_id: recording.id).delete_all
    recording.delete
  end

  def grant_cycle(actor:)
    other = create_user("lookup-parity-cycle-other@example.com")
    top = grant_on(@folder, actor: @admin, role: :admin)
    left = grant_on(@folder, actor: actor, role: :view, depends_on: top)
    right = grant_on(@folder, actor: other, role: :view, depends_on: top)
    point_at(left, right)
    point_at(right, left)
  end

  def grant_on(recording, actor:, role:, depends_on: nil)
    result = RecordingStudioAccessible.grant_access(
      recording: recording, actor: actor, role: role, manager_actor: @admin, depends_on: depends_on
    )
    assert result.success?, result.error
    result.value
  end

  def revoke_manager!(manager_grant)
    result = RecordingStudioAccessible.revoke_access(
      recording: @folder, access_recording: manager_grant, manager_actor: @admin
    )
    assert result.success?, result.error
  end

  def point_at(grant, manager)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_accesses
      SET depends_on_recording_id = #{connection.quote(manager.id)}
      WHERE id = #{connection.quote(grant.recordable_id)}
    SQL
  end

  def update_stored_role!(access_recording, role)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_accesses
      SET role = #{connection.quote(role.to_s)}
      WHERE id = #{connection.quote(access_recording.recordable_id)}
    SQL
  end

  def insert_child(parent)
    connection = ActiveRecord::Base.connection
    now = Time.current
    id = SecureRandom.uuid
    connection.exec_insert(<<~SQL.squish, "SQL", [])
      INSERT INTO recording_studio_recordings
        (id, recordable_type, recordable_id, parent_recording_id, root_recording_id, created_at, updated_at)
      VALUES
        (#{connection.quote(id)}, 'Folder', #{connection.quote(parent.recordable_id)},
         #{connection.quote(parent.id)}, #{connection.quote(@root.id)},
         #{connection.quote(now)}, #{connection.quote(now)})
    SQL
    RecordingStudio::Recording.find(id)
  end

  def sql_during
    sql_events_during { yield }.map { |payload| payload[:sql].to_s.squish }
  end

  def sql_events_during
    ActiveRecord::Base.connection.clear_query_cache
    events = []
    callback = lambda do |*args|
      payload = ActiveSupport::Notifications::Event.new(*args).payload
      next if payload[:cached] || payload[:name] == "SCHEMA" || payload[:name] == "TRANSACTION"

      events << payload
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActiveRecord::Base.cache { yield }
    end
    events
  end

  def manager_preload?(payload, manager_ids)
    sql = payload[:sql].to_s.squish
    return false unless sql.include?('"recording_studio_recordings"')
    return false unless sql.include?('"id" =') || sql.include?('"id" IN')
    return false if sql.include?("LIMIT") || sql.include?("trashed_at")

    text = "#{sql} #{bind_text(payload)}"
    manager_ids.any? { |id| text.include?(id) }
  end

  def bind_text(payload)
    values = payload[:type_casted_binds].presence || payload[:binds]
    Array(values).flatten.map { |value| value.respond_to?(:value_for_database) ? value.value_for_database.to_s : value.to_s }.join(" ")
  end

  def single_recording_load?(statement)
    statement.include?('"recording_studio_recordings"."id" =') &&
      statement.exclude?("trashed_at") &&
      statement.exclude?('"id" IN')
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end
