# frozen_string_literal: true

module RecordingStudioAccessible
  # A host editor modal (Press Kits, the dummy) asks for a screen by sending
  # its turbo frame id. Accessible echoes that id and skips the page layout.
  # Frames this gem already owns stay on their own path.
  module FrameRequestHelper
    OWN_FRAME_IDS = %w[access_request access_requests_index].freeze
    FRAME_ID_FORMAT = /\A[A-Za-z][A-Za-z0-9_-]{0,79}\z/

    def access_management_frame_request?
      access_frame_id.present?
    end

    def access_host_frame_request?
      id = access_frame_id
      id.present? && OWN_FRAME_IDS.exclude?(id)
    end

    # The editor frame links should keep using. A filter or the next page of
    # access requests is itself a turbo frame (`access_requests_index`), so the
    # outer id is carried on `host_frame` and read back here.
    def access_host_frame_target
      if access_host_frame_request? && safe_frame_id?(access_frame_id)
        access_frame_id
      else
        remembered_host_frame_id
      end
    end

    def access_host_frame_query
      target = access_host_frame_target
      target ? { host_frame: target } : {}
    end

    def access_frame_id
      return unless respond_to?(:request) && request.respond_to?(:headers)

      request.headers["Turbo-Frame"].to_s.presence
    end

    # Flatpack names a navigable screen frame "#{modal_id}-screen".
    # The host modal already owns that frame. This returns the modal id
    # when the request is that frame, so the response can be one screen.
    def access_modal_id
      id = access_frame_id.to_s
      suffix = "-screen"
      return unless id.end_with?(suffix)

      modal_id = id.delete_suffix(suffix)
      return if modal_id.blank?
      return unless FlatPack::Modal::Component.screen_frame_id(modal_id) == id

      modal_id
    end

    def access_management_frame(&)
      body = capture(&)
      return body unless access_management_frame_request?

      turbo_frame_tag(access_frame_id, class: "block w-full") { body }
    end

    def access_host_frame(&)
      body = capture(&)
      return body unless access_host_frame_request?

      turbo_frame_tag(access_frame_id, class: "block w-full") { body }
    end

    def access_frame_back_link(href, text)
      render FlatPack::Button::Component.new(text: text, href: href, style: :ghost, size: :sm)
    end

    def serve_frame_as_html
      request.format = :html if access_management_frame_request? || access_host_frame_request?
    end

    private

    def remembered_host_frame_id
      return unless respond_to?(:params) && params

      id = params[:host_frame].to_s
      id if safe_frame_id?(id)
    end

    def safe_frame_id?(id)
      id.present? && FRAME_ID_FORMAT.match?(id) && OWN_FRAME_IDS.exclude?(id)
    end
  end
end
