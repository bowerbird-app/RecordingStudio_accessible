# frozen_string_literal: true

require "test_helper"

class DirectAccessQueryTest < Minitest::Test
  Recording = Struct.new(:id)
  Actor = Struct.new(:id) do
    def self.base_class
      self
    end
  end

  class RelationSpy
    attr_reader :wheres, :joins_sql, :orders, :kept_calls

    def initialize
      @wheres = []
      @joins_sql = []
      @orders = []
      @kept_calls = 0
    end

    def kept
      @kept_calls += 1
      self
    end

    def where(*args)
      @wheres << args
      self
    end

    def joins(sql)
      @joins_sql << sql
      self
    end

    def order(ordering)
      @orders << ordering
      self
    end

    def includes(*)
      self
    end

    def preload(*)
      self
    end
  end

  def test_access_recordings_for_filters_to_active_access_children
    relation = RelationSpy.new

    RecordingStudio::Recording.stub(:unscoped, relation) do
      assert_same relation, RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(Recording.new(123))
    end

    assert_equal 1, relation.kept_calls
    assert_includes relation.wheres, [{ parent_recording_id: 123 }]
    assert_includes relation.wheres, [{ recordable_type: "RecordingStudio::Access" }]
    assert_empty relation.joins_sql
  end

  def test_access_recordings_for_filters_actor_types_in_sql
    relation = RelationSpy.new

    RecordingStudio::Recording.stub(:unscoped, relation) do
      assert_same relation,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(
                    Recording.new(123), actor_types: ["User"]
                  )
    end

    assert_equal [RecordingStudioAccessible::DirectAccessQuery::ACCESS_JOIN_SQL], relation.joins_sql
    assert_includes relation.wheres, [{ recording_studio_accesses: { actor_type: ["User"] } }]
  end

  def test_access_recordings_for_returns_none_when_actor_types_are_empty
    none_scope = Object.new

    RecordingStudio::Recording.stub(:unscoped, RelationSpy.new) do
      RecordingStudio::Recording.stub(:none, none_scope) do
        assert_same none_scope,
                    RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(
                      Recording.new(123), actor_types: []
                    )
      end
    end
  end

  def test_access_recordings_for_actor_returns_none_without_actor
    none_scope = Object.new

    RecordingStudio::Recording.stub(:none, none_scope) do
      assert_same none_scope,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor(recording: :recording,
                                                                                           actor: nil)
    end
  end

  def test_access_recordings_for_actor_joins_access_rows_and_orders_newest_first
    relation = RelationSpy.new
    actor = Actor.new(456)

    RecordingStudio::Recording.stub(:unscoped, relation) do
      assert_same relation,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor(recording: Recording.new(123),
                                                                                           actor: actor)
    end

    assert_equal [RecordingStudioAccessible::DirectAccessQuery::ACCESS_JOIN_SQL], relation.joins_sql
    assert_includes relation.wheres, [{ recording_studio_accesses: { actor_type: "DirectAccessQueryTest::Actor", actor_id: 456 } }]
    assert_equal [{ created_at: :desc, id: :desc }], relation.orders
  end

  def test_access_recordings_for_actor_in_returns_none_without_recording_ids
    none_scope = Object.new

    RecordingStudio::Recording.stub(:none, none_scope) do
      assert_same none_scope,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(recordings: [Recording.new(nil)],
                                                                                              actor: Actor.new(1))
    end
  end

  def test_access_recordings_for_actor_in_keeps_a_candidate_relation_as_a_subquery
    relation = RelationSpy.new
    candidates = Object.new
    def candidates.reselect(column)
      column
    end

    RecordingStudio::Recording.stub(:unscoped, relation) do
      assert_same relation,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(
                    recordings: candidates, actor: Actor.new(456)
                  )
    end

    assert_includes relation.wheres, [{ parent_recording_id: :id, recordable_type: "RecordingStudio::Access" }]
    assert_equal [RecordingStudioAccessible::DirectAccessQuery::ACCESS_JOIN_SQL], relation.joins_sql
  end

  def test_access_recordings_for_actor_in_filters_parent_ids
    relation = RelationSpy.new
    actor = Actor.new(456)

    RecordingStudio::Recording.stub(:unscoped, relation) do
      assert_same relation,
                  RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor_in(recordings: [Recording.new(1), Recording.new(2)],
                                                                                              actor: actor)
    end

    assert_includes relation.wheres, [{ parent_recording_id: [1, 2], recordable_type: "RecordingStudio::Access" }]
    assert_includes relation.wheres, [{ recording_studio_accesses: { actor_type: "DirectAccessQueryTest::Actor", actor_id: 456 } }]
  end

  def test_access_recordings_depending_on_returns_none_without_recording_id
    none_scope = Object.new

    RecordingStudio::Recording.stub(:none, none_scope) do
      assert_same none_scope, RecordingStudioAccessible::DirectAccessQuery.access_recordings_depending_on(nil)
    end
  end

  def test_access_recordings_depending_on_returns_none_when_the_column_is_unavailable
    none_scope = Object.new

    RecordingStudioAccessible::DependentAccess.stub(:column_available?, false) do
      RecordingStudio::Recording.stub(:none, none_scope) do
        assert_same none_scope, RecordingStudioAccessible::DirectAccessQuery.access_recordings_depending_on("manager-id")
      end
    end
  end

  def test_access_recordings_depending_on_filters_by_manager_recording_id
    relation = RelationSpy.new

    RecordingStudioAccessible::DependentAccess.stub(:column_available?, true) do
      RecordingStudio::Recording.stub(:unscoped, relation) do
        assert_same relation, RecordingStudioAccessible::DirectAccessQuery.access_recordings_depending_on("manager-id")
      end
    end

    assert_includes relation.wheres, [{ recordable_type: "RecordingStudio::Access" }]
    assert_includes relation.wheres, [{ recording_studio_accesses: { depends_on_recording_id: "manager-id" } }]
  end

  private

end
