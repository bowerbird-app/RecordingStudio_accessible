# frozen_string_literal: true

module RecordingStudioAccessible
  module AccessRequestFrameLinks
    def access_request_name_href(request_recording, target)
      return access_request_review_path(request_recording) if target.blank?

      access_request_recording_path(request_recording, return_to: "list", host_frame: target)
    end

    def access_request_review_control(href, data)
      render FlatPack::Button::Component.new(
        text: accessible_t("requests.review"), style: :default, size: :sm, href: href, data: data
      )
    end

    def access_request_review_href(request_recording, page, list_url, target = nil)
      access_request_routes.recording_access_request_path(
        request_recording.parent_recording, request_recording,
        **access_request_review_query(page, list_url, target)
      )
    end

    private

    def access_request_recording_path(request_recording, **query)
      access_request_routes.recording_access_request_path(
        request_recording.parent_recording, request_recording, **query
      )
    end

    def access_request_review_query(page, list_url, target)
      query = { return_to: "list", list_status: page.status, list_scope: access_request_list_scope(list_url) }
      return query.merge(host_frame: target) if target.present?

      query.merge(presentation: AccessRequestsHelper::MODAL)
    end
  end
end
