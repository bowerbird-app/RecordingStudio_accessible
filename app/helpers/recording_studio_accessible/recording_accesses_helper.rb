# frozen_string_literal: true

require_relative "frame_request_helper"

module RecordingStudioAccessible
  module RecordingAccessesHelper
    include RecordingStudioAccessible::NavigationUrlSafety
    include RecordingStudioAccessible::CopyHelper
    include RecordingStudioAccessible::FrameRequestHelper

    ROLE_OPTION_ICONS = {
      "view" => "eye",
      "edit" => "pencil",
      "admin" => "shield-check",
      "download" => "arrow-down-tray"
    }.freeze

    # Same group the Recording Studio default layout passes to
    # `page_nav_button_group`. A frame skips that layout, so it draws
    # the registration with these options.
    MANAGE_ACCESS_PAGE_NAV_STYLES = {
      primary: { style: :ghost, size: :sm },
      secondary: { style: :ghost, size: :sm },
      destructive: { style: :ghost, size: :sm }
    }.freeze

    def recording_access_index_back_url
      safe_local_navigation_url(params[:back_url], fallback: host_root_path)
    end

    def recording_access_anchor_url
      safe_local_navigation_url(params[:anchor_url], fallback: recording_access_index_back_url)
    end

    def recording_access_index_path_with_back_url(recording)
      recording_accesses_path(recording, **recording_access_navigation_params(back_url: recording_access_index_back_url))
    end

    def new_recording_access_path_with_back_url(recording)
      new_recording_access_path(recording, **recording_access_navigation_params(back_url: recording_access_index_back_reference(recording)))
    end

    def edit_recording_access_path_with_back_url(recording, access_id)
      edit_recording_access_path(recording, access_id, **recording_access_navigation_params(back_url: recording_access_index_back_reference(recording)))
    end

    def recording_access_collection_path_with_navigation(recording)
      recording_accesses_path(recording, **recording_access_navigation_params)
    end

    def recording_access_path_with_navigation(recording, access_id)
      recording_access_path(recording, access_id, **recording_access_navigation_params)
    end

    # New and edit carry the people list as back_url. Anywhere else, return to this recording's list.
    def access_frame_people_href(recording)
      if params[:back_url].to_s.include?("/accesses")
        recording_access_index_back_url
      else
        recording_accesses_path(recording, **recording_access_navigation_params)
      end
    end

    def access_frame_people_back?
      params[:back_url].to_s.include?("/accesses")
    end

    # Dropdown menus are moved to document.body, outside the editor frame.
    # The link has to name the frame or the click leaves the modal.
    def access_frame_navigation
      return {} unless access_management_frame_request?

      { data: { turbo_frame: access_frame_id } }
    end

    # One registration for `+ Access` and, when this recording has pending
    # requests, `Access requests` plus the count. The default layout draws
    # the group. A frame draws it with `manage_access_page_nav_group`.
    def register_manage_access_page_nav(recording)
      frame_data = access_frame_navigation[:data]
      register_page_nav(
        access_management_t("manage.add"),
        new_recording_access_path_with_back_url(recording),
        role: :primary,
        data: frame_data
      )

      pending_requests = @pending_access_requests_count.to_i
      return unless pending_requests.positive?

      requests_label = "#{access_management_t('requests.list_title')} #{pending_requests}"
      register_page_nav(
        requests_label,
        recording_access_requests_path(recording, **access_host_frame_query),
        role: :secondary,
        data: frame_data
      )
    end

    def manage_access_page_nav_group
      page_nav_button_group(
        styles: MANAGE_ACCESS_PAGE_NAV_STYLES,
        variant: :outlined,
        collapse: :menu
      )
    end

    # One muted line under the direct-access heading. The parent name is the
    # recording this one sits in, when people below inherit from somewhere else.
    def manage_access_empty_line
      parent_name = manage_access_parent_name
      if Array(@inherited_access_rows).any? && parent_name.present?
        access_management_t("manage.empty_from_parent", parent: parent_name)
      else
        access_management_t("manage.empty_here")
      end
    end

    def access_role_options(recording = nil)
      RecordingStudioAccessible.roles_for(recording).map do |name|
        role = name.to_s
        {
          label: accessible_role_name(name),
          value: name,
          icon: ROLE_OPTION_ICONS.fetch(role, "user")
        }
      end
    end

    def show_access_actor_type_column?(direct_rows, inherited_rows = [])
      actor_types = (Array(direct_rows) + Array(inherited_rows))
                    .map { |row| row[:actor_type].to_s.strip }
                    .reject(&:empty?)
                    .uniq

      actor_types.size > 1
    end

    def render_access_people_list(recording, rows, include_actor_type: false)
      render FlatPack::Grid::Component.new(cols: 2) do
        render FlatPack::Card::Component.new(border: :default, padding: :none) do
          render FlatPack::List::Component.new(layout: :items, divider: true, class: "min-w-0") do
            safe_join(
              Array(rows).map do |row|
                render_access_person_item(recording, row, include_actor_type: include_actor_type)
              end
            )
          end
        end
      end
    end

    def access_person_title(row)
      return row[:email].to_s if row[:kind] == :invitation

      row[:actor_label].to_s
    end

    def access_person_subtitle(row, include_actor_type: false)
      [
        access_role_label(access_person_role(row)),
        access_person_type_label(row, include_actor_type: include_actor_type),
        row[:source_label].presence,
        *access_person_invitation_labels(row)
      ].compact.join(" · ")
    end

    def access_person_leading(row)
      src = access_person_avatar_src(row)
      render FlatPack::Avatar::Component.new(
        **access_person_avatar_attributes(src, row)
      )
    end

    def inherited_access_actions_cell(recording, row)
      source_recording = row[:source_recording]
      return "-" unless source_recording

      render FlatPack::Button::Dropdown::Component.new(
        text: "",
        style: :ghost,
        icon: "ellipsis-vertical",
        show_chevron: false,
        trigger_attributes: {
          title: accessible_t("manage.access_point_actions"),
          aria: { label: accessible_t("manage.access_point_actions") }
        }
      ) do |dropdown|
        dropdown.menu_item(
          text: accessible_t("manage.manage_access"),
          href: recording_accesses_path(
            source_recording,
            **recording_access_navigation_params(back_url: recording_access_index_back_reference(recording))
          ),
          **access_frame_navigation
        )
      end
    end

    def people_with_access_rows(direct_rows, pending_rows)
      rows = Array(direct_rows).map { |row| row.merge(kind: :grant) }
      Array(pending_rows).each do |invitation|
        rows << {
          kind: :invitation,
          id: invitation.id,
          email: invitation.email,
          role: invitation.role,
          expired: invitation.expired
        }
      end
      rows
    end

    def pending_invitation_actions_cell(recording, row)
      resend_form_id = "resend-invitation-form-#{row[:id]}"
      cancel_form_id = "cancel-invitation-form-#{row[:id]}"
      navigation = recording_access_navigation_params

      safe_join(
        [
          invitation_actions_dropdown(resend_form_id, cancel_form_id),
          hidden_method_form(
            resend_form_id,
            resend_recording_access_invitation_path(recording, row[:id], **navigation)
          ),
          hidden_method_form(
            cancel_form_id,
            recording_access_invitation_path(recording, row[:id], **navigation),
            method: :delete
          )
        ]
      )
    end

    def access_actions_cell(recording, row)
      delete_form_id = "remove-access-form-#{row[:id]}"
      dropdown = access_actions_dropdown(recording, row, delete_form_id)

      delete_form = form_with(
        url: recording_access_path_with_navigation(recording, row[:id]),
        method: :delete,
        **access_page_form_options,
        html: { id: delete_form_id, class: "hidden" }
      ) { "" }

      safe_join([dropdown, delete_form])
    end

    private

    def manage_access_parent_name
      parent = @recording&.parent_recording
      return if parent.blank?

      RecordingStudio::Labels.title_for(parent.recordable).presence
    end

    def render_access_person_item(recording, row, include_actor_type:)
      render FlatPack::List::Item.new(
        title: access_person_title(row),
        leading: access_person_leading(row),
        trailing: access_person_trailing(recording, row),
        align: :center
      ) do |item|
        item.with_subtitle do
          render FlatPack::Text::Component.new(
            text: access_person_subtitle(row, include_actor_type: include_actor_type),
            size: :sm,
            style: :muted,
            as: :p,
            class: "fp-list-item-subtitle mt-0.5 break-all"
          )
        end
      end
    end

    def access_person_avatar_src(row)
      return if row[:kind] == :invitation

      RecordingStudioAccessible.configuration.actor_avatar_src_for(row[:actor])
    rescue StandardError
      nil
    end

    def access_person_avatar_attributes(src, row)
      attributes = {
        size: :sm,
        shape: :circle,
        show_tooltip: false
      }
      if src.present?
        attributes[:src] = src
        attributes[:alt] = access_person_title(row)
      else
        attributes[:icon] = "user"
      end
      attributes
    end

    def access_person_trailing(recording, row)
      case row[:kind]
      when :invitation
        pending_invitation_actions_cell(recording, row)
      when :grant
        access_actions_cell(recording, row)
      else
        inherited_access_actions_cell(recording, row)
      end
    end

    def access_person_role(row)
      row[:direct_role] || row[:role] || row[:source_role]
    end

    def access_person_type_label(row, include_actor_type:)
      return if !include_actor_type || row[:kind] == :invitation

      row[:actor_type].to_s.strip.presence
    end

    def access_person_invitation_labels(row)
      return [] unless row[:kind] == :invitation

      labels = [accessible_t("manage.pending_invitation")]
      labels << accessible_t("manage.expired") if row[:expired]
      labels
    end

    def invitation_actions_dropdown(resend_form_id, cancel_form_id)
      render FlatPack::Button::Dropdown::Component.new(
        text: "",
        style: :ghost,
        icon: "ellipsis-vertical",
        show_chevron: false,
        trigger_attributes: {
          title: accessible_t("manage.invitation_actions"),
          aria: { label: accessible_t("manage.invitation_actions") }
        }
      ) do |dropdown|
        dropdown.menu_item(text: accessible_t("manage.resend"), form: resend_form_id, type: :submit)
        dropdown.menu_item(
          text: accessible_t("manage.cancel_invitation"),
          destructive: true,
          form: cancel_form_id,
          type: :submit
        )
      end
    end

    def access_actions_dropdown(recording, row, delete_form_id)
      render FlatPack::Button::Dropdown::Component.new(
        text: "",
        style: :ghost,
        icon: "ellipsis-vertical",
        show_chevron: false,
        trigger_attributes: {
          title: accessible_t("manage.access_actions"),
          aria: { label: accessible_t("manage.access_actions") }
        }
      ) do |dropdown|
        dropdown.menu_item(
          text: accessible_t("manage.edit"),
          href: edit_recording_access_path_with_back_url(recording, row[:id]),
          **access_frame_navigation
        )
        dropdown.menu_item(
          text: accessible_t("manage.remove_access"),
          destructive: true,
          form: delete_form_id,
          type: :submit
        )
      end
    end

    def hidden_method_form(form_id, url, method: :post)
      form_with(url: url, method: method, **access_page_form_options, html: { id: form_id, class: "hidden" }) { "" }
    end

    # Full page forms navigate the document. Inside an editor frame they must
    # stay on that frame, so Turbo is left on.
    def access_page_form_options
      return {} if access_management_frame_request?

      { local: true }
    end

    def recording_access_index_back_reference(recording)
      recording_accesses_path(recording, **recording_access_navigation_params(back_url: recording_access_index_back_url))
    end

    def recording_access_navigation_params(back_url: params[:back_url].presence)
      navigation_params = { anchor_url: recording_access_anchor_url }
      navigation_params[:back_url] = safe_local_navigation_url(back_url, fallback: host_root_path) if back_url.present?
      navigation_params
    end

    def host_root_path
      return main_app.root_path if respond_to?(:main_app) && main_app.respond_to?(:root_path)

      "/"
    end

    def access_role_label(role)
      accessible_role_name(role)
    end
  end
end
