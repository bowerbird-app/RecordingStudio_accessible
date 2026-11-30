# frozen_string_literal: true

require "test_helper"

class CompatibilityTest < Minitest::Test
  def test_missing_constant_paths_skip_constants_that_are_already_defined
    singleton = RecordingStudioAccessible::Compatibility.singleton_class
    original_method = singleton.instance_method(:constant_defined_path?)
    singleton.send(:define_method, :constant_defined_path?) { |path| path == "RecordingStudio::Access" }

    assert_equal [
      "recording_studio_accessible/extracted/recording_studio/access_request",
      "recording_studio_accessible/extracted/recording_studio/access_constraint",
      "recording_studio_accessible/extracted/recording_studio/access_rule"
    ], RecordingStudioAccessible::Compatibility.missing_constant_paths
  ensure
    singleton.send(:define_method, :constant_defined_path?, original_method)
  end

  def test_missing_constant_paths_load_in_dependency_order
    singleton = RecordingStudioAccessible::Compatibility.singleton_class
    original_method = singleton.instance_method(:constant_defined_path?)
    singleton.send(:define_method, :constant_defined_path?) { |_path| false }

    expected = [
      "recording_studio_accessible/extracted/recording_studio/access",
      "recording_studio_accessible/extracted/recording_studio/access_request",
      "recording_studio_accessible/extracted/recording_studio/access_constraint",
      "recording_studio_accessible/extracted/recording_studio/access_rule"
    ]

    assert_equal expected, RecordingStudioAccessible::Compatibility.missing_constant_paths
  ensure
    singleton.send(:define_method, :constant_defined_path?, original_method)
  end

  def test_ensure_recordable_types_registered
    registered = []

    singleton = RecordingStudioAccessible::Compatibility.singleton_class
    original_method = singleton.instance_method(:constant_defined_path?)
    singleton.send(:define_method, :constant_defined_path?) { |_path| true }

    RecordingStudio.stub(:register_recordable_type, ->(name) { registered << name }) do
      RecordingStudioAccessible::Compatibility.ensure_recordable_types_registered!
    end

    assert_includes registered, "RecordingStudio::Access"
    assert_includes registered, "RecordingStudio::AccessRequest"
    assert_includes registered, "RecordingStudio::AccessConstraint"
    assert_includes registered, "RecordingStudio::AccessRule"
  ensure
    singleton.send(:define_method, :constant_defined_path?, original_method)
  end

  def test_ensure_creation_guards_includes_each_guard
    classes = {}
    %w[Access AccessRequest AccessConstraint AccessRule Recording].each do |name|
      classes[name] = Class.new do
        def self.validate(callback, **options)
          validations << [callback, options]
        end

        def self.after_update(*) = nil

        def self.after_destroy(*) = nil

        def self.validations
          @validations ||= []
        end
      end
    end

    RecordingStudio.stub(:const_defined?, lambda { |name, inherit = true|
      classes.key?(name.to_s) || Object.const_defined?(name, inherit)
    }) do
      RecordingStudio.stub(:const_get, lambda { |name, inherit = true|
        classes.fetch(name.to_s) { Object.const_get(name, inherit) }
      }) do
        RecordingStudioAccessible::Compatibility.ensure_creation_guards!
      end
    end

    assert_includes classes["Access"].included_modules, RecordingStudioAccessible::AccessCreationGuard
    assert_includes classes["Access"].validations, [:prevent_unsupported_direct_creation, { on: :create }]
    assert_includes classes["AccessRequest"].included_modules, RecordingStudioAccessible::AccessRequestCreationGuard
    assert_includes classes["AccessConstraint"].included_modules, RecordingStudioAccessible::AudienceCreationGuard
    assert_includes classes["AccessRule"].included_modules, RecordingStudioAccessible::AudienceCreationGuard
    assert_includes classes["Recording"].included_modules, RecordingStudioAccessible::AccessRecordingCreationGuard
    assert_includes classes["Recording"].included_modules,
                    RecordingStudioAccessible::AccessRequestRecordingCreationGuard
    assert_includes classes["Recording"].included_modules, RecordingStudioAccessible::AudienceRecordingCreationGuard
    assert_includes classes["Recording"].included_modules, RecordingStudioAccessible::AccessRecordingDependentLifecycle
    assert_includes classes["Recording"].validations, [:prevent_unsupported_access_recording_creation, { on: :create }]
  end

  def test_ensure_access_recordable_declaration_ignores_class_without_recordable_api
    access_class = Class.new

    RecordingStudio.stub(:const_defined?, lambda { |name, inherit = true|
      name.to_s == "Access" || Object.const_defined?(name, inherit)
    }) do
      RecordingStudio.stub(:const_get, lambda { |name, inherit = true|
        name.to_s == "Access" ? access_class : Object.const_get(name, inherit)
      }) do
        RecordingStudioAccessible::Compatibility.ensure_access_recordable_declaration!
      end
    end
  end

  def test_access_parent_allowed_delegates_to_recording_studio_parent_allowed
    recording = Object.new
    calls = []

    RecordingStudio.stub(:parent_allowed?, lambda { |child_type:, parent_recording:|
      calls << [child_type, parent_recording]
      true
    }) do
      assert RecordingStudioAccessible::Compatibility.access_parent_allowed?(recording)
    end

    assert_equal [[RecordingStudioAccessible::Compatibility::ACCESS_RECORDABLE_TYPE, recording]], calls
  end

  def test_access_parent_allowed_returns_false_when_parent_rejected
    recording = Object.new

    RecordingStudio.stub(:parent_allowed?, false) do
      refute RecordingStudioAccessible::Compatibility.access_parent_allowed?(recording)
    end
  end

  def test_access_parent_allowed_returns_false_when_declarations_are_invalid
    recording = Object.new

    RecordingStudio.stub(:parent_allowed?, ->(**) { raise RecordingStudio::InvalidRecordableDeclaration, "boom" }) do
      refute RecordingStudioAccessible::Compatibility.access_parent_allowed?(recording)
    end
  end

  def test_access_parent_allowed_returns_false_for_blank_recording
    refute RecordingStudioAccessible::Compatibility.access_parent_allowed?(nil)
  end

  def test_access_management_allowed_rejects_shared_roots
    recording = Object.new

    RecordingStudioAccessible::SharedRootAccess.stub(:target?, true) do
      refute RecordingStudioAccessible::Compatibility.access_management_allowed?(recording)
    end
  end

  def test_access_management_allowed_delegates_to_access_parent_allowed_for_non_shared_roots
    recording = Object.new

    RecordingStudioAccessible::SharedRootAccess.stub(:target?, false) do
      RecordingStudioAccessible::Compatibility.stub(:access_parent_allowed?, true) do
        assert RecordingStudioAccessible::Compatibility.access_management_allowed?(recording)
      end
    end
  end

  def test_register_access_capability_registers_when_no_compatible_core_capability_exists
    registered = []

    RecordingStudio.stub(:registered_capabilities, {}) do
      RecordingStudio.stub(:register_capability, ->(*args, **kwargs) { registered << [args, kwargs] }) do
        RecordingStudioAccessible::Compatibility.register_access_capability!
      end
    end

    assert_equal [[[:accessible], {
      source: "recording_studio_accessible",
      child_recordables: ["RecordingStudio::Access", "RecordingStudio::AccessRequest"]
    }]], registered
  end

  def test_register_access_capability_skips_compatible_core_capability
    registered = []
    capabilities = {
      accessible: {
        source: "recording_studio_core",
        child_recordables: ["RecordingStudio::Access"]
      }
    }

    RecordingStudio.stub(:registered_capabilities, capabilities) do
      RecordingStudio.stub(:register_capability, ->(*args, **kwargs) { registered << [args, kwargs] }) do
        RecordingStudioAccessible::Compatibility.register_access_capability!
      end
    end

    assert_empty registered
  end

  def test_register_action_audiences_capability_registers_constraint_and_rule
    registered = []

    RecordingStudio.stub(:register_capability, ->(*args, **kwargs) { registered << [args, kwargs] }) do
      RecordingStudioAccessible::Compatibility.register_action_audiences_capability!
    end

    assert_equal(
      [[
        [:action_audiences],
        {
          source: "recording_studio_accessible",
          child_recordables: ["RecordingStudio::AccessConstraint", "RecordingStudio::AccessRule"]
        }
      ]],
      registered
    )
  end
end
