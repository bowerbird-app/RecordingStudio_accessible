# frozen_string_literal: true

require "recording_studio_accessible/extracted/recording_studio/access_roles"
require "recording_studio_accessible/extracted/recording_studio/services/access_resolver"

module RecordingStudioAccessible
  class AuthorizationService < RecordingStudioAccessible::Services::BaseService
    extend AuthorizationClassMethods

    def initialize(actor:, recording:, role: nil)
      super()
      @actor = actor
      @recording = recording
      @role = role&.to_s
    end

    private

    def perform
      return success(false) if @actor.nil? && @role
      return success(nil) if @actor.nil?
      return success(@resolved_role) if @use_resolved_role

      resolve_from_grants
    end

    def resolve_from_grants
      snapshot = GrantRoleCache.fetch(actor: @actor, recording: @recording) do
        GrantRoleCache.snapshot_from(
          RecordingStudio::Services::AccessResolver.new(actor: @actor, recording: @recording)
        )
      end
      return success(snapshot.role) unless @role
      return success(false) if custom_role_closed?

      success(snapshot.meets?(@recording, @role))
    end

    # The batch read already ran. before_service ran before that read.
    def use_resolved_role(role)
      @use_resolved_role = true
      @resolved_role = role
    end

    def finish_without_before
      result = run_with_around_hooks
      run_after_hooks(result)
      result
    end

    def custom_role_closed?
      RecordingStudioAccessible::RoleRegistry.custom_name?(@role) &&
        !RecordingStudioAccessible::RoleRegistry.declares?(@recording, @role)
    end

    class << self
      private

      def run_before_for_batch(actor:, recording:)
        new(actor: actor, recording: recording).send(:run_before_hooks)
      end

      def deliver_resolved_role(actor:, recording:, role:)
        service = new(actor: actor, recording: recording)
        service.send(:use_resolved_role, role)
        service.send(:finish_without_before).value
      end
    end
  end
end
