# frozen_string_literal: true

require_relative "../test_helper"

class AccessActorEligibleTest < ActiveSupport::TestCase
  INELIGIBLE = "Actor is not eligible for access"

  setup do
    ActionMailer::Base.deliveries.clear
    @previous = RecordingStudioAccessible.configuration.access_actor_eligible
    @manager = create_user("eligibility-manager@example.com")
    @eligible = create_user("eligibility-yes@example.com")
    @ineligible = create_user("eligibility-no@example.com")
    @workspace = Workspace.create!(name: "Eligibility Workspace")
    @recording = create_root_recording(@workspace)
    bootstrap = RecordingStudioAccessible.bootstrap_owner_access!(recording: @recording, actor: @manager)
    assert bootstrap.success?, bootstrap.error
  end

  teardown do
    RecordingStudioAccessible.configuration.access_actor_eligible = @previous
    Current.actor = nil if defined?(Current) && Current.respond_to?(:actor=)
  end

  test "request access allows an eligible actor and rejects an ineligible one" do
    allow_only(@manager, @eligible)

    allowed = RecordingStudioAccessible.request_access(
      recording: @recording, actor: @eligible, role: "view", message: "Need it"
    )

    assert allowed.success?, allowed.error
    assert_equal "pending", allowed.value.recordable.status
    assert_equal @eligible, allowed.value.recordable.actor

    assert_no_difference -> { RecordingStudio::AccessRequest.count } do
      refused = RecordingStudioAccessible.request_access(
        recording: @recording, actor: @ineligible, role: "view", message: "Also need it"
      )

      assert refused.failure?
      assert_equal INELIGIBLE, refused.error
    end
    assert_empty RecordingStudioAccessible::AccessRequestQuery.pending_for(recording: @recording, actor: @ineligible)
  end

  test "a raising eligibility hook rejects a request as ineligible" do
    raise_on_check!

    assert_no_difference -> { RecordingStudio::AccessRequest.count } do
      result = RecordingStudioAccessible.request_access(
        recording: @recording, actor: @eligible, role: "view", message: "Need it"
      )

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
  end

  test "grant access allows an eligible actor and rejects an ineligible one" do
    allow_only(@manager, @eligible)

    allowed = RecordingStudioAccessible.grant_access(
      recording: @recording, actor: @eligible, role: :view, manager_actor: @manager
    )

    assert allowed.success?, allowed.error
    assert_equal @eligible, allowed.value.recordable.actor
    assert_equal "view", allowed.value.recordable.role
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :view)

    assert_no_difference -> { RecordingStudio::Access.count } do
      refused = RecordingStudioAccessible.grant_access(
        recording: @recording, actor: @ineligible, role: :view, manager_actor: @manager
      )

      assert refused.failure?
      assert_equal INELIGIBLE, refused.error
    end
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
    assert_nil RecordingStudioAccessible.role_for(actor: @ineligible, recording: @recording)
  end

  test "a raising eligibility hook rejects a direct grant as ineligible" do
    raise_on_check!

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.grant_access(
        recording: @recording, actor: @eligible, role: :view, manager_actor: @manager
      )

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
  end

  test "approving a request allows an eligible actor and rejects an ineligible one" do
    eligible_request = RecordingStudioAccessible.request_access(
      recording: @recording, actor: @eligible, role: "view", message: "Please"
    ).value
    ineligible_request = RecordingStudioAccessible.request_access(
      recording: @recording, actor: @ineligible, role: "view", message: "Please"
    ).value

    allow_only(@manager, @eligible)
    approved = RecordingStudioAccessible.approve_access_request(
      request_recording: eligible_request, manager_actor: @manager, role: "view"
    )

    assert approved.success?, approved.error
    assert_equal "approved", approved.value.recordable.status
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :view)

    allow_only(@manager)
    assert_no_difference -> { RecordingStudio::Access.count } do
      refused = RecordingStudioAccessible.approve_access_request(
        request_recording: ineligible_request, manager_actor: @manager, role: "view"
      )

      assert refused.failure?
      assert_equal INELIGIBLE, refused.error
    end
    assert_equal "pending", ineligible_request.reload.recordable.status
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
  end

  test "a raising eligibility hook rejects request approval as ineligible" do
    request_recording = RecordingStudioAccessible.request_access(
      recording: @recording, actor: @eligible, role: "view", message: "Please"
    ).value
    raise_on_check!

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.approve_access_request(
        request_recording: request_recording, manager_actor: @manager, role: "view"
      )

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
    assert_equal "pending", request_recording.reload.recordable.status
  end

  test "accepting an invitation allows an eligible actor and rejects an ineligible one" do
    eligible_invitation = invite_then_create("eligibility-accept-yes@example.com")
    ineligible_invitation = invite_then_create("eligibility-accept-no@example.com")
    eligible_actor = User.find_by!(email: "eligibility-accept-yes@example.com")
    ineligible_actor = User.find_by!(email: "eligibility-accept-no@example.com")
    allow_only(@manager, eligible_actor)

    accepted = RecordingStudioAccessible.accept_access_invitation(
      invitation: eligible_invitation, actor: eligible_actor
    )

    assert accepted.success?, accepted.error
    assert accepted.value.granted?
    assert eligible_invitation.reload.accepted?
    assert RecordingStudioAccessible.authorized?(actor: eligible_actor, recording: @recording, role: :view)

    allow_only(@manager)
    assert_no_difference -> { RecordingStudio::Access.count } do
      refused = RecordingStudioAccessible.accept_access_invitation(
        invitation: ineligible_invitation, actor: ineligible_actor
      )

      assert refused.failure?
      assert_equal INELIGIBLE, refused.error
    end
    assert_nil ineligible_invitation.reload.accepted_at
    refute RecordingStudioAccessible.authorized?(actor: ineligible_actor, recording: @recording, role: :view)
  end

  test "a raising eligibility hook rejects invitation acceptance as ineligible" do
    invitation = invite_then_create("eligibility-accept-raise@example.com")
    actor = User.find_by!(email: "eligibility-accept-raise@example.com")
    raise_on_check!

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.accept_access_invitation(invitation: invitation, actor: actor)

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
    assert_nil invitation.reload.accepted_at
  end

  test "bootstrap allows an eligible actor and rejects an ineligible one" do
    eligible_recording = fresh_root("Eligibility Eligible Root")
    ineligible_recording = fresh_root("Eligibility Ineligible Root")
    allow_only(@eligible)

    allowed = RecordingStudioAccessible.bootstrap_owner_access!(recording: eligible_recording, actor: @eligible)

    assert allowed.success?, allowed.error
    assert_equal "admin", allowed.value.recordable.role
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: eligible_recording, role: :admin)

    assert_no_difference -> { RecordingStudio::Access.count } do
      refused = RecordingStudioAccessible.bootstrap_owner_access!(
        recording: ineligible_recording, actor: @ineligible
      )

      assert refused.failure?
      assert_equal INELIGIBLE, refused.error
    end
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: ineligible_recording, role: :admin)
    assert_nil RecordingStudioAccessible.role_for(actor: @ineligible, recording: ineligible_recording)
  end

  test "a raising eligibility hook rejects bootstrap as ineligible" do
    recording = fresh_root("Eligibility Raising Root")
    raise_on_check!

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: @eligible)

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
    refute RecordingStudioAccessible.authorized?(actor: @eligible, recording: recording, role: :admin)
  end

  test "an ineligible known actor is invited instead of granted" do
    allow_only(@manager)

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = invite(@ineligible.email)
      @invited = result
    end

    assert @invited.success?, @invited.error
    assert @invited.value.invited?
    assert_equal "Invitation sent.", @invited.value.notice
    assert_equal @ineligible.email, @invited.value.pending.email
    assert_equal 1, RecordingStudioAccessible::AccessInvitation.unclosed.where(email: @ineligible.email).count
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
    assert_equal ["eligibility-no@example.com"], ActionMailer::Base.deliveries.last.to

    invitation = RecordingStudioAccessible::AccessInvitation.unclosed.find_by!(
      recording_id: @recording.id, email: @ineligible.email
    )
    refused = RecordingStudioAccessible.accept_access_invitation(invitation: invitation, actor: @ineligible)

    assert refused.failure?
    assert_equal INELIGIBLE, refused.error
    assert_nil invitation.reload.accepted_at

    allow_only(@manager, @ineligible)
    accepted = RecordingStudioAccessible.accept_access_invitation(invitation: invitation, actor: @ineligible)

    assert accepted.success?, accepted.error
    assert accepted.value.granted?
    assert RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
  end

  test "a raising eligibility hook invites a known actor instead of granting" do
    raise_on_check!

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = invite(@eligible.email)
      @invited = result
    end

    assert @invited.success?, @invited.error
    assert @invited.value.invited?
    assert_equal @eligible.email, @invited.value.pending.email
    refute RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :view)
  end

  test "an eligible known actor is still granted immediately" do
    allow_only(@manager, @eligible)

    assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
      result = invite(@eligible.email)
      @granted = result
    end

    assert @granted.success?, @granted.error
    assert @granted.value.granted?
    assert_equal "Access granted.", @granted.value.notice
    assert_equal @eligible, @granted.value.access_recording.recordable.actor
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :view)
    assert_equal :view, RecordingStudioAccessible.role_for(actor: @eligible, recording: @recording)
  end

  test "update_access blocks an upgrade and allows a downgrade for an ineligible actor" do
    allow_only(@manager, @eligible, @ineligible)
    view_grant = RecordingStudioAccessible.grant_access(
      recording: @recording, actor: @ineligible, role: :view, manager_actor: @manager
    )
    edit_grant = RecordingStudioAccessible.grant_access(
      recording: @recording, actor: @eligible, role: :edit, manager_actor: @manager
    )
    assert view_grant.success?, view_grant.error
    assert edit_grant.success?, edit_grant.error
    allow_only(@manager)

    upgraded = RecordingStudioAccessible.update_access(
      recording: @recording, access_recording: view_grant.value, role: :edit, manager_actor: @manager
    )
    same = RecordingStudioAccessible.update_access(
      recording: @recording, access_recording: view_grant.value, role: :view, manager_actor: @manager
    )
    downgraded = RecordingStudioAccessible.update_access(
      recording: @recording, access_recording: edit_grant.value, role: :view, manager_actor: @manager
    )

    assert upgraded.failure?
    assert_equal INELIGIBLE, upgraded.error
    assert_equal "view", view_grant.value.reload.recordable.role
    assert same.success?, same.error
    assert_equal "view", same.value.recordable.role
    assert downgraded.success?, downgraded.error
    assert_equal "view", downgraded.value.recordable.role
    assert_equal :view, RecordingStudioAccessible.role_for(actor: @eligible, recording: @recording)
    assert_equal :view, RecordingStudioAccessible.role_for(actor: @ineligible, recording: @recording)
  end

  test "grant_self_delegated_access rejects an ineligible actor" do
    editor = create_user("eligibility-delegate-editor@example.com")
    editor_grant = create_direct_access_recording(actor: editor, role: :edit, parent_recording: @recording)
    allow_only(@manager, editor)

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.grant_self_delegated_access(
        recording: @recording,
        actor: @ineligible,
        role: :view,
        manager_actor: editor,
        depends_on: editor_grant
      )

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
  end

  test "accept reloads the actor when eligibility flips before the lock" do
    invitation = invite_then_create("eligibility-flip@example.com")
    actor = User.find_by!(email: "eligibility-flip@example.com")
    checks = 0
    RecordingStudioAccessible.configuration.access_actor_eligible = lambda do |given|
      checks += 1
      if checks == 1
        User.where(id: given.id).update_all(updated_at: 1.day.from_now)
        true
      else
        given.updated_at <= Time.current
      end
    end

    assert_no_difference -> { RecordingStudio::Access.count } do
      result = RecordingStudioAccessible.accept_access_invitation(invitation: invitation, actor: actor)

      assert result.failure?
      assert_equal INELIGIBLE, result.error
    end
    assert_nil invitation.reload.accepted_at
    assert_operator checks, :>=, 2
    refute RecordingStudioAccessible.authorized?(actor: actor, recording: @recording, role: :view)
  end

  test "an open invitation to an ineligible known actor is resent" do
    allow_only(@manager)
    first = invite(@ineligible.email)
    invitation = RecordingStudioAccessible::AccessInvitation.unclosed.find_by!(
      recording_id: @recording.id, email: @ineligible.email
    )
    ActionMailer::Base.deliveries.clear

    assert_no_difference -> { RecordingStudio::Access.count } do
      assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
        @resent = invite(@ineligible.email)
      end
    end

    assert first.success?, first.error
    assert first.value.invited?
    assert @resent.success?, @resent.error
    assert @resent.value.invited?
    assert_equal "Invitation sent.", @resent.value.notice
    assert_equal invitation.id, @resent.value.pending.id
    assert_equal 1, RecordingStudioAccessible::AccessInvitation.unclosed.where(email: @ineligible.email).count
    refute RecordingStudioAccessible.authorized?(actor: @ineligible, recording: @recording, role: :view)
    assert_equal [@ineligible.email], ActionMailer::Base.deliveries.last.to
  end

  test "an existing grant still reads after the actor becomes ineligible" do
    allow_only(@manager, @eligible)
    granted = RecordingStudioAccessible.grant_access(
      recording: @recording, actor: @eligible, role: :edit, manager_actor: @manager
    )
    assert granted.success?, granted.error
    allow_only(@manager)

    assert_equal :edit, RecordingStudioAccessible.role_for(actor: @eligible, recording: @recording)
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :edit)
    assert RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :view)
    refute RecordingStudioAccessible.authorized?(actor: @eligible, recording: @recording, role: :admin)

    again = RecordingStudioAccessible.grant_access(
      recording: @recording, actor: @eligible, role: :view, manager_actor: @manager
    )

    assert again.failure?
    assert_equal INELIGIBLE, again.error
    assert_equal "edit", granted.value.reload.recordable.role
  end

  private

  def allow_only(*actors)
    ids = actors.map(&:id)
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(actor) { ids.include?(actor&.id) }
  end

  def raise_on_check!
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(_actor) { raise "eligibility down" }
  end

  def invite(email)
    RecordingStudioAccessible.invite_access(
      recording: @recording, email: email, role: :view, manager_actor: @manager
    )
  end

  def invite_then_create(email)
    result = invite(email)
    assert result.success?, result.error
    assert result.value.invited?
    create_user(email)
    RecordingStudioAccessible::AccessInvitation.unclosed.find_by!(recording_id: @recording.id, email: email)
  end

  def fresh_root(name)
    create_root_recording(Workspace.create!(name: name))
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end
