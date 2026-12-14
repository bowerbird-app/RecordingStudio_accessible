# frozen_string_literal: true

module RecordingStudioAccessible
  class RecordingAccessesController < ApplicationController
    include RecordingStudioAccessible::NavigationUrlSafety

    recording_studio_layout do
      if access_management_frame_request?
        false
      else
        RecordingStudioAccessible.configuration.layout
      end
    end

    before_action :serve_frame_as_html
    before_action :set_recording
    before_action :ensure_access_children_enabled!
    before_action :authorize_access_management!
    before_action :set_access_recording, only: %i[edit update destroy]
    before_action :prepare_index_page_state, only: [:index]
    before_action :prepare_new_page_state, only: %i[new create]
    before_action :prepare_edit_page_state, only: %i[edit update]
    before_action :guard_new_access_page!, only: :new

    def index; end

    def new; end

    def create
      actor_resolution = selected_actor_resolution

      if grant_resolved_actor?(actor_resolution)
        create_access_for_resolved_actor(actor_resolution)
      elsif actor_resolution.actor || actor_resolution.status == :unresolved
        create_access_invitation
      else
        handle_missing_actor_resolution(actor_resolution)
      end
    rescue RecordingStudioAccessible::GrantRefused => e
      @form_errors = [e.message]
      prepare_new_page_state
      refuse_access_grant(e, template: :new)
    end

    def edit; end

    def update
      result = RecordingStudioAccessible::Services::UpdateRecordingAccess.call(
        recording: @recording,
        access_recording: @access_recording,
        role: access_params[:role],
        manager_actor: current_actor,
        controller: self
      )

      if result.success?
        redirect_to recording_access_index_redirect_path
      else
        @form_errors = Array(result.error)
        flash.now[:alert] = @form_errors.to_sentence
        render :edit, status: :unprocessable_entity
      end
    rescue RecordingStudioAccessible::GrantRefused => e
      @form_errors = [e.message]
      prepare_edit_page_state
      refuse_access_grant(e, template: :edit)
    end

    def destroy
      result = RecordingStudioAccessible::Services::RevokeRecordingAccess.call(
        recording: @recording,
        access_recording: @access_recording,
        manager_actor: current_actor,
        controller: self
      )

      if result.success?
        redirect_to recording_access_index_redirect_path, notice: Copy.t("flashes.access_removed")
      else
        redirect_to recording_access_index_redirect_path, alert: result.error
      end
    end

    private

    def set_recording
      @recording = RecordingStudio::Recording.unscoped.find(params[:recording_id])
    end

    def guard_new_access_page!
      guard_grant_page!(:new_access, recording: @recording)
    end

    def authorize_access_management!
      return if RecordingStudioAccessible::AccessManagementPolicy.allowed?(
        recording: @recording,
        actor: current_actor,
        controller: self
      )

      head :forbidden
    end

    def ensure_access_children_enabled!
      return if RecordingStudioAccessible::Compatibility.access_management_allowed?(@recording)

      head :not_found
    end

    def prepare_index_page_state
      @direct_access_rows = build_direct_access_rows
      @inherited_access_rows = build_inherited_access_rows
      @pending_invitation_rows = RecordingStudioAccessible::AccessInvitation.pending_rows_for(@recording)
      @pending_access_requests_count = pending_access_requests_count
      prepare_shared_page_state
    end

    def prepare_new_page_state
      @selected_email = access_params[:email].to_s.strip
      @selected_role = access_params[:role].presence || RecordingStudioAccessible.roles_for(@recording).first
      @form_errors ||= []
      prepare_shared_page_state
    end

    def prepare_edit_page_state
      @selected_role = access_params[:role].presence || @access_recording.recordable.role
      @editing_actor_label = RecordingStudioAccessible.configuration.actor_label_for(@access_recording.recordable.actor)
      @editing_actor_type = @access_recording.recordable.actor.class.name.demodulize
      @form_errors ||= []
      prepare_shared_page_state
    end

    def prepare_shared_page_state
      @recording_label = RecordingStudio::Labels.title_for(@recording.recordable)
      @root_label = recordable_label_for(RecordingStudio.root_recording_or_self(@recording).recordable)
      @effective_role = effective_role_for(current_actor)
    end

    def pending_access_requests_count
      return 0 if @recording.blank?

      AccessRequestQuery.for_parent(@recording)
                        .where(recording_studio_access_requests: { status: "pending" })
                        .count
    end

    def access_params
      return {} unless params.key?(:access)

      params.require(:access).permit(:email, :role)
    end

    def current_actor
      RecordingStudioAccessible.configuration.current_actor_for(controller: self)
    end

    def selected_actor_resolution
      email = access_params[:email].to_s.strip
      return RecordingStudioAccessible::MissingActorResolution.invalid(error: missing_actor_error) if email.blank?

      actor = RecordingStudioAccessible.configuration.resolve_actor_for_email(controller: self, email: email)
      return RecordingStudioAccessible::MissingActorResolution.found(actor: actor) if actor

      RecordingStudioAccessible.configuration.resolve_missing_actor(
        controller: self,
        email: email,
        recording: @recording,
        role: access_params[:role],
        manager_actor: current_actor
      )
    end

    def grant_resolved_actor?(actor_resolution)
      actor = actor_resolution.actor
      actor.present? && RecordingStudioAccessible.access_actor_eligible?(actor)
    end

    def missing_actor_error
      configuration = RecordingStudioAccessible.configuration
      email = access_params[:email].to_s.strip

      if configuration.respond_to?(:missing_actor_error_for_email)
        configuration.missing_actor_error_for_email(email: email)
      elsif email.blank?
        Copy.t("errors.user_required")
      else
        Copy.t("errors.user_not_found", email: email)
      end
    end

    def create_access_for_resolved_actor(actor_resolution)
      result = RecordingStudioAccessible::Services::GrantRecordingAccess.call(
        recording: @recording,
        actor: actor_resolution.actor,
        role: access_params[:role],
        manager_actor: current_actor,
        controller: self
      )

      if result.success?
        RecordingStudioAccessible.configuration.notify_access_granted(
          controller: self,
          recording: @recording,
          actor: actor_resolution.actor,
          role: access_params[:role],
          manager_actor: current_actor
        )

        redirect_options = {}
        redirect_options[:notice] = actor_resolution.notice if actor_resolution.notice.present?
        redirect_to recording_access_index_redirect_path, **redirect_options
      else
        render_access_form_failure(:new, result)
      end
    end

    def create_access_invitation
      result = RecordingStudioAccessible.invite_access(
        recording: @recording,
        email: access_params[:email],
        role: access_params[:role],
        manager_actor: current_actor,
        controller: self
      )

      if result.success?
        redirect_to recording_access_index_redirect_path, notice: result.value.notice
      else
        render_access_form_failure(:new, result)
      end
    end

    def render_access_form_failure(template, result)
      @form_errors = result.errors.presence || Array(result.error)
      flash.now[:alert] = @form_errors.to_sentence
      render template, status: :unprocessable_entity
    end

    def handle_missing_actor_resolution(actor_resolution)
      case actor_resolution.status
      when :redirect, :requires_resolution
        redirect_options = {}
        redirect_options[:notice] = actor_resolution.notice if actor_resolution.notice.present?
        redirect_options[:alert] = actor_resolution.alert if actor_resolution.alert.present?
        redirect_to safe_missing_actor_redirect_location(actor_resolution.location), **redirect_options
      when :invited
        redirect_options = { notice: actor_resolution.notice.presence || Copy.t("flashes.invitation_sent") }
        redirect_to recording_access_index_redirect_path, **redirect_options
      else
        @form_errors = Array(actor_resolution.error.presence || missing_actor_error)
        flash.now[:alert] = @form_errors.to_sentence
        render :new, status: :unprocessable_entity
      end
    end

    def safe_missing_actor_redirect_location(location)
      safe_location = safe_local_navigation_url(location, fallback: recording_access_index_redirect_path)
      return safe_location if safe_location == location

      Rails.logger.warn(
        "[RecordingStudioAccessible] Missing-actor handler returned unsafe redirect location; " \
        "falling back to access management."
      )

      safe_location
    end

    def set_access_recording
      @access_recording = direct_access_recordings.find(params[:id])
    end

    def build_direct_access_rows
      access_lookup.grants_for(@recording).filter_map do |access_recording|
        direct_access_row(access_recording)
      end
    end

    def direct_access_row(access_recording)
      actor = access_lookup.actor_for(access_recording)
      return unless RecordingStudioAccessible.configuration.listed_access_management_actor?(actor)

      {
        id: access_recording.id,
        actor: actor,
        actor_label: RecordingStudioAccessible.configuration.actor_label_for(actor),
        actor_type: actor.class.name.demodulize,
        email: actor_email_for(actor),
        direct_role: access_recording.recordable.role,
        effective_role: access_lookup.effective_role_for(actor)
      }
    end

    def build_inherited_access_rows
      seen = direct_actor_keys
      access_lookup.ancestor_recordings.each_with_object({}) do |recording, rows_by_actor|
        access_lookup.grants_for(recording).each do |access_recording|
          remember_inherited_row(rows_by_actor, seen, recording, access_recording)
        end
      end.values
    end

    def remember_inherited_row(rows_by_actor, seen, recording, access_recording)
      actor = access_lookup.actor_for(access_recording)
      return unless RecordingStudioAccessible.configuration.listed_access_management_actor?(actor)

      actor_key = actor_key_for(actor)
      return if seen.include?(actor_key) || rows_by_actor.key?(actor_key)

      effective_role = access_lookup.effective_role_for(actor)
      return unless effective_role

      rows_by_actor[actor_key] = {
        actor: actor,
        actor_label: RecordingStudioAccessible.configuration.actor_label_for(actor),
        actor_type: actor.class.name.demodulize,
        email: actor_email_for(actor),
        source_label: recordable_label_for(recording.recordable),
        source_recording: recording,
        source_role: access_recording.recordable.role,
        effective_role: effective_role
      }
    end

    def direct_access_recordings
      @direct_access_recordings ||= RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(@recording)
                                                                                .order(created_at: :asc, id: :asc)
    end

    def direct_actor_keys
      access_lookup.grants_for(@recording).filter_map do |access_recording|
        actor = access_lookup.actor_for(access_recording)
        actor_key_for(actor) if actor
      end.to_set
    end

    def actor_key_for(actor)
      [actor.class.base_class.name, actor.id]
    end

    def access_lookup
      @access_lookup ||= RecordingStudioAccessible::ActorsWithAccess.new(@recording)
    end

    def effective_role_for(actor)
      return unless actor
      return access_lookup.effective_role_for(actor) if defined?(@access_lookup) && @access_lookup

      RecordingStudioAccessible.role_for(actor: actor, recording: @recording)
    end

    def recordable_label_for(recordable)
      return Copy.t("errors.unknown") unless recordable
      return recordable.recordable_name if recordable.respond_to?(:recordable_name)
      return recordable.name if recordable.respond_to?(:name)
      return recordable.title if recordable.respond_to?(:title)

      recordable.class.name.demodulize
    end

    def recording_access_index_redirect_path
      recording_accesses_path(@recording, **recording_access_navigation_params)
    end

    def recording_access_navigation_params
      back_url = safe_local_navigation_url(params[:back_url], fallback: host_root_path)
      anchor_url = safe_local_navigation_url(params[:anchor_url], fallback: back_url)

      {
        back_url: back_url,
        anchor_url: anchor_url
      }
    end

    def actor_email_for(actor)
      return unless actor.respond_to?(:email)

      actor.email.to_s.squish.presence
    end

    def host_root_path
      return main_app.root_path if respond_to?(:main_app) && main_app.respond_to?(:root_path)

      "/"
    end
  end
end
