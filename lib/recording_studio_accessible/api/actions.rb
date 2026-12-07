# frozen_string_literal: true

module RecordingStudioAccessible
  module Api
    class ListAccess < Handler
      def call
        authorize_management!

        { grants: grant_list.rows.map { |row| Payload.grant_row(row) } + invitation_rows }
      end

      private

      def invitation_rows
        Payload.pending_invitation_rows(recording)
      end
    end

    class GrantAccess < Handler
      def call
        authorize_management!
        reject_mixed_actor_and_email!

        return invite_by_email(param(:email)) if param(:email).present?

        grant_to_actor
      end

      private

      def invite_by_email(email)
        result = RecordingStudioAccessible.invite_access(
          recording: recording,
          email: email,
          role: param(:role),
          manager_actor: manager_actor
        )
        raise_service_failure!(result) if result.failure?

        serialize_invite_outcome(result.value)
      end

      def grant_to_actor
        actor = find_actor!(purpose: :grant)
        result = RecordingStudioAccessible.grant_access(
          recording: recording,
          actor: actor,
          role: param(:role),
          manager_actor: manager_actor
        )
        raise_service_failure!(result) if result.failure?

        notify_granted(actor)
        serialize_direct_grant(result.value)
      end

      def notify_granted(actor)
        RecordingStudioAccessible.configuration.notify_access_granted(
          controller: nil,
          recording: recording,
          actor: actor,
          role: param(:role),
          manager_actor: manager_actor
        )
      end

      def serialize_invite_outcome(outcome)
        if outcome.respond_to?(:invited?) && outcome.invited?
          return {
            invited: true,
            email: param(:email).to_s.strip.downcase,
            role: param(:role).to_s,
            notice: outcome.notice
          }
        end

        serialize_direct_grant(outcome.access_recording)
      end

      def serialize_direct_grant(access_recording)
        actor = access_recording.recordable.actor
        {
          invited: false,
          inherited: false,
          role: access_recording.recordable.role.to_s,
          effective_role: RecordingStudioAccessible.role_for(actor: actor, recording: recording)&.to_s,
          actor: Payload.actor(actor),
          source_recording: Payload.recording(recording),
          notice: Copy.t("flashes.access_granted")
        }
      end
    end

    class UpdateAccess < Handler
      def call
        authorize_management!
        result = RecordingStudioAccessible.update_access(
          recording: recording,
          access_recording: direct_access_recording_for!(find_actor!),
          role: param(:role),
          manager_actor: manager_actor
        )
        raise_service_failure!(result) if result.failure?

        serialize_updated(result.value)
      end

      private

      def serialize_updated(access_recording)
        actor = access_recording.recordable.actor
        {
          invited: false,
          inherited: false,
          role: access_recording.recordable.role.to_s,
          effective_role: RecordingStudioAccessible.role_for(actor: actor, recording: recording)&.to_s,
          actor: Payload.actor(actor),
          source_recording: Payload.recording(recording)
        }
      end
    end

    class RevokeAccess < Handler
      def call
        authorize_management!
        require_actor_id_or_email!
        return revoke_by_email(param(:email)) if param(:email).present?

        revoke_by_actor
      end

      private

      def revoke_by_actor
        actor = find_actor!
        revoke_direct_grant!(actor)
        { revoked: true, actor: Payload.actor(actor) }
      end

      def revoke_by_email(email)
        normalized = AccessInvitation.normalize_email(email)
        actor = resolve_actor_for_email(normalized)
        invitation = unclosed_invitation_for(normalized)
        access_recording = grant_list.direct_row_for(actor)&.access_recording if actor

        revoke_email_targets(actor, access_recording, invitation)
      end

      def resolve_actor_for_email(email)
        RecordingStudioAccessible.configuration.resolve_actor_for_email(controller: nil, email: email)
      end

      def revoke_email_targets(actor, access_recording, invitation)
        return serialize_email_grant_revoke(actor, access_recording, invitation) if access_recording
        return serialize_invitation_cancel(invitation) if invitation

        raise_email_has_no_access!
      end

      def serialize_email_grant_revoke(actor, access_recording, invitation)
        revoke_direct_grant!(actor, access_recording: access_recording)
        cancelled = invitation.present?
        cancel_open_invitation(invitation) if cancelled
        {
          revoked: true,
          actor: Payload.actor(actor),
          invitation_cancelled: cancelled
        }
      end

      def serialize_invitation_cancel(invitation)
        cancel_open_invitation(invitation)
        { revoked: true, invitation_cancelled: true }
      end

      def revoke_direct_grant!(actor, access_recording: nil)
        result = RecordingStudioAccessible.revoke_access(
          recording: recording,
          access_recording: access_recording || direct_access_recording_for!(actor),
          manager_actor: manager_actor
        )
        raise_service_failure!(result) if result.failure?
      end

      def cancel_open_invitation(invitation)
        result = RecordingStudioAccessible.revoke_access_invitation(
          invitation: invitation,
          manager_actor: manager_actor
        )
        raise_service_failure!(result) if result.failure?
      end

      def unclosed_invitation_for(email)
        AccessInvitation.unclosed.find_by(recording_id: recording.id, email: email)
      end

      def raise_email_has_no_access!
        raise invalid_input_error(
          Copy.t("errors.email_has_no_access"),
          details: [Copy.t("errors.email_has_no_access")]
        )
      end
    end
  end
end
