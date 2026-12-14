# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  MainAppStub = Struct.new(:workspace_url_value, :root_url_value, keyword_init: true) do
    def polymorphic_url(recordable)
      raise ActionController::UrlGenerationError, "missing route" unless recordable == :workspace

      workspace_url_value
    end

    def root_url
      root_url_value
    end
  end

  ControllerStub = Struct.new(:main_app, keyword_init: true)

  def setup
    @configuration = RecordingStudioAccessible::Configuration.new
  end

  def test_removed_core_conflict_setting_is_not_a_configuration_attribute
    refute_respond_to @configuration, :warn_on_core_conflict
  end

  def test_access_management_copy_defaults_to_nil
    assert_nil @configuration.access_management_copy
    assert_nil @configuration.resolve_access_management_copy(recording: :recording, controller: :controller)
  end

  def test_before_access_grant_defaults_to_nil
    assert_nil @configuration.before_access_grant
  end

  def test_access_actor_eligible_defaults_to_true_for_any_actor
    assert_respond_to @configuration.access_actor_eligible, :call
    assert_equal true, @configuration.access_actor_eligible.call(Object.new)
    assert_equal true, @configuration.access_actor_eligible.call(nil)
  end

  def test_access_management_copy_callable_receives_recording_and_controller
    seen = nil
    @configuration.access_management_copy = lambda do |recording:, controller:|
      seen = [recording, controller]
      { scope: "featured_in.teams" }
    end

    assert_equal({ scope: "featured_in.teams" },
                 @configuration.resolve_access_management_copy(recording: :recording, controller: :controller))
    assert_equal %i[recording controller], seen
  end

  def test_access_management_copy_raise_returns_nil
    @configuration.access_management_copy = ->(**) { raise "boom" }

    assert_nil @configuration.resolve_access_management_copy(recording: :recording, controller: :controller)
  end

  def test_layout_defaults_to_nil_and_rejects_invalid_values
    assert_nil @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = "admin"
    assert_equal "admin", @configuration.layout

    callable = ->(controller:) { controller }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout

    assert_raises(ArgumentError) { @configuration.layout = "  " }
    assert_equal callable, @configuration.layout
    assert_raises(ArgumentError) { @configuration.layout = ->(c) { c } }
    assert_equal callable, @configuration.layout

    @configuration.layout = ->(controller:) { controller.nil? ? :nope : 1 }
    assert_raises(ArgumentError) do
      RecordingStudio::Layout.resolve(@configuration.layout, controller: Object.new)
    end
  end

  def test_controllers_do_not_hardcode_a_recording_studio_layout
    assert_empty RecordingStudio::Layout.hardcoded_layout_paths(RecordingStudioAccessible::Engine.root)
  end

  def test_action_audiences_defaults_empty
    assert_predicate @configuration.action_audiences, :empty?
    assert_equal({}, @configuration.action_audiences.to_h)
  end

  def test_action_audiences_assignment_keeps_granted
    @configuration.action_audiences[:"presskits.kit_download"] = {
      allowed: %i[public],
      default: :public,
      granted_roles: %i[view]
    }

    allowed = @configuration.action_audiences[:"presskits.kit_download"].fetch(:allowed)
    assert_includes allowed, :public
    assert_includes allowed, :granted
  end

  def test_merge_updates_known_attributes
    @configuration.merge!(action_audiences: {
                            "presskits.kit_download": { allowed: [:public], default: :public }
                          })

    allowed = @configuration.action_audiences[:"presskits.kit_download"].fetch(:allowed)
    assert_includes allowed, :public
    assert_includes allowed, :granted
  end

  def test_merge_ignores_removed_core_conflict_setting
    @configuration.merge!(warn_on_core_conflict: false)

    refute_respond_to @configuration, :warn_on_core_conflict
  end

  def test_merge_updates_callable_avatar_resolver
    avatar_resolver = ->(actor) { { name: actor.to_s } }

    @configuration.merge!(avatar_resolver: avatar_resolver)

    assert_equal({ name: "custom_actor" }, @configuration.avatar_for(:custom_actor))
  end

  def test_merge_ignores_non_callable_avatar_resolver
    @configuration.merge!(avatar_resolver: "ignored")

    assert_nil @configuration.avatar_for(:custom_actor)
  end

  def test_merge_ignores_unknown_keys
    @configuration.merge!(unknown_key: "ignored")

    refute_respond_to @configuration, :unknown_key
  end

  def test_shared_item_resolver_defaults_to_nil
    assert_nil @configuration.shared_item_resolver
  end

  def test_merge_updates_callable_shared_item_resolver
    resolver = ->(recording) { { title: recording.to_s, url: "/items" } }

    @configuration.merge!(shared_item_resolver: resolver)

    assert_equal resolver, @configuration.shared_item_resolver
  end

  def test_merge_ignores_non_callable_shared_item_resolver
    @configuration.merge!(shared_item_resolver: "ignored")

    assert_nil @configuration.shared_item_resolver
  end

  def test_to_h_reports_registered_hook_counts
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.after_service { nil }

    result = @configuration.to_h

    assert_equal 1, result.fetch(:hooks_registered).fetch(:before_initialize)
    assert_equal 1, result.fetch(:hooks_registered).fetch(:after_service)
  end

  def test_missing_actor_resolution_factory_methods
    found = RecordingStudioAccessible::MissingActorResolution.found(actor: :actor, notice: "found")
    created = RecordingStudioAccessible::MissingActorResolution.created(actor: :actor, notice: "created")
    invited = RecordingStudioAccessible::MissingActorResolution.invited(notice: "invited")
    unresolved = RecordingStudioAccessible::MissingActorResolution.unresolved(notice: "pending")
    unresolved_without_notice = RecordingStudioAccessible::MissingActorResolution.unresolved
    invalid = RecordingStudioAccessible::MissingActorResolution.invalid(error: "invalid")
    redirect = RecordingStudioAccessible::MissingActorResolution.redirect(
      location: "/people/new",
      notice: "notice",
      alert: "alert",
      status: :requires_resolution
    )

    assert_equal :found, found.status
    assert_equal :actor, found.actor
    assert_equal "found", found.notice
    assert_equal :created, created.status
    assert_equal :actor, created.actor
    assert_equal "created", created.notice
    assert_equal :invited, invited.status
    assert_equal "invited", invited.notice
    assert_equal :unresolved, unresolved.status
    assert_nil unresolved.actor
    assert_nil unresolved.error
    assert_equal "pending", unresolved.notice
    assert_equal :unresolved, unresolved_without_notice.status
    assert_nil unresolved_without_notice.notice
    assert_equal :invalid, invalid.status
    assert_equal "invalid", invalid.error
    assert_equal :requires_resolution, redirect.status
    assert_equal "/people/new", redirect.location
    assert_equal "notice", redirect.notice
    assert_equal "alert", redirect.alert
  end

  def test_listed_actor_types_default_to_access_actor_types
    assert_nil @configuration.access_management_listed_actor_types

    @configuration.access_actor_types = %w[User Workspace]

    assert_equal %w[User Workspace], @configuration.access_management_listed_actor_types
  end

  def test_listed_actor_types_can_narrow_without_changing_grant_allowlist
    @configuration.access_actor_types = %w[User Workspace]
    @configuration.access_management_listed_actor_types = ["User"]

    assert_equal %w[User], @configuration.access_management_listed_actor_types
    assert_equal %w[User Workspace], @configuration.access_actor_types
    assert @configuration.listed_access_management_actor?(actor_named("User", id: 1))
    refute @configuration.listed_access_management_actor?(actor_named("Workspace", id: 2))
    assert @configuration.allowed_access_actor_type?(actor_named("Workspace", id: 2))
  end

  def test_listed_actor_types_normalize_like_access_actor_types
    actor_class = Class.new do
      def self.base_class
        self
      end
    end
    actor_class.define_singleton_method(:name) { "Workspace" }

    @configuration.access_management_listed_actor_types = ["User", actor_class, "", nil]

    assert_equal %w[User Workspace], @configuration.access_management_listed_actor_types
  end

  def test_blank_listed_actor_types_show_every_existing_actor
    @configuration.access_actor_types = nil

    assert @configuration.listed_access_management_actor?(actor_named("User", id: 1))
    refute @configuration.listed_access_management_actor?(nil)
  end

  def test_access_actor_types_normalizes_strings_and_classes
    actor_class = Class.new do
      def self.base_class
        self
      end
    end
    actor_class.define_singleton_method(:name) { "Workspace" }

    @configuration.access_actor_types = ["User", actor_class, "", nil]

    assert_equal %w[User Workspace], @configuration.access_actor_types
  end

  def test_grantable_actors_require_a_configured_scope
    message = RecordingStudioAccessible::Copy.t("errors.actor_scope_required")

    error = assert_raises(RecordingStudioAccessible::ConfigurationError) do
      @configuration.grantable_actors_for(controller: :controller)
    end
    assert_equal message, error.message

    error = assert_raises(RecordingStudioAccessible::ConfigurationError) do
      @configuration.grantable_actor_types_for
    end
    assert_equal message, error.message
  end

  def test_grantable_actor_types_for_reads_a_relation_klass
    klass = Class.new do
      def self.name
        "GrantablePerson"
      end
    end
    relation = Struct.new(:klass).new(klass)
    @configuration.access_management_actor_scope = ->(_controller) { relation }

    assert_equal ["GrantablePerson"], @configuration.grantable_actor_types_for
  end

  def test_access_actor_types_uses_polymorphic_name_when_available
    actor_class = Class.new do
      def self.base_class
        self
      end

      def self.polymorphic_name
        "AccountMember"
      end
    end

    @configuration.access_actor_types = [actor_class]

    assert_equal ["AccountMember"], @configuration.access_actor_types
  end

  def test_nil_empty_and_blank_access_actor_types_reject_new_grants
    user = actor_named("User", id: 1)

    [nil, [], ["", nil]].each do |types|
      @configuration.access_actor_types = types

      refute @configuration.allowed_access_actor_type?(user)
    end
  end

  def test_allowed_access_actor_type_checks_normalized_actor_type_when_configured
    user = actor_named("User", id: 1)

    @configuration.access_actor_types = ["Workspace"]

    refute @configuration.allowed_access_actor_type?(user)

    @configuration.access_actor_types = ["User"]

    assert @configuration.allowed_access_actor_type?(user)
  end

  def test_all_does_not_allow_every_actor_type
    user = actor_named("User", id: 1)

    [:all, "all", "*", true].each do |types|
      @configuration.access_actor_types = types

      refute_equal :all, @configuration.access_actor_types
      refute_respond_to @configuration, :all_access_actor_types_allowed?
      refute @configuration.allowed_access_actor_type?(user)
    end
  end

  def test_nil_and_unpersisted_actors_are_rejected
    @configuration.access_actor_types = ["User"]
    unpersisted_actor = actor_named("User", id: 1)
    unpersisted_actor.define_singleton_method(:persisted?) { false }

    refute @configuration.allowed_access_actor_type?(nil)
    refute @configuration.allowed_access_actor_type?(actor_named("User", id: nil))
    refute @configuration.allowed_access_actor_type?(unpersisted_actor)
  end

  def test_default_authorize_actor_through_only_allows_same_actor_identity
    actor_class = Class.new do
      def self.base_class
        self
      end
    end
    actor_class.define_singleton_method(:name) { "User" }

    actor = actor_class.new
    actor.define_singleton_method(:id) { 1 }
    same_actor = actor_class.new
    same_actor.define_singleton_method(:id) { 1 }
    other_actor = actor_class.new
    other_actor.define_singleton_method(:id) { 2 }

    assert @configuration.authorize_actor_through?(actor: actor, through: same_actor)
    refute @configuration.authorize_actor_through?(actor: actor, through: other_actor)
  end

  def test_configured_authorize_actor_through_receives_context
    calls = []
    @configuration.authorize_actor_through = lambda do |actor:, through:, recording:, role:, controller:, **extra|
      calls << [actor, through, recording, role, controller, extra]
      true
    end

    assert @configuration.authorize_actor_through?(
      actor: :actor,
      through: :through,
      recording: :recording,
      role: :edit,
      controller: :controller,
      extra: :value
    )
    assert_equal [[:actor, :through, :recording, :edit, :controller, { extra: :value }]], calls
  end

  def test_authorize_actor_through_fails_closed_when_hook_raises
    @configuration.authorize_actor_through = ->(**) { raise "boom" }

    refute @configuration.authorize_actor_through?(actor: :actor, through: :through)
  end

  def test_access_management_configuration_is_customizable
    actor_scope = ->(_controller) { [:custom_actor] }
    current_actor_resolver = ->(controller:) { [controller, :current_actor] }
    actor_label = ->(actor) { "Label: #{actor}" }
    actor_email_resolver = ->(controller:, email:) { [controller, email] }
    notifier_calls = []
    missing_actor_handler = lambda do |controller:, email:, recording:, role:, manager_actor:|
      {
        status: :requires_resolution,
        location: "/users/new?email=#{email}",
        alert: [controller, recording, role, manager_actor].join(":")
      }
    end
    access_granted_notifier = lambda do |controller:, recording:, actor:, role:, manager_actor:|
      notifier_calls << [controller, recording, actor, role, manager_actor]
    end
    authorizer = ->(controller:, recording:) { controller == :controller && recording == :recording }
    mounted_page_authorizer = lambda do |controller:, actor:, recording:|
      controller == :controller && actor == :actor && recording == :recording
    end

    @configuration.access_management_actor_scope = actor_scope
    @configuration.access_management_current_actor_resolver = current_actor_resolver
    @configuration.access_management_actor_label = actor_label
    @configuration.access_management_actor_email_resolver = actor_email_resolver
    @configuration.access_management_missing_actor_handler = missing_actor_handler
    @configuration.access_management_access_granted_notifier = access_granted_notifier
    @configuration.access_management_authorizer = authorizer
    @configuration.mounted_page_authorizer = mounted_page_authorizer

    assert_equal [:custom_actor], @configuration.grantable_actors_for(controller: :controller)
    assert_equal [], @configuration.grantable_actor_types_for(controller: :controller)
    assert_equal %i[controller current_actor], @configuration.current_actor_for(controller: :controller)
    assert_equal "Label: custom_actor", @configuration.actor_label_for(:custom_actor)
    assert_equal [:controller, "person@example.com"],
                 @configuration.resolve_actor_for_email(controller: :controller, email: "person@example.com")
    missing_actor_resolution = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "person@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_instance_of RecordingStudioAccessible::MissingActorResolution, missing_actor_resolution
    assert_equal :requires_resolution, missing_actor_resolution.status
    assert_equal "/users/new?email=person@example.com", missing_actor_resolution.location
    assert_equal "controller:recording:view:manager", missing_actor_resolution.alert
    @configuration.notify_access_granted(
      controller: :controller,
      recording: :recording,
      actor: :actor,
      role: :view,
      manager_actor: :manager
    )

    assert_equal [%i[controller recording actor view manager]], notifier_calls
    assert @configuration.authorize_access_management?(controller: :controller, recording: :recording)
    assert @configuration.authorize_mounted_page?(controller: :controller, actor: :actor, recording: :recording)
  end

  def test_avatar_resolver_defaults_to_nil
    assert_nil @configuration.avatar_for(:actor)
  end

  def test_avatar_resolver_normalizes_flatpack_avatar_data
    @configuration.avatar_resolver = lambda do |actor|
      {
        name: "Label: #{actor}",
        image_url: "https://example.com/avatar.png",
        alt: "Avatar for #{actor}",
        status: :online,
        ignored: "ignored"
      }
    end

    assert_equal(
      {
        name: "Label: custom_actor",
        alt: "Avatar for custom_actor",
        src: "https://example.com/avatar.png",
        status: :online
      },
      @configuration.avatar_for(:custom_actor)
    )
  end

  def test_avatar_resolver_drops_unsafe_urls
    @configuration.avatar_resolver = lambda do |_actor|
      {
        name: "Unsafe",
        image_url: "data:text/html,<script>alert(1)</script>",
        href: "javascript:alert(1)"
      }
    end

    assert_equal({ name: "Unsafe" }, @configuration.avatar_for(:custom_actor))
  end

  def test_avatar_resolver_drops_invalid_urls_and_protocol_relative_urls
    @configuration.avatar_resolver = lambda do |_actor|
      {
        name: "Invalid",
        image_url: "http://[invalid",
        href: "//example.com/people/1"
      }
    end

    assert_equal({ name: "Invalid" }, @configuration.avatar_for(:custom_actor))
  end

  def test_avatar_resolver_keeps_safe_image_and_relative_href_urls
    @configuration.avatar_resolver = lambda do |_actor|
      {
        name: "Safe",
        image_url: "https://cdn.example.com/avatar.png",
        href: "/people/1"
      }
    end

    assert_equal(
      { name: "Safe", src: "https://cdn.example.com/avatar.png", href: "/people/1" },
      @configuration.avatar_for(:custom_actor)
    )
  end

  def test_avatar_resolver_ignores_blank_hashes
    @configuration.avatar_resolver = ->(_actor) { { name: "", image_url: nil } }

    assert_nil @configuration.avatar_for(:custom_actor)
  end

  def test_missing_actor_resolution_normalizes_actor_return_values
    user = Object.new
    @configuration.access_management_missing_actor_handler = lambda do |**|
      user
    end

    missing_actor_resolution = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "person@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :found, missing_actor_resolution.status
    assert_same user, missing_actor_resolution.actor
  end

  def test_default_missing_actor_handler_returns_invalid_resolution
    missing_actor_resolution = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "missing@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :unresolved, missing_actor_resolution.status
    assert_nil missing_actor_resolution.error
  end

  def test_default_missing_actor_handler_reports_blank_email_as_required
    missing_actor_resolution = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "  ",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :invalid, missing_actor_resolution.status
    assert_equal "User is required", missing_actor_resolution.error
  end

  def test_missing_actor_resolution_normalizes_hash_statuses
    @configuration.access_management_missing_actor_handler = lambda do |**|
      { status: :invited, notice: "Invitation sent" }
    end

    invited = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "person@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :invited, invited.status
    assert_equal "Invitation sent", invited.notice

    @configuration.access_management_missing_actor_handler = lambda do |**|
      { status: :unresolved }
    end

    unresolved = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "person@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :unresolved, unresolved.status
    assert_nil unresolved.actor
    assert_nil unresolved.error

    @configuration.access_management_missing_actor_handler = lambda do |**|
      { status: :requires_resolution }
    end

    invalid = @configuration.resolve_missing_actor(
      controller: :controller,
      email: "person@example.com",
      recording: :recording,
      role: :view,
      manager_actor: :manager
    )

    assert_equal :invalid, invalid.status
    assert_equal "User with email person@example.com was not found", invalid.error
  end

  def test_default_actor_label_prefers_full_name_then_name_then_email
    full_name_actor = Struct.new(:first_name, :last_name, :name, :email, :id)
                            .new(" Ada ", " Lovelace ", "Other", "ada@example.com", 1)
    first_only_actor = Struct.new(:first_name, :last_name, :name, :email, :id)
                             .new(" Ada ", "  ", "Other", "ada@example.com", 2)
    last_only_actor = Struct.new(:first_name, :last_name, :name, :email, :id)
                            .new("  ", " Lovelace ", "Other", "ada@example.com", 3)
    blank_parts_actor = Struct.new(:first_name, :last_name, :name, :email, :id)
                              .new("  ", nil, " Ada ", "ada@example.com", 4)
    name_actor = Struct.new(:name, :email, :id).new(" Ada ", "ada@example.com", 5)
    email_actor = Struct.new(:email, :id).new(" person@example.com ", 6)
    fallback_class = Class.new do
      attr_reader :id

      def self.name
        "AccountMember"
      end

      def initialize(id)
        @id = id
      end
    end
    fallback_actor = fallback_class.new(7)

    assert_equal "Ada Lovelace", @configuration.actor_label_for(full_name_actor)
    assert_equal "Ada", @configuration.actor_label_for(first_only_actor)
    assert_equal "Lovelace", @configuration.actor_label_for(last_only_actor)
    assert_equal "Ada", @configuration.actor_label_for(blank_parts_actor)
    assert_equal "Ada", @configuration.actor_label_for(name_actor)
    assert_equal "person@example.com", @configuration.actor_label_for(email_actor)
    assert_equal "AccountMember #7", @configuration.actor_label_for(fallback_actor)
  end

  def test_default_actor_label_uses_recording_studio_user_profile_full_name
    actor = Struct.new(:email, :id).new("ada@example.com", 9)
    profile = Struct.new(:first_name, :last_name).new(" Ada ", " Lovelace ")

    with_recording_studio_user_profile(profile) do
      assert_equal "Ada Lovelace", @configuration.actor_label_for(actor)
    end
  end

  def test_default_actor_label_uses_one_profile_name_part_when_the_other_is_blank
    actor = Struct.new(:email, :id).new("ada@example.com", 9)
    first_only = Struct.new(:first_name, :last_name).new(" Ada ", "  ")
    last_only = Struct.new(:first_name, :last_name).new(nil, " Lovelace ")

    with_recording_studio_user_profile(first_only) do
      assert_equal "Ada", @configuration.actor_label_for(actor)
    end
    with_recording_studio_user_profile(last_only) do
      assert_equal "Lovelace", @configuration.actor_label_for(actor)
    end
  end

  def test_default_actor_label_skips_blank_profile_names
    actor = Struct.new(:email, :id).new(" ada@example.com ", 9)
    profile = Struct.new(:first_name, :last_name).new("  ", nil)

    with_recording_studio_user_profile(profile) do
      assert_equal "ada@example.com", @configuration.actor_label_for(actor)
    end
  end

  def test_default_actor_label_does_not_raise_when_readers_fail
    actor = Object.new
    actor.define_singleton_method(:first_name) { raise "boom" }
    actor.define_singleton_method(:last_name) { raise "boom" }
    actor.define_singleton_method(:name) { "Ada" }
    actor.define_singleton_method(:id) { 1 }

    assert_equal "Ada", @configuration.actor_label_for(actor)
  end

  def test_default_actor_avatar_prefers_actor_image
    actor = Struct.new(:image, :id).new("/photos/ada.png", 1)

    assert_equal "/photos/ada.png", @configuration.actor_avatar_src_for(actor)
  end

  def test_default_actor_avatar_is_nil_when_the_actor_has_no_image
    actor = Struct.new(:email, :id).new("ada@example.com", 1)

    assert_nil @configuration.actor_avatar_src_for(actor)
  end

  def test_default_actor_avatar_uses_users_profile_image_recording
    actor = Struct.new(:email, :id).new("ada@example.com", 9)

    with_recording_studio_user_profile_image("/photos/profile.png") do
      assert_equal "/photos/profile.png", @configuration.actor_avatar_src_for(actor)
    end
  end

  def test_host_actor_avatar_callable_wins
    actor = Struct.new(:image, :id).new("/photos/ada.png", 1)
    @configuration.access_management_actor_avatar = ->(_actor) { "/host.png" }

    assert_equal "/host.png", @configuration.actor_avatar_src_for(actor)
  end

  def test_default_actor_avatar_does_not_raise_when_readers_fail
    actor = Object.new
    actor.define_singleton_method(:avatar) { raise "boom" }
    actor.define_singleton_method(:image) { raise "boom" }
    actor.define_singleton_method(:id) { 1 }

    assert_nil @configuration.actor_avatar_src_for(actor)
  end

  def test_default_access_granted_notifier_sends_mail_when_actor_has_email
    actor = Struct.new(:email).new("person@example.com")
    mail = Object.new
    delivered = false
    captured = nil
    mail.define_singleton_method(:deliver_now) { delivered = true }
    parameterized = Object.new
    parameterized.define_singleton_method(:access_granted) { mail }

    RecordingStudioAccessible::AccessGrantedMailer.stub(:with, lambda { |**params|
      captured = params
      parameterized
    }) do
      @configuration.notify_access_granted(controller: :controller, recording: :recording, actor: actor, role: :view,
                                           manager_actor: :manager)
    end

    assert delivered
    assert_equal :recording, captured.fetch(:recording)
    assert_equal "You were given access", captured.fetch(:subject)
  end

  def test_default_authorizers_delegate_to_module_authorization
    RecordingStudioAccessible.stub(:admin_root, nil) do
      RecordingStudioAccessible.stub(:authorized?, true) do
        assert @configuration.authorize_access_management?(recording: :recording, actor: :actor)
        refute @configuration.authorize_mounted_page?(controller: :controller, recording: :recording, actor: :actor)
      end
    end
  end

  def test_default_mounted_page_authorizer_denies_a_nil_actor
    @configuration.access_management_current_actor_resolver = ->(**) {}

    refute @configuration.authorize_mounted_page?(controller: :controller, actor: nil, recording: :recording)
  end

  def test_default_mounted_page_authorizer_allows_admin_on_the_admin_root
    root = Object.new
    RecordingStudioAccessible.stub(:admin_root, root) do
      RecordingStudioAccessible.stub(:authorized?, lambda { |actor:, recording:, role:|
        actor == :actor && recording.equal?(root) && role == :admin
      }) do
        assert @configuration.authorize_mounted_page?(controller: :controller, actor: :actor, recording: :workspace)
        refute @configuration.authorize_mounted_page?(controller: :controller, actor: :other, recording: :workspace)
      end
    end
  end

  def test_default_current_actor_uses_public_hook
    seen_controller = nil
    @configuration.access_management_current_actor_resolver = lambda { |controller:|
      seen_controller = controller
      :hook_actor
    }

    assert_equal :hook_actor, @configuration.current_actor_for(controller: :controller)
    assert_equal :controller, seen_controller
  end

  def test_default_current_actor_does_not_call_current_user
    Current.actor = nil if defined?(Current) && Current.respond_to?(:actor=)

    [false, true].each do |make_private|
      controller_class = Class.new do
        def current_user
          :controller_user
        end
      end
      controller_class.send(:private, :current_user) if make_private

      assert_nil @configuration.current_actor_for(controller: controller_class.new)
    end
  ensure
    Current.actor = nil if defined?(Current) && Current.respond_to?(:actor=)
  end

  def test_default_access_granted_url_uses_recordable_route_when_available
    controller = ControllerStub.new(
      main_app: MainAppStub.new(
        workspace_url_value: "http://example.com/workspaces/1",
        root_url_value: "http://example.com/"
      )
    )
    recording = Struct.new(:recordable, :root_recording).new(:workspace, nil)

    access_url = @configuration.send(
      :default_access_management_access_granted_url_resolver,
      controller: controller,
      recording: recording,
      actor: :actor,
      role: :view,
      manager_actor: :manager
    )

    assert_equal "http://example.com/workspaces/1", access_url
  end

  def test_default_access_granted_url_falls_back_to_root_url_when_recordable_route_is_missing
    controller = ControllerStub.new(
      main_app: MainAppStub.new(
        workspace_url_value: "http://example.com/workspaces/1",
        root_url_value: "http://example.com/"
      )
    )
    recording = Struct.new(:recordable, :root_recording).new(:missing_route, nil)

    access_url = @configuration.send(
      :default_access_management_access_granted_url_resolver,
      controller: controller,
      recording: recording,
      actor: :actor,
      role: :view,
      manager_actor: :manager
    )

    assert_equal "http://example.com/", access_url
  end

  def test_default_access_granted_url_tries_root_recording_recordable
    controller = ControllerStub.new(
      main_app: MainAppStub.new(
        workspace_url_value: "http://example.com/workspaces/root",
        root_url_value: "http://example.com/"
      )
    )
    root_recording = Struct.new(:recordable).new(:workspace)
    recording = Struct.new(:recordable, :root_recording).new(:missing_route, root_recording)

    access_url = @configuration.send(
      :default_access_management_access_granted_url_resolver,
      controller: controller,
      recording: recording,
      actor: :actor,
      role: :view,
      manager_actor: :manager
    )

    assert_equal "http://example.com/workspaces/root", access_url
  end

  def test_default_access_granted_subject_uses_recording_label_when_available
    recording = Struct.new(:recordable).new(:workspace)

    RecordingStudio::Labels.stub(:title_for, "Workspace Alpha") do
      assert_equal(
        "You were given access to Workspace Alpha",
        @configuration.access_granted_subject_for(
          controller: :controller,
          recording: recording,
          actor: :actor,
          role: :view,
          manager_actor: :manager
        )
      )
    end
  end

  def test_deliver_notification_uses_available_delivery_method
    delivered_now = false
    mail = Class.new do
      define_method(:deliver_now) { delivered_now = true }
    end.new

    @configuration.send(:deliver_notification, mail)

    assert delivered_now

    delivered_later = false
    later_mail = Class.new do
      define_method(:deliver_later) { delivered_later = true }
    end.new

    @configuration.send(:deliver_notification, later_mail)

    assert delivered_later
  end

  def test_access_management_authorizer_exceptions_fail_closed
    @configuration.access_management_authorizer = ->(**) { raise "boom" }

    refute @configuration.authorize_access_management?(recording: :recording, actor: :actor)
  end

  def test_mounted_page_authorizer_exceptions_fail_closed
    @configuration.mounted_page_authorizer = ->(**) { raise "boom" }

    refute @configuration.authorize_mounted_page?(controller: :controller, actor: :actor, recording: :recording)
  end

  def test_invitation_delivery_is_true_when_the_notifier_returns_a_truthy_handoff
    @configuration.access_invitation_notifier = ->(**) { :sent }

    assert_equal true, deliver_invitation
  end

  def test_invitation_delivery_is_true_when_the_notifier_result_succeeds
    @configuration.access_invitation_notifier = lambda { |**|
      RecordingStudioAccessible::Services::BaseService::Result.new(success: true, value: :sent)
    }

    assert_equal true, deliver_invitation
  end

  def test_invitation_delivery_is_false_when_the_notifier_returns_false
    @configuration.access_invitation_notifier = ->(**) { false }

    assert_equal false, deliver_invitation
  end

  def test_invitation_delivery_is_false_when_the_notifier_result_fails
    @configuration.access_invitation_notifier = lambda { |**|
      RecordingStudioAccessible::Services::BaseService::Result.new(success: false, error: "mailbox rejected")
    }

    assert_equal false, deliver_invitation
  end

  def test_invitation_delivery_is_false_when_the_notifier_raises
    @configuration.access_invitation_notifier = ->(**) { raise "smtp down" }

    assert_equal false, deliver_invitation
  end

  def test_default_invitation_notifier_fails_when_the_acceptance_url_is_blank
    @configuration.access_invitation_url_resolver = ->(**) { "" }

    assert_equal false, deliver_invitation
  end

  private

  def with_recording_studio_user_profile(profile, &)
    with_recording_studio_user_singleton(:profile_for, ->(_actor) { profile }, &)
  end

  def with_recording_studio_user_profile_image(recording, &)
    with_recording_studio_user_singleton(:profile_image_recording_for, ->(_actor) { recording }, &)
  end

  def with_recording_studio_user_singleton(method_name, implementation)
    created = !defined?(::RecordingStudioUser)
    original = nil
    Object.const_set(:RecordingStudioUser, Module.new) if created
    original = RecordingStudioUser.method(method_name) if RecordingStudioUser.respond_to?(method_name)
    RecordingStudioUser.define_singleton_method(method_name, &implementation)
    yield
  ensure
    if created && defined?(::RecordingStudioUser)
      Object.send(:remove_const, :RecordingStudioUser)
    elsif original
      RecordingStudioUser.define_singleton_method(method_name, original)
    end
  end

  def deliver_invitation
    @configuration.deliver_access_invitation(
      controller: nil,
      recording: nil,
      email: "person@example.com",
      role: "view",
      manager_actor: nil,
      raw_token: "a" * 32
    )
  end

  def actor_named(name, id:)
    actor_class = Struct.new(:id) do
      def self.base_class
        self
      end
    end
    actor_class.define_singleton_method(:name) { name }
    actor_class.new(id)
  end
end
