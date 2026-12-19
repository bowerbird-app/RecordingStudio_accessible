# frozen_string_literal: true

require "test_helper"

class AuthorizationServiceTest < Minitest::Test
  def test_returns_false_for_allowed_check_without_actor
    result = RecordingStudioAccessible::AuthorizationService.call(actor: nil, recording: :recording, role: :view)

    assert result.success?
    refute result.value
  end

  def test_returns_nil_role_without_actor
    result = RecordingStudioAccessible::AuthorizationService.call(actor: nil, recording: :recording)

    assert result.success?
    assert_nil result.value
  end

  def test_returns_resolved_role_as_symbol
    resolver = resolver_returning("edit")

    RecordingStudio::Services::AccessResolver.stub(:new, resolver) do
      result = RecordingStudioAccessible::AuthorizationService.call(actor: :actor, recording: :recording)

      assert result.success?
      assert_equal :edit, result.value
    end
  end

  def test_resolved_role_runs_service_hooks_without_resolving_again
    seen = []
    hooks = RecordingStudioAccessible.configuration.hooks
    hooks.before_service { |service_class, args| seen << [:before, service_class, args] }
    hooks.after_service { |_service_class, result| seen << [:after, result.value] }
    hooks.around_service do |service, block|
      seen << [:around, service.class]
      next service.send(:success, nil) if service.instance_variable_get(:@recording) == :blocked

      block.call
    end

    RecordingStudio::Services::AccessResolver.stub(:new, ->(*) { flunk "resolver should not run" }) do
      RecordingStudioAccessible::AuthorizationService.send(:run_before_for_batch, actor: :actor, recording: :open)
      allowed = RecordingStudioAccessible::AuthorizationService.send(
        :deliver_resolved_role, actor: :actor, recording: :open, role: :edit
      )
      RecordingStudioAccessible::AuthorizationService.send(:run_before_for_batch, actor: :actor, recording: :blocked)
      blocked = RecordingStudioAccessible::AuthorizationService.send(
        :deliver_resolved_role, actor: :actor, recording: :blocked, role: :admin
      )

      assert_equal :edit, allowed
      assert_nil blocked
    end

    before_calls = seen.count { |entry| entry.first == :before }
    assert_equal 2, before_calls
    assert_includes seen, [:around, RecordingStudioAccessible::AuthorizationService]
    assert_includes seen, [:before, RecordingStudioAccessible::AuthorizationService, {}]
    assert_includes seen, %i[after edit]
    assert_includes seen, [:after, nil]
  ensure
    RecordingStudioAccessible.configuration.hooks.clear(:before_service)
    RecordingStudioAccessible.configuration.hooks.clear(:around_service)
    RecordingStudioAccessible.configuration.hooks.clear(:after_service)
  end

  def test_checks_role_requirement_against_resolved_role
    resolver = resolver_returning("edit")

    RecordingStudio::Services::AccessResolver.stub(:new, resolver) do
      assert RecordingStudioAccessible::AuthorizationService.call(actor: :actor, recording: :recording,
                                                                  role: :view).value
      refute RecordingStudioAccessible::AuthorizationService.call(actor: :actor, recording: :recording,
                                                                  role: :admin).value
    end
  end

  private

  def resolver_returning(role)
    lambda do |actor:, recording:|
      assert_equal :actor, actor
      assert_equal :recording, recording
      Object.new.tap do |resolver|
        resolver.define_singleton_method(:resolve_role) { role }
        resolver.define_singleton_method(:meets?) do |minimum|
          RecordingStudio::AccessRoles.satisfies?(role: role, minimum_role: minimum)
        end
        resolver.define_singleton_method(:resolved_grant) { [role.to_sym, [[Object.new, [role.to_s]]]] }
      end
    end
  end
end
