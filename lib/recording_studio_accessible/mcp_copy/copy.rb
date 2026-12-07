# frozen_string_literal: true

module RecordingStudioAccessible
  module McpCopy
    # Human copy for per-type access tools. No View, Edit, or Admin names.
    module Copy
      ID_DESCRIPTION = "%<label>s id."
      LIST = [
        "Lists the people who can use this %<name>s, including pending email invitations, so you can see them first.",
        "The %<name>s must already exist. Direct grants must be enabled on it.",
        "This call does not change a grant or an invitation.",
        "Inherited grants are changed on the source recording. A missing %<name>s is rejected. Returns grants."
      ].freeze
      GRANT = [
        "Writes a direct grant so one person can use this %<name>s.",
        "The %<name>s must already exist, and direct grants must be enabled.",
        "Pass actor_id from %<list_tool>s or the host's people lookup, or pass email to invite. Do not pass both.",
        "If that email already belongs to an account, the grant is written now.",
        "Otherwise an invitation is stored and sent.",
        "The role field is required.",
        "A second call for the same person revises the existing direct grant. It does not change an inherited grant.",
        "A role value this %<name>s does not accept is rejected. Returns the grant, or the pending invitation."
      ].freeze
      GRANT_WITHOUT_LIST =
        "Pass actor_id from the host's people lookup, or pass email to invite. Do not pass both."
      UPDATE = [
        "Changes the role field on a direct grant.",
        "The %<name>s must already exist, and direct grants must be enabled.",
        "Pass actor_id from %<list_tool>s and the role field.",
        "It does not change an inherited grant or a pending invitation.",
        "Changing the last person who can manage grants on this %<name>s is rejected.",
        "If the stored role already matches, the call succeeds and nothing changes. Returns the updated grant."
      ].freeze
      UPDATE_WITHOUT_LIST = "Pass actor_id of a person who has a direct grant here and the role field."
      REVOKE = [
        "Removes a direct grant so that person no longer has it on this %<name>s, or cancels an open invitation.",
        "The %<name>s must already exist, and direct grants must be enabled.",
        "Pass actor_id from %<list_tool>s, or pass email. Do not pass both.",
        "If that email belongs to an account, the direct grant here is removed.",
        "Any open invitation for that email is cancelled as well.",
        "If there is no account, an open invitation for that email is cancelled.",
        "It does not change an inherited grant.",
        "Removing the last person who can manage grants on this %<name>s is rejected.",
        "Returns revoked true. An email call also returns invitation_cancelled."
      ].freeze
      REVOKE_WITHOUT_LIST = "Pass actor_id of a person who has a direct grant here, or pass email. Do not pass both."

      module_function

      def title(action, label)
        {
          "list_access" => "List who can use this #{label}",
          "grant_access" => "Grant someone this #{label}",
          "update_access" => "Change a direct grant on this #{label}",
          "revoke_access" => "Remove a direct grant or an open invitation on this #{label}"
        }.fetch(action.to_s)
      end

      def description(action, label, list_tool:)
        fallback = {
          grant_access: GRANT_WITHOUT_LIST,
          update_access: UPDATE_WITHOUT_LIST,
          revoke_access: REVOKE_WITHOUT_LIST
        }
        descriptions.fetch(action.to_sym).map do |sentence|
          text = list_tool.nil? && sentence.include?("%<list_tool>s") ? fallback.fetch(action.to_sym) : sentence
          fill(text, label, list_tool)
        end.join(" ")
      end

      def fill(sentence, label, list_tool)
        filled = sentence.gsub("%<name>s", label.to_s.downcase)
        return filled if list_tool.nil?

        filled.gsub("%<list_tool>s", list_tool.to_s)
      end

      def descriptions
        { list_access: LIST, grant_access: GRANT, update_access: UPDATE, revoke_access: REVOKE }
      end

      def output(action)
        {
          "list_access" => "grants on this recording",
          "grant_access" => "the grant or the pending invitation",
          "update_access" => "the updated direct grant",
          "revoke_access" => "revoked true, and invitation_cancelled when email was used"
        }.fetch(action.to_s)
      end

      def type_description(label)
        "#{label} records. Call describe before you change who can use one."
      end
    end
  end
end
