# frozen_string_literal: true

require "test_helper"

class CompanionPinTest < Minitest::Test
  ROOT_PINS = {
    "recording_studio" => "7.17.0",
    "flat_pack" => "0.5.42",
    "recording_studio_trashable" => "1.3.4",
    "recording_studio_attachable" => "0.49.2",
    "recording_studio_user" => "0.59.0",
    "recording_studio_metrics" => "0.11.1",
    "recording_studio_cache" => "0.10.0",
    "recording_studio_admin" => "2.34.1",
    "recording_studio_orderable" => "0.12.4",
    "recording_studio_api" => "1.33.0",
    "recording_studio_icons" => "0.5.0",
    "recording_studio_logs" => "0.9.0",
    "recording_studio_moveable" => "6.1.1"
  }.freeze

  DUMMY_ONLY_PINS = {
    "recording_studio_api" => "1.33.0",
    "recording_studio_mcp" => "0.58.0",
    "recording_studio_oauth" => "0.30.0",
    "recording_studio_site_settings" => "0.7.1",
    "recording_studio_root_switchable" => "0.22.1",
    "recording_studio_notifications" => "0.32.2",
    "recording_studio_internationalization" => "0.3.1"
  }.freeze

  def test_root_lockfile_matches_companion_pins
    assert_pins lockfile, ROOT_PINS
  end

  def test_dummy_lockfile_matches_companion_pins
    assert_pins dummy_lockfile, ROOT_PINS.merge(DUMMY_ONLY_PINS)
  end

  private

  def assert_pins(path, pins)
    contents = File.read(path)

    pins.each do |name, version|
      assert_includes contents, "#{name} (#{version})", "#{path} should pin #{name} #{version}"
    end
  end

  def lockfile
    File.expand_path("../Gemfile.lock", __dir__)
  end

  def dummy_lockfile
    File.expand_path("../test/dummy/Gemfile.lock", __dir__)
  end
end
