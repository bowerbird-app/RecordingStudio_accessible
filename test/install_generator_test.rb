# frozen_string_literal: true

require "test_helper"
require "fileutils"
require "tmpdir"
require "generators/recording_studio_accessible/install/install_generator"

class InstallGeneratorTest < Minitest::Test
  def with_temp_app(&)
    Dir.mktmpdir(&)
  end

  def build_generator(destination_root, options = {})
    RecordingStudioAccessible::Generators::InstallGenerator.new([], options, destination_root: destination_root)
  end

  def test_mount_engine_is_opt_in
    generator = build_generator("/tmp")
    routes = []

    generator.stub(:route, ->(value) { routes << value }) do
      generator.mount_engine
    end

    assert_empty routes
  end

  def test_mount_engine_uses_configured_mount_path_when_enabled
    generator = build_generator("/tmp", mount: true, mount_path: "/addons/access")
    routes = []

    generator.stub(:route, ->(value) { routes << value }) do
      generator.mount_engine
    end

    assert_equal ['mount RecordingStudioAccessible::Engine, at: "/addons/access"'], routes
  end

  def test_add_yaml_config_copies_template_when_accepted
    with_temp_app do |dir|
      generator = build_generator(dir)

      generator.stub(:yes?, true) do
        generator.add_yaml_config
      end

      assert File.exist?(File.join(dir, "config/recording_studio_accessible.yml"))
    end
  end

  def test_copy_mailer_templates_creates_templates_when_missing
    with_temp_app do |dir|
      generator = build_generator(dir)

      generator.copy_mailer_templates

      html_template = File.join(dir, "app/views/recording_studio_accessible/access_granted_mailer/access_granted.html.erb")
      text_template = File.join(dir, "app/views/recording_studio_accessible/access_granted_mailer/access_granted.text.erb")

      assert File.exist?(html_template)
      assert File.exist?(text_template)
      assert_includes File.read(text_template), 'accessible_t("mailers.granted.open_with_url"'
      source_html = File.expand_path(
        "../lib/generators/recording_studio_accessible/install/templates/access_granted.html.erb",
        __dir__
      )
      source_text = File.expand_path(
        "../lib/generators/recording_studio_accessible/install/templates/access_granted.text.erb",
        __dir__
      )
      assert_equal File.binread(source_html), File.binread(html_template)
      assert_equal File.binread(source_text), File.binread(text_template)
    end
  end

  def test_copy_initializer_configures_a_safe_actor_allowlist
    with_temp_app do |dir|
      generator = build_generator(dir)

      generator.copy_initializer

      initializer = File.read(File.join(dir, "config/initializers/recording_studio_accessible.rb"))
      assert_includes initializer, 'config.access_actor_types = ["User"]'
      assert_includes initializer, "config.access_management_listed_actor_types = [\"User\", \"Workspace\"]"
      refute_includes initializer, ":all"
      assert_includes initializer, "config.admin_root_resolver = lambda do |context:|"
      assert_includes initializer, "config.admin_root_resolver = -> { Current.admin_root_recording }"
      assert_includes initializer, "config.access_management_actor_scope = lambda do |_controller|"
      assert_includes initializer, "User.order(:email)"
      refute_includes initializer, "User.all"
      refute_includes initializer, "Leave blank/nil to preserve existing grant behavior"
    end
  end
end
