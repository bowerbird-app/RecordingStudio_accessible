# frozen_string_literal: true

require_relative "../test_helper"

class GrantRoleCacheTest < ActiveSupport::TestCase
  setup do
    @admin = create_user("grant-cache-admin@example.com")
    @actor = create_user("grant-cache-actor@example.com")
    @stranger = create_user("grant-cache-stranger@example.com")
    Current.actor = @admin

    workspace = Workspace.create!(name: "Grant cache #{SecureRandom.hex(4)}")
    @root = create_root_recording(workspace)
    create_direct_access_recording(actor: @admin, role: :admin, parent_recording: @root)
    folder = Folder.create!(workspace: workspace, name: "Press center", summary: "Press", position: 0)
    @folder = create_child_recording(recordable: folder, parent_recording: @root)
    page = Page.create!(folder: folder, title: "Kit page", summary: "Page", position: 0)
    @page = create_child_recording(recordable: page, parent_recording: @folder)
    other = Page.create!(folder: folder, title: "Other page", summary: "Page", position: 1)
    @other_page = create_child_recording(recordable: other, parent_recording: @folder)
    @actor_grant = grant(@actor, :edit, @root)
  end

  teardown do
    Current.actor = nil
    Folder.clear_accessible_roles! if Folder.instance_variable_defined?(:@accessible_role_set)
  end

  test "roles_for warms the request cache so later role_for and authorized? skip SQL" do
    ActiveRecord::Base.cache do
      roles = RecordingStudioAccessible.roles_for(actor: @actor, recordings: [@page, @other_page])
      assert_equal :edit, roles[@page]
      assert_equal :edit, roles[@other_page]

      follow = uncached_sql_count do
        assert_equal :edit, role_for(@page)
        assert RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :view)
        refute RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :admin)
        assert_equal :edit, role_for(@other_page)
      end
      assert_equal 0, follow
    end
  end

  test "roles_for caches a nil role and later checks stay denied without SQL" do
    ActiveRecord::Base.cache do
      roles = RecordingStudioAccessible.roles_for(actor: @stranger, recordings: [@page, @other_page])
      assert_nil roles[@page]
      assert_nil roles[@other_page]

      follow = uncached_sql_count do
        assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
        refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
        assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @other_page)
      end
      assert_equal 0, follow
    end
  end

  test "repeated role_for and authorized? on the same recording hit the cache" do
    ActiveRecord::Base.cache do
      assert_equal :edit, role_for(@page)
      assert RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :view)

      follow = uncached_sql_count do
        assert_equal :edit, role_for(@page)
        assert RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :edit)
        refute RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :admin)
      end
      assert_equal 0, follow
    end
  end

  test "repeated denied checks on the same recording hit the cache" do
    ActiveRecord::Base.cache do
      assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)

      follow = uncached_sql_count do
        assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
        refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
      end
      assert_equal 0, follow
    end
  end

  test "a grant mid-request is visible on the next check" do
    ActiveRecord::Base.cache do
      assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      grant(@stranger, :view, @folder)
      assert_equal :view, RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      assert RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
    end
  end

  test "a revoke mid-request denies the next check" do
    ActiveRecord::Base.cache do
      assert_equal :edit, role_for(@page)
      revoke!(@root, @actor_grant)
      assert_nil role_for(@page)
      refute RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :view)
    end
  end

  test "a role downgrade and upgrade mid-request change the next check" do
    ActiveRecord::Base.cache do
      assert_equal :edit, role_for(@page)
      assert RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :edit)

      downgraded = RecordingStudioAccessible.update_access(
        recording: @root, access_recording: @actor_grant, role: :view, manager_actor: @admin
      )
      assert downgraded.success?, downgraded.error
      assert_equal :view, role_for(@page)
      refute RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :edit)

      upgraded = RecordingStudioAccessible.update_access(
        recording: @root, access_recording: @actor_grant, role: :admin, manager_actor: @admin
      )
      assert upgraded.success?, upgraded.error
      assert_equal :admin, role_for(@page)
      assert RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :admin)
    end
  end

  test "trashing a grant mid-request denies the next check" do
    grant_recording = grant(@stranger, :view, @folder)
    ActiveRecord::Base.cache do
      assert_equal :view, RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      grant_recording.update_column(:trashed_at, Time.current)
      assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
    end
  end

  test "revoking a manager grant mid-request denies the dependent actor" do
    manager = grant(@admin, :admin, @folder)
    RecordingStudioAccessible.grant_access(
      recording: @folder, actor: @stranger, role: :view, manager_actor: @admin, depends_on: manager
    )

    ActiveRecord::Base.cache do
      assert_equal :view, RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      revoke!(@folder, manager)
      assert_nil RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
    end
  end

  test "around_service still runs on a cache hit and can override the cached grant" do
    calls = 0
    ActiveRecord::Base.cache do
      assert_equal :edit, role_for(@page)

      with_around_hook(->(_service, _block) { calls += 1; AuthorizationServiceSuccess.nil_role }) do
        assert_nil role_for(@page)
        refute RecordingStudioAccessible.authorized?(actor: @actor, recording: @page, role: :view)
      end
    end

    assert_equal 2, calls
    assert_equal :edit, role_for(@page)
  end

  test "custom roles, closed custom roles, and exact-role checks match with the cache on" do
    Folder.accessible_roles :view, :download, :edit, :admin
    grant(@stranger, :download, @folder)

    ActiveRecord::Base.cache do
      assert_equal :download, RecordingStudioAccessible.role_for(actor: @stranger, recording: @folder)
      assert RecordingStudioAccessible.authorized?(actor: @stranger, recording: @folder, role: :download)
      assert RecordingStudioAccessible.authorized?(actor: @stranger, recording: @folder, role: :view)
      refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @folder, role: :edit)
      refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @root, role: :download)
      assert RecordingStudioAccessible.authorized_for_role?(actor: @stranger, recording: @folder, role: :download)
      refute RecordingStudioAccessible.authorized_for_role?(actor: @stranger, recording: @folder, role: :edit)
      assert RecordingStudioAccessible.authorized_for_any_role?(
        actor: @stranger, recording: @folder, roles: %i[download edit]
      )
      assert RecordingStudioAccessible.authorized_for_any_role?(
        actor: @stranger, recording: @page, roles: [:download]
      )
      assert_equal :download, RecordingStudioAccessible.role_for(actor: @stranger, recording: @page)
      assert RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :view)
      refute RecordingStudioAccessible.authorized?(actor: @stranger, recording: @page, role: :download)
    end
  end

  test "mismatched parent and root objects do not share a cached role" do
    away = create_root_recording(Workspace.create!(name: "Grant cache away #{SecureRandom.hex(4)}"))
    create_direct_access_recording(actor: @admin, role: :admin, parent_recording: away)
    grant(@actor, :admin, away)

    saved = RecordingStudio::Recording.find(@page.id)
    moved = RecordingStudio::Recording.find(@page.id)
    moved.parent_recording_id = away.id
    moved.root_recording_id = away.id

    ActiveRecord::Base.cache do
      assert_equal :edit, role_for(saved)
      assert_equal :admin, role_for(moved)
      assert_equal :edit, role_for(saved)
      refute RecordingStudioAccessible.authorized?(actor: @actor, recording: saved, role: :admin)
      assert RecordingStudioAccessible.authorized?(actor: @actor, recording: moved, role: :admin)
    end
  end

  private

  def role_for(recording)
    RecordingStudioAccessible.role_for(actor: @actor, recording: recording)
  end

  def grant(actor, role, recording)
    result = RecordingStudioAccessible.grant_access(
      recording: recording, actor: actor, role: role, manager_actor: @admin
    )
    assert result.success?, result.error
    result.value
  end

  def revoke!(recording, access_recording)
    result = RecordingStudioAccessible.revoke_access(
      recording: recording, access_recording: access_recording, manager_actor: @admin
    )
    assert result.success?, result.error
  end

  def with_around_hook(hook)
    hooks = RecordingStudioAccessible.configuration.hooks
    hooks.around_service(&hook)
    yield
  ensure
    hooks&.clear(:around_service)
  end

  def uncached_sql_count
    count = 0
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if payload[:cached]
      next if payload[:name] == "SCHEMA" || payload[:name] == "TRANSACTION"

      count += 1
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    count
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end

module AuthorizationServiceSuccess
  module_function

  def nil_role
    RecordingStudioAccessible::Services::BaseService::Result.new(success: true, value: nil)
  end
end
