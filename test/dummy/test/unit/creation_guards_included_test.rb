# frozen_string_literal: true

require "test_helper"

class CreationGuardsIncludedTest < Minitest::Test
  CREATION_GUARDS = [
    ["RecordingStudio::Access", RecordingStudioAccessible::AccessCreationGuard],
    ["RecordingStudio::AccessRequest", RecordingStudioAccessible::AccessRequestCreationGuard],
    ["RecordingStudio::AccessConstraint", RecordingStudioAccessible::AudienceCreationGuard],
    ["RecordingStudio::AccessRule", RecordingStudioAccessible::AudienceCreationGuard],
    ["RecordingStudio::Recording", RecordingStudioAccessible::AccessRecordingCreationGuard],
    ["RecordingStudio::Recording", RecordingStudioAccessible::AccessRequestRecordingCreationGuard],
    ["RecordingStudio::Recording", RecordingStudioAccessible::AudienceRecordingCreationGuard],
    ["RecordingStudio::Recording", RecordingStudioAccessible::AccessRecordingDependentLifecycle]
  ].freeze

  def test_each_creation_guard_is_included_before_writes
    assert_equal 8, CREATION_GUARDS.length

    CREATION_GUARDS.each do |class_name, guard|
      model = Object.const_get(class_name)

      assert_includes model.included_modules, guard, "#{guard.name} missing from #{class_name}"
    end

    recording_guards = CREATION_GUARDS.filter_map do |class_name, guard|
      guard if class_name == "RecordingStudio::Recording"
    end
    recording_guards.each do |guard|
      assert_includes RecordingStudio::Recording.included_modules, guard
    end
  end
end
