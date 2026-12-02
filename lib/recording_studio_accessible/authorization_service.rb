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
      resolver = RecordingStudio::Services::AccessResolver.new(actor: @actor, recording: @recording)
      return success(resolver.resolve_role&.to_sym) unless @role
      return success(false) if custom_role_closed?

      success(resolver.meets?(@role))
    end

    # Batch roles_for already resolved this recording. Hooks still run
    # because deliver_resolved_role goes through call.
    def use_resolved_role(role)
      @use_resolved_role = true
      @resolved_role = role
    end

    def custom_role_closed?
      RecordingStudioAccessible::RoleRegistry.custom_name?(@role) &&
        !RecordingStudioAccessible::RoleRegistry.declares?(@recording, @role)
    end

    class << self
      private

      def deliver_resolved_role(actor:, recording:, role:)
        service = new(actor: actor, recording: recording)
        service.send(:use_resolved_role, role)
        service.call.value
      end
    end
  end
end
