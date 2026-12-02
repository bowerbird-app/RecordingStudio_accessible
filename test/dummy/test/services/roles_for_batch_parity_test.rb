# frozen_string_literal: true

require_relative "../test_helper"

class RolesForBatchParityTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @admin = create_user("roles-for-batch-admin@example.com")
    @actor = create_user("roles-for-batch-actor@example.com")
    Current.actor = @admin
  end

  teardown do
    Current.actor = nil
  end

  test "roles_for matches role_for for each recording in one batch" do
    expected = {}
    direct_root = owned_root("Roles For Direct")
    direct = add_folder(direct_root, "Direct")
    direct_page = add_page(direct, "Direct page")
    empty = add_folder(direct_root, "Empty")
    grant_on(direct, role: :view)
    expected[direct] = :view
    expected[direct_page] = :view
    expected[empty] = nil

    inherited_root = owned_root("Roles For Inherited")
    grant_on(inherited_root, role: :edit)
    inherited = add_folder(inherited_root, "Inherited")
    both = add_folder(inherited_root, "Both")
    stronger = add_folder(inherited_root, "Stronger")
    grant_on(both, role: :view)
    grant_on(stronger, role: :admin)
    expected[inherited] = :edit
    expected[both] = :edit
    expected[stronger] = :admin
    expected[inherited_root] = :edit

    revoked_root = owned_root("Roles For Revoked")
    revoked = add_folder(revoked_root, "Revoked")
    revoked_grant = grant_on(revoked, role: :view)
    revoke!(revoked, revoked_grant)
    expected[revoked] = nil

    dependent_root = owned_root("Roles For Dependent")
    active = add_folder(dependent_root, "Active dependent")
    trashed_manager_folder = add_folder(dependent_root, "Trashed manager")
    revoked_manager_folder = add_folder(dependent_root, "Revoked manager")
    chained = add_folder(dependent_root, "Chained")
    manager_off_root = add_folder(dependent_root, "Manager off root")
    covered = add_folder(dependent_root, "Covered")
    grant_dependent(active, :view)
    trashed_manager, = grant_dependent(trashed_manager_folder, :view)
    revoked_manager, = grant_dependent(revoked_manager_folder, :admin)
    grant_chain(chained)
    off_manager, = grant_dependent(manager_off_root, :view)
    grant_dependent(covered, :view)
    grant_on(covered, role: :admin)
    trashed_manager.update_column(:trashed_at, Time.current)
    revoke!(revoked_manager_folder, revoked_manager)
    off_manager.update_column(:root_recording_id, direct_root.id)
    expected[active] = :view
    expected[trashed_manager_folder] = nil
    expected[revoked_manager_folder] = nil
    expected[chained] = :view
    expected[manager_off_root] = nil
    expected[covered] = :admin

    trashed_root = owned_root("Roles For Trashed Root")
    trashed_child = add_folder(trashed_root, "Under trashed root")
    grant_on(trashed_root, role: :admin)
    trashed_root.update_column(:trashed_at, Time.current)
    expected[trashed_child] = :admin

    ancestor_root = owned_root("Roles For Trashed Ancestor")
    trashed_ancestor = add_folder(ancestor_root, "Trashed ancestor")
    under_trashed = add_page(trashed_ancestor, "Under trashed ancestor")
    grant_on(trashed_ancestor, role: :edit)
    trashed_ancestor.update_column(:trashed_at, Time.current)
    expected[under_trashed] = :edit

    plain_root = owned_root("Roles For Plain")
    declared = add_folder(plain_root, "Declared elsewhere")
    chain_grant = add_folder(plain_root, "Chain grant")
    declared.update_column(:root_recording_id, inherited_root.id)
    grant_on(chain_grant, role: :view)
    chain_grant.update_column(:root_recording_id, direct_root.id)
    expected[declared] = :edit
    expected[chain_grant] = :view

    unsaved_parent = RecordingStudio::Recording.new(parent_recording: direct)
    unsaved = RecordingStudio::Recording.new(parent_recording: unsaved_parent)
    with_id = RecordingStudio::Recording.new(id: SecureRandom.uuid, parent_recording: direct)
    orphan = RecordingStudio::Recording.new
    expected[unsaved] = :view
    expected[with_id] = :view
    expected[orphan] = nil

    list = expected.keys + [direct, direct, with_id]
    sql = sql_during { @roles = roles_for(list) }

    assert_equal 1, sql.count { |statement| statement.include?("WITH RECURSIVE") }, sql.grep(/RECURSIVE|ancestors/).join("\n")
    assert_equal %w[view edit admin], RecordingStudioAccessible.roles_for(direct)

    expected.each do |recording, role|
      single = RecordingStudioAccessible.role_for(actor: @actor, recording: recording)
      if role.nil?
        assert_nil single, label_for(recording)
        assert_nil @roles[recording], label_for(recording)
      else
        assert_equal role, single, label_for(recording)
        assert_equal role, @roles[recording], label_for(recording)
      end
      assert @roles.key?(recording)
    end
    assert_equal expected.size, @roles.size
    other = RecordingStudio::Recording.find(direct.id)
    refute_same other, direct
    assert_equal :view, @roles[other]
  end

  test "an empty list and a nil actor do not query" do
    root = owned_root("Roles For Empty")
    grant_on(root, role: :admin)

    assert_equal({}, roles_for([]))
    assert_equal({}, roles_for(nil))
    assert_equal [], sql_during { roles_for([]) }
    assert_equal [], sql_during { RecordingStudioAccessible.roles_for(actor: nil, recordings: [root]) }

    denied = RecordingStudioAccessible.roles_for(actor: nil, recordings: [root])
    assert_nil denied[root]
    assert_equal :admin, RecordingStudioAccessible.role_for(actor: @actor, recording: root)
  end

  test "duplicate recordings keep the same role" do
    root = owned_root("Roles For Duplicates")
    folder = add_folder(root, "Duplicate")
    grant_on(folder, role: :edit)
    again = RecordingStudio::Recording.find(folder.id)
    roles = roles_for([folder, folder, again])

    assert_equal :edit, roles[folder]
    assert_equal :edit, roles[again]
    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: again)
    assert_equal 1, roles.size
  end

  test "a walk error falls back per recording and still allows the others" do
    root = owned_root("Roles For Cycle")
    folder_record = Folder.create!(workspace: root.recordable, name: "Cycle", summary: "Cycle", position: 0)
    folder = create_child_recording(recordable: folder_record, parent_recording: root)
    page_record = Page.create!(folder: folder_record, title: "Cycle", summary: "Cycle", position: 0)
    page = create_child_recording(recordable: page_record, parent_recording: folder)
    healthy = add_folder(root, "Healthy")
    grant_on(folder, role: :edit)
    grant_on(healthy, role: :view)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_recordings
      SET parent_recording_id = #{connection.quote(page.id)}
      WHERE id = #{connection.quote(folder.id)}
    SQL
    page = RecordingStudio::Recording.find(page.id)
    healthy = RecordingStudio::Recording.find(healthy.id)
    assert_raises(RecordingStudio::TreeWalkError) { page.ancestors }

    roles = roles_for([page, healthy])

    assert_equal :edit, roles[page]
    assert_equal :view, roles[healthy]
    assert_equal RecordingStudioAccessible.role_for(actor: @actor, recording: page), roles[page]
    assert_equal RecordingStudioAccessible.role_for(actor: @actor, recording: healthy), roles[healthy]
  end

  test "a depth cap falls back to the single path for that recording only" do
    root = owned_root("Roles For Depth Cap")
    shallow = add_folder(root, "Shallow")
    grant_on(shallow, role: :view)
    leaf = RecordingStudio::Recording.find(insert_chain(root, shallow.recordable_id))
    buried = ancestor_at(leaf, 5)
    grant_on(buried, role: :edit)

    with_walk_cap(3) do
      assert_raises(RecordingStudio::TreeWalkError) { leaf.ancestors }
      roles = roles_for([leaf, shallow])

      assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: leaf)
      assert_equal :edit, roles[leaf]
      assert_equal :view, roles[shallow]
      assert_equal RecordingStudioAccessible.role_for(actor: @actor, recording: shallow), roles[shallow]
    end
  end

  test "a shared read failure denies every recording" do
    root = owned_root("Roles For Failure")
    folder = add_folder(root, "Failure")
    grant_on(folder, role: :admin)
    assert_equal :admin, RecordingStudioAccessible.role_for(actor: @actor, recording: folder)

    RecordingStudio::Services::BatchAncestorRecords.stub(:load, ->(*) { raise "db down" }) do
      roles = roles_for([folder, root])
      assert_nil roles[folder]
      assert_nil roles[root]
    end
    RecordingStudioAccessible::DirectAccessQuery.stub(:access_recordings_for_actor_in, ->(*) { raise "db down" }) do
      assert_nil roles_for([folder])[folder]
    end

    assert_equal :admin, RecordingStudioAccessible.role_for(actor: @actor, recording: folder)
  end

  test "same id copies with a different parent or root are nil" do
    home = owned_root("Roles For Saved Copy")
    folder = add_folder(home, "Stored")
    away = owned_root("Roles For Moved Copy")
    other_edit = owned_root("Roles For Other Edit")
    grant_on(away, role: :edit)
    grant_on(other_edit, role: :edit)
    kept = add_folder(away, "Kept")
    saved = RecordingStudio::Recording.find(folder.id)
    moved = RecordingStudio::Recording.find(folder.id)
    moved.parent_recording_id = away.id
    moved.root_recording_id = away.id

    assert_nil RecordingStudioAccessible.role_for(actor: @actor, recording: saved)
    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: moved)

    roles = roles_for([saved, moved, kept])
    assert_nil roles[saved]
    assert_nil roles[moved]
    assert_equal :edit, roles[kept]
    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: kept)
    assert_nil roles_for([saved])[saved]
    assert_equal :edit, roles_for([moved])[moved]

    root_only = RecordingStudio::Recording.find(folder.id)
    root_only.root_recording_id = away.id
    assert_nil roles_for([saved, root_only])[saved]
    assert_nil roles_for([saved, root_only])[root_only]

    parent_only = RecordingStudio::Recording.find(folder.id)
    parent_only.parent_recording_id = other_edit.id
    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: parent_only)
    assert_nil roles_for([saved, parent_only])[saved]

    also_edit = RecordingStudio::Recording.find(folder.id)
    also_edit.parent_recording_id = other_edit.id
    also_edit.root_recording_id = other_edit.id
    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: also_edit)
    assert_nil roles_for([moved, also_edit])[moved]
    assert_nil roles_for([moved, also_edit])[also_edit]
  end

  test "a denying around_service hook nils roles_for the same way as role_for" do
    root = owned_root("Roles For Denying Hook")
    folder = add_folder(root, "Hooked")
    grant_on(root, role: :admin)
    assert_equal :admin, RecordingStudioAccessible.role_for(actor: @actor, recording: folder)

    with_service_hooks(
      around: lambda do |service, block|
        next service.send(:success, nil) if service.is_a?(RecordingStudioAccessible::AuthorizationService)

        block.call
      end
    ) do
      assert_nil RecordingStudioAccessible.role_for(actor: @actor, recording: folder)
      assert_nil RecordingStudioAccessible.role_for(actor: @actor, recording: root)
      roles = roles_for([folder, root])
      assert_nil roles[folder]
      assert_nil roles[root]
    end

    assert_equal :admin, roles_for([folder, root])[folder]
  end

  test "service hooks run once per recording and can replace a nil role" do
    root = owned_root("Roles For Hook Calls")
    folder = add_folder(root, "Called")
    bare = owned_root("Roles For Hook Bare")
    grant_on(root, role: :admin)
    calls = []
    with_service_hooks(
      before: lambda do |service_class, args|
        next unless service_class == RecordingStudioAccessible::AuthorizationService

        calls << [:before, args]
      end,
      after: lambda do |service_class, result|
        next unless service_class == RecordingStudioAccessible::AuthorizationService

        calls << [:after, result.value]
      end,
      around: lambda do |service, block|
        result = block.call
        if result.value.nil? && service.is_a?(RecordingStudioAccessible::AuthorizationService)
          service.send(:success, :view)
        else
          result
        end
      end
    ) do
      roles = roles_for([folder, bare])
      batch_calls = calls.dup
      assert_equal :admin, roles[folder]
      assert_equal :view, roles[bare]
      assert_equal [[:before, {}], [:before, {}]], batch_calls.select { |call| call.first == :before }
      assert_equal [[:after, :admin], [:after, :view]], batch_calls.select { |call| call.first == :after }
      assert_equal :view, RecordingStudioAccessible.role_for(actor: @actor, recording: bare)
      assert_equal :admin, RecordingStudioAccessible.role_for(actor: @actor, recording: folder)
    end
  end

  test "a role changing hook runs once for same id copies" do
    root = owned_root("Roles For Hook Ladder")
    folder = add_folder(root, "Ladder")
    grant_on(folder, role: :view)
    copy = RecordingStudio::Recording.find(folder.id)
    ladder = { view: :edit, edit: :admin }
    with_service_hooks(
      around: lambda do |service, block|
        result = block.call
        next result unless service.is_a?(RecordingStudioAccessible::AuthorizationService)

        upgraded = ladder[result.value]
        upgraded ? service.send(:success, upgraded) : result
      end
    ) do
      roles = roles_for([folder, copy])
      assert_equal :edit, roles[folder]
      assert_equal :edit, roles[copy]
      assert_equal :edit, RecordingStudioAccessible.role_for(actor: @actor, recording: folder)
    end
  end

  test "a before_service hook that revokes a grant is visible to the batch" do
    root = owned_root("Roles For Hook Revoke")
    via_single = add_folder(root, "Via role_for")
    via_batch = add_folder(root, "Via roles_for")
    single_grant = grant_on(via_single, role: :admin)
    batch_grant = grant_on(via_batch, role: :admin)

    with_service_hooks(before: revoke_grant_hook(single_grant)) do
      assert_nil RecordingStudioAccessible.role_for(actor: @actor, recording: via_single)
    end
    with_service_hooks(before: revoke_grant_hook(batch_grant)) do
      ActiveRecord::Base.connection.clear_query_cache
      assert_nil roles_for([via_batch])[via_batch]
    end
  end

  test "a raising before_service hook raises out of roles_for" do
    root = owned_root("Roles For Hook Raise")
    folder = add_folder(root, "Raised")
    grant_on(folder, role: :admin)
    hooks = RecordingStudioAccessible.configuration.hooks
    hooks.raise_on_error = true
    hooks.before_service { raise "hook failed" }

    error = RecordingStudioAccessible::Hooks::HookError
    assert_raises(error) { RecordingStudioAccessible.role_for(actor: @actor, recording: folder) }
    assert_raises(error) { roles_for([folder]) }
  ensure
    hooks&.raise_on_error = false
    hooks&.clear(:before_service)
  end

  test "a non result around_service hook raises out of roles_for" do
    root = owned_root("Roles For Hook Result")
    folder = add_folder(root, "Result")
    grant_on(folder, role: :admin)

    with_service_hooks(around: ->(*) {}) do
      assert_raises(NoMethodError) { RecordingStudioAccessible.role_for(actor: @actor, recording: folder) }
      assert_raises(NoMethodError) { roles_for([folder]) }
    end
  end

  test "custom roles match role_for across roots" do
    Folder.accessible_roles :view, :download, :edit, :admin
    kit_root = owned_root("Roles For Download Root")
    kit = add_folder(kit_root, "Kit")
    page = add_page(kit, "Notes")
    edited = add_folder(kit_root, "Edited")
    plain_root = owned_root("Roles For View Root")
    plain = add_folder(plain_root, "Plain")
    stray = owned_root("Roles For Stray Download")
    grant_on(kit, role: :download)
    grant_on(edited, role: :edit)
    grant_on(plain_root, role: :view)
    create_direct_access_recording(actor: @actor, role: :download, parent_recording: stray)

    list = [kit, page, edited, plain, plain_root, kit_root, stray]
    roles = roles_for(list)

    list.each do |recording|
      single = RecordingStudioAccessible.role_for(actor: @actor, recording: recording)
      if single.nil?
        assert_nil roles[recording], label_for(recording)
      else
        assert_equal single, roles[recording], label_for(recording)
      end
    end
    assert_equal :download, roles[kit]
    assert_equal :download, roles[page]
    assert_equal :edit, roles[edited]
    assert_equal :view, roles[plain]
    assert_equal :view, roles[plain_root]
    assert_nil roles[kit_root]
    assert_nil roles[stray]
  ensure
    Folder.clear_accessible_roles! if Folder.instance_variable_defined?(:@accessible_role_set)
  end

  test "a chunked list keeps each role and reads each chunk" do
    root = owned_root("Roles For Chunks")
    grant_on(root, role: :admin)
    first = add_folder(root, "First chunk")
    second = add_page(first, "Second chunk")

    with_chunk_size(1) do
      sql = sql_during { @chunk_roles = roles_for([first, second]) }
      assert_equal 2, recursive_count(sql), sql.grep(/RECURSIVE/).join("\n")
    end

    assert_equal :admin, @chunk_roles[first]
    assert_equal :admin, @chunk_roles[second]
    assert_equal RecordingStudioAccessible.role_for(actor: @actor, recording: first), @chunk_roles[first]
    assert_equal RecordingStudioAccessible.role_for(actor: @actor, recording: second), @chunk_roles[second]
  end

  test "a shared read failure logs the error class and actor without the message" do
    root = owned_root("Roles For Log")
    folder = add_folder(root, "Logged")
    grant_on(folder, role: :admin)
    secret = "connection password must stay out of the log"
    previous = Rails.logger
    output = StringIO.new
    Rails.logger = ActiveSupport::Logger.new(output)

    RecordingStudio::Services::BatchAncestorRecords.stub(:load, ->(*) { raise RuntimeError, secret }) do
      roles = roles_for([folder, root])
      assert_nil roles[folder]
      assert_nil roles[root]
    end

    logged = output.string
    assert_includes logged, "RuntimeError"
    assert_includes logged, @actor.class.name
    assert_includes logged, @actor.id.to_s
    refute_includes logged, secret
  ensure
    Rails.logger = previous
  end

  test "many recordings use one ancestor query instead of one per parent" do
    root = owned_root("Roles For Queries")
    folder = Folder.create!(workspace: root.recordable, name: "Query", summary: "Query", position: 0)
    grant_on(root, role: :admin)
    nodes = [root]
    parent = root
    6.times do
      parent = insert_linked_child(parent, root, folder.id)
      nodes << parent
      manager = create_user("roles-for-query-manager-#{parent.id}@example.com")
      manager_grant = grant_on(parent, role: :admin, actor: manager)
      grant_on(parent, role: :view, depends_on: manager_grant)
    end
    targets = nodes.drop(1)

    batch_sql = sql_during { roles_for(targets) }
    single_sql = sql_during { targets.each { |recording| RecordingStudioAccessible.role_for(actor: @actor, recording: recording) } }

    assert_equal 1, recursive_count(batch_sql), batch_sql.grep(/RECURSIVE/).join("\n")
    assert_operator recursive_count(single_sql), :>, 1
    assert_operator recording_id_loads(batch_sql), :<, recording_id_loads(single_sql)
    targets.each do |recording|
      assert_equal :admin, roles_for([recording])[recording]
    end
  end

  private

  def roles_for(recordings)
    RecordingStudioAccessible.roles_for(actor: @actor, recordings: recordings)
  end

  def revoke_grant_hook(grant)
    lambda do |service_class, _args|
      next unless service_class == RecordingStudioAccessible::AuthorizationService
      next if grant.trashed_at.present?

      grant.update_column(:trashed_at, Time.current)
    end
  end

  def with_service_hooks(before: nil, after: nil, around: nil)
    hooks = RecordingStudioAccessible.configuration.hooks
    hooks.before_service(&before) if before
    hooks.after_service(&after) if after
    hooks.around_service(&around) if around
    yield
  ensure
    hooks&.clear(:before_service)
    hooks&.clear(:after_service)
    hooks&.clear(:around_service)
  end

  def with_chunk_size(size)
    batch = RecordingStudioAccessible::BatchRoles
    original = batch::CHUNK_SIZE
    batch.send(:remove_const, :CHUNK_SIZE)
    batch.const_set(:CHUNK_SIZE, size)
    yield
  ensure
    batch.send(:remove_const, :CHUNK_SIZE) if batch.const_defined?(:CHUNK_SIZE)
    batch.const_set(:CHUNK_SIZE, original)
  end

  def label_for(recording)
    return "unsaved" unless recording.respond_to?(:id) && recording.id.present?

    recording.id
  end

  def owned_root(name)
    root = create_root_recording(Workspace.create!(name: name))
    create_direct_access_recording(actor: @admin, role: :admin, parent_recording: root)
    root
  end

  def add_folder(root, name)
    folder = Folder.create!(workspace: root.recordable, name: name, summary: name, position: 0)
    create_child_recording(recordable: folder, parent_recording: root)
  end

  def add_page(folder_recording, title)
    page = Page.create!(folder: folder_recording.recordable, title: title, summary: title, position: 0)
    create_child_recording(recordable: page, parent_recording: folder_recording)
  end

  def grant_on(recording, role:, actor: @actor, depends_on: nil)
    result = RecordingStudioAccessible.grant_access(
      recording: recording, actor: actor, role: role, manager_actor: @admin, depends_on: depends_on
    )
    assert result.success?, result.error
    result.value
  end

  def grant_dependent(recording, role)
    holder = create_user("roles-for-holder-#{recording.id}@example.com")
    manager = grant_on(recording, role: :admin, actor: holder)
    grant = grant_on(recording, role: role, depends_on: manager)
    [manager, grant]
  end

  def grant_chain(recording)
    top_actor = create_user("roles-for-chain-top-#{recording.id}@example.com")
    mid_actor = create_user("roles-for-chain-mid-#{recording.id}@example.com")
    top = grant_on(recording, role: :admin, actor: top_actor)
    middle = grant_on(recording, role: :edit, actor: mid_actor, depends_on: top)
    grant_on(recording, role: :view, depends_on: middle)
  end

  def revoke!(recording, access_recording)
    result = RecordingStudioAccessible.revoke_access(
      recording: recording, access_recording: access_recording, manager_actor: @admin
    )
    assert result.success?, result.error
  end

  def insert_chain(root, recordable_id)
    parent = root
    leaf_id = nil
    6.times do
      leaf_id = insert_row(parent: parent, root: root, recordable_id: recordable_id)
      parent = RecordingStudio::Recording.find(leaf_id)
    end
    leaf_id
  end

  def ancestor_at(recording, hops)
    current = recording
    hops.times { current = current.parent_recording }
    current
  end

  def insert_linked_child(parent, root, recordable_id)
    RecordingStudio::Recording.find(insert_row(parent: parent, root: root, recordable_id: recordable_id))
  end

  def insert_row(parent:, root:, recordable_id:)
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
    id
  end

  def with_walk_cap(cap)
    tree = RecordingStudio::Tree
    original = tree::MAX_WALK_DEPTH
    tree.send(:remove_const, :MAX_WALK_DEPTH)
    tree.const_set(:MAX_WALK_DEPTH, cap)
    yield
  ensure
    tree.send(:remove_const, :MAX_WALK_DEPTH) if tree.const_defined?(:MAX_WALK_DEPTH)
    tree.const_set(:MAX_WALK_DEPTH, original)
  end

  def sql_during
    ActiveRecord::Base.connection.clear_query_cache
    events = []
    callback = lambda do |*args|
      payload = ActiveSupport::Notifications::Event.new(*args).payload
      next if payload[:cached] || payload[:name] == "SCHEMA" || payload[:name] == "TRANSACTION"

      events << payload[:sql].to_s.squish
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      ActiveRecord::Base.cache { yield }
    end
    events
  end

  def recursive_count(statements)
    statements.count { |statement| statement.include?("WITH RECURSIVE") }
  end

  def recording_id_loads(statements)
    statements.count do |statement|
      statement.include?("recording_studio_recordings") &&
        statement.include?('"id" IN') &&
        statement.exclude?("WITH RECURSIVE")
    end
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end
