# frozen_string_literal: true

require "test_helper"

module RecordingStudioAccessible
  module Services
    class RecordingAccessServicesTest < Minitest::Test
      Recording = Struct.new(:id, :parent_recording_id, :recordable_type, :root_id, keyword_init: true) do
        attr_reader :locked

        def lock! = @locked = true
      end
      Actor = Struct.new(:id) do
        def self.base_class = self
      end

      def setup
        @original_configuration = RecordingStudioAccessible.instance_variable_get(:@configuration)
        RecordingStudioAccessible.instance_variable_set(:@configuration, RecordingStudioAccessible::Configuration.new)
        RecordingStudioAccessible.configuration.access_management_current_actor_resolver = ->(controller:) { controller }
        RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
        RecordingStudioAccessible.configuration.access_actor_types = [Actor]
      end

      def teardown
        RecordingStudioAccessible.instance_variable_set(:@configuration, @original_configuration)
      end

      def test_grant_access_validates_required_inputs
        actor = Actor.new(1)

        assert_equal "Recording is required",
                     GrantRecordingAccess.call(recording: nil, actor: actor, role: :view).error
        assert_equal "Actor is required",
                     GrantRecordingAccess.call(recording: Recording.new(id: 1), actor: nil, role: :view).error
      end

      def test_grant_access_validates_authorization_access_type_and_role
        recording = Recording.new(id: 1)
        actor = Actor.new(1)

        RecordingStudioAccessible::AccessManagementPolicy.stub(:allowed?, false) do
          assert_equal "Not authorized to manage access",
                       GrantRecordingAccess.call(recording: recording, actor: actor, role: :view).error
        end

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, false) do
          assert_equal "Direct access is not enabled for this recording",
                       GrantRecordingAccess.call(recording: recording, actor: actor, role: :view).error
        end

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
          RecordingStudioAccessible.configuration.access_actor_types = [String]
          assert_equal "Actor type is not allowed for access",
                       GrantRecordingAccess.call(recording: recording, actor: actor, role: :view).error
          RecordingStudioAccessible.configuration.access_actor_types = [Actor]

          assert_equal "Role is invalid",
                       GrantRecordingAccess.call(recording: recording, actor: actor, role: :owner).error
        end
      end

      def test_self_delegated_skips_manage_access_and_refuses_without_a_held_role
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        manager = Actor.new(2)

        RecordingStudioAccessible::AccessManagementPolicy.stub(:allowed?, false) do
          RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
            RecordingStudioAccessible::RoleCeiling.stub(:held_role, "") do
              result = GrantRecordingAccess.call(
                recording: recording,
                actor: actor,
                role: :view,
                manager_actor: manager,
                authorization: :self_delegated
              )

              assert_equal "You need access here before you can share it.", result.error
            end
          end
        end
      end

      def test_self_delegated_refuses_a_role_above_the_held_role
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        manager = Actor.new(2)
        depends_on = Recording.new(id: 9)
        own_grants = Object.new
        own_grants.define_singleton_method(:exists?) { |**| true }

        RecordingStudioAccessible::AccessManagementPolicy.stub(:allowed?, false) do
          RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
            RecordingStudioAccessible::RoleCeiling.stub(:held_role, "view") do
              RecordingStudioAccessible::RoleCeiling.stub(:allowed?, false) do
                RecordingStudioAccessible::DirectAccessQuery.stub(:access_recordings_for_actor, own_grants) do
                  service = GrantRecordingAccess.new(
                    recording: recording,
                    actor: actor,
                    role: :edit,
                    manager_actor: manager,
                    depends_on: depends_on,
                    authorization: :self_delegated
                  )
                  service.stub(:existing_access_recordings, []) do
                    result = service.send(:perform)

                    assert_equal "You can only grant a role you already hold.", result.error
                  end
                end
              end
            end
          end
        end
      end

      def test_self_delegated_requires_the_managers_own_depends_on
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        manager = Actor.new(2)

        RecordingStudioAccessible::AccessManagementPolicy.stub(:allowed?, false) do
          RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
            RecordingStudioAccessible::RoleCeiling.stub(:held_role, "edit") do
              service = GrantRecordingAccess.new(
                recording: recording,
                actor: actor,
                role: :view,
                manager_actor: manager,
                authorization: :self_delegated
              )
              service.stub(:existing_access_recordings, []) do
                assert_equal "Manager access grant is missing or inactive",
                             service.send(:perform).error
              end
            end
          end
        end
      end

      def test_grant_access_does_not_accept_a_self_delegated_bypass
        recording = Recording.new(id: 1)
        actor = Actor.new(1)

        RecordingStudioAccessible::AccessManagementPolicy.stub(:allowed?, false) do
          assert_equal "Not authorized to manage access",
                       GrantRecordingAccess.call(recording: recording, actor: actor, role: :view).error
        end
      end

      def test_grant_access_creates_new_access_recording
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        root = RootRecorder.new(:created_recording)
        service = GrantRecordingAccess.new(recording: recording, actor: actor, role: :edit, manager_actor: :manager)

        RecordingStudio.stub(:root_recording_or_self, root) do
          assert_equal :created_recording, service.send(:create_access_recording)
        end

        assert_equal [[RecordingStudio::Access, :manager, recording, actor, "edit", nil]], root.record_calls
      end

      def test_grant_access_updates_existing_access_recording_and_deduplicates_extras
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        existing = Recording.new(id: 2, parent_recording_id: 1, recordable_type: "RecordingStudio::Access")
        duplicate = Recording.new(id: 3, parent_recording_id: 1, recordable_type: "RecordingStudio::Access")
        root = RootRecorder.new(:revised_recording)
        service = GrantRecordingAccess.new(recording: recording, actor: actor, role: :admin, manager_actor: :manager)

        service.stub(:destroy_access_recording!, ->(access_recording, manager_actor:) { access_recording.root_id = manager_actor }) do
          RecordingStudio.stub(:root_recording_or_self, root) do
            assert_equal :revised_recording,
                         service.send(:update_existing_access_recording, existing, [existing, duplicate])
          end
        end

        assert_equal :manager, duplicate.root_id
        assert_equal [[existing, :manager, "admin", nil]], root.revise_calls
      end

      def test_grant_perform_returns_success_for_valid_request
        service = GrantRecordingAccess.new(recording: Recording.new(id: 1), actor: Actor.new(1), role: :view,
                                           manager_actor: :manager)

        service.stub(:validate_request, true) do
          service.stub(:ensure_current_impersonator_accessor!, nil) do
            service.stub(:upsert_access_recording!, :access_recording) do
              result = service.send(:perform)

              assert result.success?
              assert_equal :access_recording, result.value
            end
          end
        end
      end

      def test_grant_perform_returns_failure_for_unexpected_errors
        service = GrantRecordingAccess.new(recording: Recording.new(id: 1), actor: Actor.new(1), role: :view,
                                           manager_actor: :manager)

        service.stub(:validate_request, true) do
          service.stub(:ensure_current_impersonator_accessor!, nil) do
            service.stub(:upsert_access_recording!, -> { raise "boom" }) do
              result = service.send(:perform)

              assert result.failure?
              assert_equal "Something went wrong. Try again.", result.error
              refute_equal "boom", result.error
            end
          end
        end
      end

      def test_grant_perform_lets_grant_refused_propagate
        service = GrantRecordingAccess.new(recording: Recording.new(id: 1), actor: Actor.new(1), role: :view,
                                           manager_actor: :manager)
        refused = RecordingStudioAccessible::GrantRefused.new("You've filled every seat.")

        service.stub(:validate_request, true) do
          service.stub(:ensure_current_impersonator_accessor!, nil) do
            service.stub(:upsert_access_recording!, -> { raise refused }) do
              error = assert_raises(RecordingStudioAccessible::GrantRefused) { service.send(:perform) }

              assert_equal refused, error
            end
          end
        end
      end

      def test_grant_upsert_creates_or_updates_inside_transaction
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        service = GrantRecordingAccess.new(recording: recording, actor: actor, role: :view, manager_actor: :manager)

        service.stub(:existing_access_recordings, []) do
          service.stub(:create_access_recording, :created) do
            assert_equal :created, service.send(:upsert_access_recording!)
          end
        end

        existing = Recording.new(id: 2)
        service.stub(:existing_access_recordings, [existing]) do
          service.stub(:update_existing_access_recording, :updated) do
            assert_equal :updated, service.send(:upsert_access_recording!)
          end
        end

        assert recording.locked
      end

      def test_grant_access_rejects_invalid_dependent_manager
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        manager = Recording.new(id: 9)
        service = GrantRecordingAccess.new(
          recording: recording, actor: actor, role: :edit, manager_actor: :manager, depends_on: manager
        )

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
          service.stub(:existing_access_recordings, []) do
            RecordingStudioAccessible::RoleCeiling.stub(:allowed?, true) do
              RecordingStudioAccessible::DependentAccess.stub(
                :grant_error,
                RecordingStudioAccessible::DependentAccess::NOT_ACCESS_SAME_ROOT_MESSAGE
              ) do
                result = service.send(:perform)

                assert result.failure?
                assert_equal RecordingStudioAccessible::DependentAccess::NOT_ACCESS_SAME_ROOT_MESSAGE, result.error
              end
            end
          end
        end
      end

      def test_grant_access_assigns_depends_on_when_creating
        recording = Recording.new(id: 1)
        actor = Actor.new(1)
        manager = Recording.new(id: 9)
        root = RootRecorder.new(:created_recording)
        service = GrantRecordingAccess.new(
          recording: recording, actor: actor, role: :view, manager_actor: :manager, depends_on: manager
        )

        RecordingStudio.stub(:root_recording_or_self, root) do
          assert_equal :created_recording, service.send(:create_access_recording)
        end

        assert_equal [[RecordingStudio::Access, :manager, recording, actor, "view", 9]], root.record_calls
      end

      def test_update_access_validates_inputs
        recording = Recording.new(id: 1)

        assert_equal "Recording is required",
                     UpdateRecordingAccess.call(recording: nil, access_recording: Recording.new(id: 2), role: :view).error
        assert_equal "Access recording is required",
                     UpdateRecordingAccess.call(recording: recording, access_recording: nil, role: :view).error
      end

      def test_update_access_validates_access_recording_and_role
        recording = Recording.new(id: 1)
        access_recording = Recording.new(id: 2, parent_recording_id: 999, recordable_type: "RecordingStudio::Access")

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
          assert_equal "That person doesn't have direct access here, so there's nothing to change or remove.",
                       UpdateRecordingAccess.call(recording: recording, access_recording: access_recording, role: :view,
                                                  manager_actor: :manager).error
          service = UpdateRecordingAccess.new(recording: recording, access_recording: valid_access_recording(recording),
                                              role: :owner, manager_actor: :manager)
          service.stub(:valid_access_recording_for_parent?, true) do
            assert_equal "Role is invalid", service.send(:perform).error
          end
        end
      end

      def test_update_access_revises_valid_access_recording
        recording = Recording.new(id: 1)
        access_recording = access_recording_with_role(recording, "view")
        service = UpdateRecordingAccess.new(recording: recording, access_recording: access_recording, role: :admin,
                                            manager_actor: :manager)

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
          service.stub(:valid_access_recording_for_parent?, true) do
            RecordingStudioAccessible::RoleCeiling.stub(:allowed?, true) do
              service.stub(:upsert_access_recording!, :updated_recording) do
                result = service.send(:perform)

                assert result.success?
                assert_equal :updated_recording, result.value
              end
            end
          end
        end
      end

      def test_revoke_access_validates_inputs_and_invalid_recording
        recording = Recording.new(id: 1)

        assert_equal "Recording is required",
                     RevokeRecordingAccess.call(recording: nil, access_recording: Recording.new(id: 2)).error
        assert_equal "Access recording is required",
                     RevokeRecordingAccess.call(recording: recording, access_recording: nil).error
        assert_equal "That person doesn't have direct access here, so there's nothing to change or remove.",
                     RevokeRecordingAccess.call(recording: recording,
                                                access_recording: Recording.new(id: 2, parent_recording_id: 999,
                                                                                recordable_type: "RecordingStudio::Access"),
                                                manager_actor: :manager).error
      end

      def test_revoke_access_returns_last_admin_error_without_unexpected_copy
        recording = Recording.new(id: 1)
        access_recording = access_recording_with_role(recording, "admin")
        service = RevokeRecordingAccess.new(recording: recording, access_recording: access_recording,
                                            manager_actor: :manager)

        service.stub(:revocable_access_recording?, true) do
          RecordingStudioAccessible::RoleCeiling.stub(:allowed?, true) do
            RecordingStudioAccessible::LastAdminGuard.stub(:protect!, lambda { |**|
              raise RecordingStudioAccessible::LastAdminError
            }) do
              result = service.send(:perform)

              assert result.failure?
              assert_equal "Add another admin before removing the last one.", result.error
              assert_kind_of RecordingStudioAccessible::LastAdminError, result.errors.first
            end
          end
        end
      end

      def test_revoke_access_destroys_valid_access_recording
        recording = Recording.new(id: 1)
        access_recording = access_recording_with_role(recording, "view")
        service = RevokeRecordingAccess.new(recording: recording, access_recording: access_recording,
                                            manager_actor: :manager)

        service.stub(:revocable_access_recording?, true) do
          RecordingStudioAccessible::RoleCeiling.stub(:allowed?, true) do
            service.stub(:destroy_access_recording!, true) do
              result = service.send(:perform)

              assert result.success?
              assert_equal true, result.value
            end
          end
        end
      end

      def test_revoke_access_refuses_an_existing_role_above_the_manager
        recording = Recording.new(id: 1)
        access_recording = access_recording_with_role(recording, "admin")
        service = RevokeRecordingAccess.new(recording: recording, access_recording: access_recording,
                                            manager_actor: :manager)
        checked_roles = []

        service.stub(:revocable_access_recording?, true) do
          RecordingStudioAccessible::RoleCeiling.stub(:allowed?, lambda { |**kwargs|
            checked_roles << kwargs[:role]
            false
          }) do
            result = service.send(:perform)

            assert result.failure?
            assert_equal "You can only grant a role you already hold.", result.error
          end
        end

        assert_equal ["admin"], checked_roles
      end

      def test_update_access_refuses_when_the_existing_role_is_above_the_manager
        recording = Recording.new(id: 1)
        access_recording = access_recording_with_role(recording, "admin")
        service = UpdateRecordingAccess.new(recording: recording, access_recording: access_recording, role: :view,
                                            manager_actor: :manager)
        checked_roles = []

        RecordingStudioAccessible::Compatibility.stub(:access_management_allowed?, true) do
          service.stub(:valid_access_recording_for_parent?, true) do
            RecordingStudioAccessible::RoleCeiling.stub(:allowed?, lambda { |**kwargs|
              checked_roles << kwargs[:role].to_s
              kwargs[:role].to_s != "admin"
            }) do
              result = service.send(:perform)

              assert result.failure?
              assert_equal "You can only grant a role you already hold.", result.error
            end
          end
        end

        assert_equal ["admin"], checked_roles
      end

      private

      class RootRecorder
        AccessDouble = Struct.new(:actor, :role, :depends_on_recording_id)

        attr_reader :record_calls, :revise_calls

        def initialize(return_value)
          @return_value = return_value
          @record_calls = []
          @revise_calls = []
        end

        def record(recordable_class, actor:, parent_recording:)
          access = AccessDouble.new
          yield access
          @record_calls << [recordable_class, actor, parent_recording, access.actor, access.role,
                            access.depends_on_recording_id]
          @return_value
        end

        def revise(access_recording, actor:)
          access = AccessDouble.new
          yield access
          @revise_calls << [access_recording, actor, access.role, access.depends_on_recording_id]
          @return_value
        end
      end

      def valid_access_recording(recording)
        Recording.new(id: 2, parent_recording_id: recording.id, recordable_type: "RecordingStudio::Access",
                      root_id: recording.root_id)
      end

      def access_recording_with_role(recording, role)
        access_recording = valid_access_recording(recording)
        access = Struct.new(:role, :actor).new(role, nil)
        access_recording.define_singleton_method(:recordable) { access }
        access_recording
      end

    end
  end
end
