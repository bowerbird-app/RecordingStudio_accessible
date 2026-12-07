# frozen_string_literal: true

require "test_helper"
require "recording_studio_accessible/mcp_copy"

class McpCopyTest < Minitest::Test
  def test_register_is_a_no_op_when_mcp_is_not_loaded
    refute defined?(RecordingStudioMcp)
    refute RecordingStudioAccessible::McpCopy.mcp_available?
    assert_empty RecordingStudioAccessible::McpCopy.tool_names
    assert_nil RecordingStudioAccessible::McpCopy.register!
    assert_predicate RecordingStudioAccessible::McpCopy.type_label("FeaturedIn::PressKit"), :present?
  end

  def test_grant_update_revoke_descriptions_name_the_list_tool_when_it_is_passed
    copy = RecordingStudioAccessible::McpCopy::Copy
    list_tool = "list_access_to_press_kit"

    grant = copy.description(:grant_access, "Press kit", list_tool: list_tool)
    update = copy.description(:update_access, "Press kit", list_tool: list_tool)
    revoke = copy.description(:revoke_access, "Press kit", list_tool: list_tool)

    assert_includes grant, "Pass actor_id from list_access_to_press_kit or the host's people lookup"
    assert_includes update, "Pass actor_id from list_access_to_press_kit and the role field."
    assert_includes copy.title(:revoke_access, "Press kit"), "open invitation"
    assert_includes revoke, "Pass actor_id from list_access_to_press_kit, or pass email. Do not pass both."
    assert_includes revoke, "Any open invitation for that email is cancelled as well."
    refute_includes revoke, "does not cancel"
    refute_match(/\bAccess\b/, grant)
    refute_match(/\bAccess\b/, update)
    refute_match(/\bAccess\b/, revoke)
  end

  def test_grant_update_revoke_descriptions_omit_a_tool_name_when_list_tool_is_nil
    copy = RecordingStudioAccessible::McpCopy::Copy

    grant = copy.description(:grant_access, "Press kit", list_tool: nil)
    update = copy.description(:update_access, "Press kit", list_tool: nil)
    revoke = copy.description(:revoke_access, "Press kit", list_tool: nil)

    assert_includes grant, "Pass actor_id from the host's people lookup, or pass email to invite. Do not pass both."
    assert_includes update, "Pass actor_id of a person who has a direct grant here and the role field."
    assert_includes revoke, "Pass actor_id of a person who has a direct grant here, or pass email. Do not pass both."
    refute_includes revoke, "does not cancel"
    refute_includes grant, "list_access"
    refute_includes update, "list_access"
    refute_includes revoke, "list_access"
    refute_match(/\bAccess\b/, grant)
    refute_match(/\bAccess\b/, update)
    refute_match(/\bAccess\b/, revoke)
  end

  def test_gemspec_does_not_depend_on_recording_studio_mcp
    gemspec = File.read(File.expand_path("../recording_studio_accessible.gemspec", __dir__))
    entry = File.read(File.expand_path("../lib/recording_studio_accessible.rb", __dir__))

    refute_match(/add_dependency\s+"recording_studio_mcp"/, gemspec)
    refute_includes entry, 'require "recording_studio_mcp"'
  end
end
