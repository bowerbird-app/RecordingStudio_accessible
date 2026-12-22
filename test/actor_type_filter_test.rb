# frozen_string_literal: true

require "test_helper"

class ActorTypeFilterTest < Minitest::Test
  ActorClass = Class.new do
    def self.base_class
      self
    end

    def self.name
      "Workspace"
    end
  end

  def test_nil_stays_unfiltered
    assert_nil RecordingStudioAccessible::ActorType.filter_names(nil)
  end

  def test_empty_list_stays_empty
    assert_equal [], RecordingStudioAccessible::ActorType.filter_names([])
  end

  def test_normalizes_string_symbol_class_and_array
    assert_equal ["User"], RecordingStudioAccessible::ActorType.filter_names("User")
    assert_equal ["User"], RecordingStudioAccessible::ActorType.filter_names(:User)
    assert_equal ["Workspace"], RecordingStudioAccessible::ActorType.filter_names(ActorClass)
    assert_equal %w[User Workspace], RecordingStudioAccessible::ActorType.filter_names(["User", :Workspace])
    assert_equal ["Workspace"], RecordingStudioAccessible::ActorType.filter_names([ActorClass])
  end
end
