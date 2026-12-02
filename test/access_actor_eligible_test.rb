# frozen_string_literal: true

require "test_helper"

class AccessActorEligibleTest < Minitest::Test
  def setup
    @previous = RecordingStudioAccessible.configuration.access_actor_eligible
  end

  def teardown
    RecordingStudioAccessible.configuration.access_actor_eligible = @previous
  end

  def test_default_reader_returns_true
    actor = Object.new

    assert_equal true, RecordingStudioAccessible.access_actor_eligible?(actor)
    assert_equal true, RecordingStudioAccessible.access_actor_eligible?(nil)
  end

  def test_only_an_explicit_true_is_eligible
    actor = Object.new
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(given) { given.equal?(actor) }

    assert_equal true, RecordingStudioAccessible.access_actor_eligible?(actor)
    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(Object.new)
  end

  def test_false_nil_and_other_returns_are_ineligible
    actor = :actor
    [false, nil, 0, "", "yes", :yes, actor].each do |returned|
      RecordingStudioAccessible.configuration.access_actor_eligible = ->(_actor) { returned }

      assert_equal false, RecordingStudioAccessible.access_actor_eligible?(actor), "return #{returned.inspect}"
    end
  end

  def test_a_raised_error_is_ineligible
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(_actor) { raise "boom" }

    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(:actor)
  end

  def test_a_raised_error_is_logged_without_actor_pii
    actor = Struct.new(:id, :email).new(7, "person@example.com")
    messages = []
    logger = Object.new
    logger.define_singleton_method(:warn) { |message| messages << message }
    RecordingStudioAccessible.configuration.access_actor_eligible = lambda do |_actor|
      raise "eligibility down person@example.com token-secret"
    end

    Rails.stub(:logger, logger) do
      assert_equal false, RecordingStudioAccessible.access_actor_eligible?(actor)
    end

    assert_equal 1, messages.size
    assert_includes messages.first, "RuntimeError"
    assert_includes messages.first, "#{actor.class.name} id=7"
    refute_includes messages.first, "eligibility down"
    refute_includes messages.first, "person@example.com"
    refute_includes messages.first, "token-secret"
  end

  def test_a_false_return_is_not_logged
    messages = []
    logger = Object.new
    logger.define_singleton_method(:warn) { |message| messages << message }
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(_actor) { false }

    Rails.stub(:logger, logger) do
      assert_equal false, RecordingStudioAccessible.access_actor_eligible?(:actor)
    end

    assert_empty messages
  end

  def test_a_missing_or_non_callable_hook_is_ineligible
    RecordingStudioAccessible.configuration.access_actor_eligible = nil
    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(:actor)

    RecordingStudioAccessible.configuration.access_actor_eligible = "always"
    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(:actor)
  end
end
