# frozen_string_literal: true

require "test_helper"
require "cgi"

class RecordingAccessesHelperTest < Minitest::Test
  def setup
    FlatPack::Button::Dropdown::Component
    FlatPack::Button::DropdownItem::Component
    FlatPack::Button::Component
  end

  class ViewContext
    include ActionView::Helpers::TagHelper
    include ActionView::Helpers::UrlHelper
    include ActionView::Helpers::FormHelper
    include ActionView::Helpers::OutputSafetyHelper
    include RecordingStudioAccessible::Engine.routes.url_helpers
    include RecordingStudioAccessible::RecordingAccessesHelper

    attr_writer :params

    def render(component, &block)
      component_name = component.class.name.to_s

      return "<span>chip</span>".html_safe if component_name == "FlatPack::Chip::Component"
      return "<span>badge</span>".html_safe if component_name == "FlatPack::Badge::Component"

      if component_name == "FlatPack::Button::Dropdown::Component"
        block&.call(component)

        items_html = Array(component.menu).map do |item|
          slot = dropdown_menu_slot(item)
          text = ERB::Util.html_escape(slot.instance_variable_get(:@text).to_s)
          href = slot.instance_variable_get(:@href)
          system_arguments = slot.instance_variable_get(:@system_arguments).to_h

          if href.present?
            escaped_href = ERB::Util.html_escape(href.to_s)
            %(<a href="#{escaped_href}">#{text}</a>)
          else
            form = system_arguments[:form] || system_arguments["form"]
            type = system_arguments[:type] || system_arguments["type"] || "button"
            form_attribute = form ? %( form="#{ERB::Util.html_escape(form.to_s)}") : ""
            %(<button type="#{ERB::Util.html_escape(type.to_s)}"#{form_attribute}>#{text}</button>)
          end
        end.join

        return %(<div data-controller="flat-pack--button-dropdown">#{items_html}</div>).html_safe
      end

      if component_name == "FlatPack::Avatar::Component"
        src = ERB::Util.html_escape(component.instance_variable_get(:@src).to_s)
        icon = ERB::Util.html_escape(component.instance_variable_get(:@icon).to_s)
        return %(<span class="fp-avatar" data-src="#{src}" data-icon="#{icon}"></span>).html_safe
      end

      if component_name == "FlatPack::Button::Component" || component.instance_variable_defined?(:@text)
        text = component.instance_variable_get(:@text)
        return "<button>#{ERB::Util.html_escape(text)}</button>".html_safe
      end

      "<span>rendered</span>".html_safe
    end

    def default_url_options
      {}
    end

    def params
      @params ||= {}
    end

    def main_app
      self
    end

    def root_path
      "/"
    end

    def edit_recording_access_path(recording, access, options = {})
      append_query_string("/recordings/#{recording.to_param}/accesses/#{access}/edit", options)
    end

    def recording_access_path(recording, access, options = {})
      append_query_string("/recordings/#{recording.to_param}/accesses/#{access}", options)
    end

    def recording_accesses_path(recording, options = {})
      append_query_string("/recordings/#{recording.to_param}/accesses", options)
    end

    def new_recording_access_path(recording, options = {})
      append_query_string("/recordings/#{recording.to_param}/accesses/new", options)
    end

    private

    def dropdown_menu_slot(item)
      return item[:item] || item[:html] || item if item.is_a?(Hash)
      return item if item.is_a?(FlatPack::Button::DropdownItem::Component)

      item.instance_variables.each do |ivar|
        nested = item.instance_variable_get(ivar)
        return nested if nested.is_a?(FlatPack::Button::DropdownItem::Component)
      end
      item
    end

    def append_query_string(path, options)
      query = options.compact.map do |key, value|
        "#{CGI.escape(key.to_s)}=#{CGI.escape(value.to_s)}"
      end.join("&")

      query.empty? ? path : "#{path}?#{query}"
    end
  end

  class ViewContextWithoutRoot < ViewContext
    def main_app
      Object.new
    end
  end

  def test_access_person_leading_uses_the_actor_image
    actor = Struct.new(:image).new("/photos/ada.png")
    html = ViewContext.new.access_person_leading(actor: actor, actor_label: "Ada Lovelace")

    assert_includes html, 'data-src="/photos/ada.png"'
    refute_includes html, 'data-icon="user"'
  end

  def test_access_person_leading_uses_the_user_icon_when_the_actor_has_no_image
    actor = Struct.new(:email).new("ada@example.com")
    html = ViewContext.new.access_person_leading(actor: actor, actor_label: "Ada Lovelace")

    assert_includes html, 'data-icon="user"'
    assert_includes html, 'data-src=""'
  end

  def test_access_person_leading_uses_the_user_icon_for_invitations
    html = ViewContext.new.access_person_leading(
      kind: :invitation,
      email: "ada@example.com",
      actor: Struct.new(:image).new("/photos/ada.png")
    )

    assert_includes html, 'data-icon="user"'
    assert_includes html, 'data-src=""'
  end

  def test_access_person_title_uses_the_actor_label
    title = ViewContext.new.access_person_title(actor_label: "Ada Lovelace", email: "ada@example.com")

    assert_equal "Ada Lovelace", title
  end

  def test_access_person_title_uses_the_invitation_email
    title = ViewContext.new.access_person_title(kind: :invitation, email: "ada@example.com")

    assert_equal "ada@example.com", title
  end

  def test_access_person_subtitle_is_the_role_when_the_title_is_a_name
    subtitle = ViewContext.new.access_person_subtitle(
      {
        actor_label: "Ada Lovelace",
        email: "ada@example.com",
        direct_role: :admin
      }
    )

    assert_equal "Admin", subtitle
  end

  def test_access_person_subtitle_is_the_role_when_the_title_is_the_email
    subtitle = ViewContext.new.access_person_subtitle(
      {
        actor_label: "ada@example.com",
        email: "ada@example.com",
        direct_role: :admin
      }
    )

    assert_equal "Admin", subtitle
  end

  def test_access_person_subtitle_includes_pending_invitation_copy
    subtitle = ViewContext.new.access_person_subtitle(
      {
        kind: :invitation,
        email: "ada@example.com",
        role: :view,
        expired: true
      }
    )

    assert_includes subtitle, "View"
    refute_includes subtitle, "ada@example.com"
    assert_includes subtitle, "Pending invitation"
    assert_includes subtitle, ViewContext.new.accessible_t("manage.expired")
  end

  def test_people_with_access_rows_keeps_direct_grants_then_pending_invitations
    invitation = Struct.new(:id, :email, :role, :expired).new(9, "pat@example.com", :view, false)
    rows = ViewContext.new.people_with_access_rows(
      [ { id: 1, actor_label: "Ada Lovelace", direct_role: :admin } ],
      [ invitation ]
    )

    assert_equal [ :grant, :invitation ], rows.map { |row| row[:kind] }
    assert_equal "Ada Lovelace", rows.first[:actor_label]
    assert_equal "pat@example.com", rows.last[:email]
  end

  def test_access_person_subtitle_includes_inherited_source_and_actor_type
    subtitle = ViewContext.new.access_person_subtitle(
      {
        actor_label: "Ada Lovelace",
        email: "ada@example.com",
        source_role: :edit,
        source_label: "Integration Workspace",
        actor_type: "User"
      },
      include_actor_type: true
    )

    assert_equal "Edit · User · Integration Workspace", subtitle
  end

  def test_show_access_actor_type_column_returns_false_for_single_actor_type
    visible = ViewContext.new.show_access_actor_type_column?(
      [{ actor_type: "User" }, { actor_type: "User" }],
      [{ actor_type: "User" }]
    )

    refute visible
  end

  def test_show_access_actor_type_column_returns_true_for_multiple_actor_types
    visible = ViewContext.new.show_access_actor_type_column?(
      [{ actor_type: "User" }],
      [{ actor_type: "ServiceAccount" }]
    )

    assert visible
  end

  def test_access_actions_cell_renders_dropdown_with_edit_and_remove_access_menu_items
    recording = Struct.new(:id, :to_param).new(42, "42")
    view_context = ViewContext.new
    view_context.params = { back_url: "/users/7" }
    expected_index_path = "/recordings/42/accesses?anchor_url=%2Fusers%2F7&back_url=%2Fusers%2F7"
    expected_edit_path = "/recordings/42/accesses/7/edit?anchor_url=%2Fusers%2F7&back_url=#{CGI.escape(expected_index_path)}"
    expected_delete_path = "/recordings/42/accesses/7?anchor_url=%2Fusers%2F7&back_url=%2Fusers%2F7"
    expected_edit_href = CGI.escapeHTML(expected_edit_path)
    expected_delete_action = CGI.escapeHTML(expected_delete_path)

    html = view_context.access_actions_cell(recording, id: 7)

    assert_includes html, 'data-controller="flat-pack--button-dropdown"'
    assert_includes html, ">Edit<"
    assert_includes html, expected_edit_href
    assert_includes html, ">Remove access<"
    assert_includes html, '<button type="submit" form="remove-access-form-7">Remove access</button>'
    assert_includes html, %(<form id="remove-access-form-7" class="hidden" action="#{expected_delete_action}" accept-charset="UTF-8" method="post">)
    assert_includes html, 'name="_method" value="delete"'
    refute_includes html, "Edit access"
    refute_includes html, ">Delete<"
  end

  def test_inherited_access_actions_cell_renders_manage_access_menu_item_for_source_recording
    recording = Struct.new(:id, :to_param).new(42, "42")
    source_recording = Struct.new(:id, :to_param).new(11, "11")
    view_context = ViewContext.new
    view_context.params = { back_url: "/users/7" }
    expected_index_path = "/recordings/42/accesses?anchor_url=%2Fusers%2F7&back_url=%2Fusers%2F7"
    expected_manage_path = "/recordings/11/accesses?anchor_url=%2Fusers%2F7&back_url=#{CGI.escape(expected_index_path)}"

    html = view_context.inherited_access_actions_cell(recording, source_recording: source_recording)

    assert_includes html, 'data-controller="flat-pack--button-dropdown"'
    assert_includes html, ">Manage access<"
    assert_includes html, CGI.escapeHTML(expected_manage_path)
  end

  def test_new_recording_access_path_with_back_url_escapes_nested_back_url_once
    recording = Struct.new(:id, :to_param).new(42, "42")
    expected_index_path = "/recordings/42/accesses?anchor_url=%2F&back_url=%2F"

    path = ViewContext.new.new_recording_access_path_with_back_url(recording)

    assert_equal "/recordings/42/accesses/new?anchor_url=%2F&back_url=#{CGI.escape(expected_index_path)}", path
  end

  def test_recording_access_index_back_url_falls_back_without_host_root_path
    assert_equal "/", ViewContextWithoutRoot.new.recording_access_index_back_url
  end

  def test_recording_access_anchor_url_falls_back_without_host_root_path
    assert_equal "/", ViewContextWithoutRoot.new.recording_access_anchor_url
  end

  def test_recording_access_index_back_url_prefers_explicit_param_without_host_root_path
    view_context = ViewContextWithoutRoot.new
    view_context.params = { back_url: "/recordings" }

    assert_equal "/recordings", view_context.recording_access_index_back_url
  end

  def test_recording_access_index_back_url_rejects_external_urls
    view_context = ViewContext.new
    view_context.params = { back_url: "https://evil.example/access" }

    assert_equal "/", view_context.recording_access_index_back_url
  end

  def test_recording_access_anchor_url_rejects_unsafe_urls_and_falls_back_to_local_back_url
    view_context = ViewContext.new
    view_context.params = { back_url: "/users/7", anchor_url: "//evil.example/access" }

    assert_equal "/users/7", view_context.recording_access_anchor_url

    view_context.params = { back_url: "/users/7", anchor_url: "javascript:alert(1)" }

    assert_equal "/users/7", view_context.recording_access_anchor_url
  end

  def test_recording_access_navigation_paths_do_not_preserve_unsafe_back_urls
    recording = Struct.new(:id, :to_param).new(42, "42")
    view_context = ViewContext.new
    view_context.params = { back_url: "https://evil.example/access", anchor_url: "/#workspace-access" }

    path = view_context.new_recording_access_path_with_back_url(recording)

    assert_includes path, "anchor_url=%2F%23workspace-access"
    assert_includes path, "back_url="
    refute_includes path, "evil.example"
  end

  def test_access_role_options_use_the_recording_context
    context_class = Class.new do
      extend RecordingStudioAccessible::RoleDeclaration

      accessible_roles :view, :download
    end
    recording = Struct.new(:recordable).new(context_class.new)

    assert_equal [
      { label: "View", value: "view", icon: "eye" },
      { label: "Download", value: "download", icon: "arrow-down-tray" }
    ], ViewContext.new.access_role_options(recording)
  end

  def test_access_role_options_use_the_default_roles_without_a_declaration
    assert_equal [
      { label: "View", value: "view", icon: "eye" },
      { label: "Edit", value: "edit", icon: "pencil" },
      { label: "Admin", value: "admin", icon: "shield-check" }
    ], ViewContext.new.access_role_options(nil)
  end

  def test_recording_access_anchor_url_rejects_backslashes_and_control_characters
    view_context = ViewContext.new
    view_context.params = { back_url: "/users/7", anchor_url: "/safe\\evil" }

    assert_equal "/users/7", view_context.recording_access_anchor_url

    view_context.params = { back_url: "/users/7", anchor_url: "/safe\npath" }

    assert_equal "/users/7", view_context.recording_access_anchor_url
  end
end
