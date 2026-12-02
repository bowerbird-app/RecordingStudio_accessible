# frozen_string_literal: true

require_relative "../test_helper"

class AccessActorEligibleShareTest < ActionDispatch::IntegrationTest
  setup do
    ActionMailer::Base.deliveries.clear
    @previous = RecordingStudioAccessible.configuration.access_actor_eligible
    @admin = create_user("eligibility-share-admin@example.com")
    @known = create_user("eligibility-share-known@example.com")
    @eligible = create_user("eligibility-share-yes@example.com")
    workspace = Workspace.create!(name: "Eligibility Share Workspace")
    @recording = create_root_recording(workspace)
    create_direct_access_recording(actor: @admin, role: :admin, parent_recording: @recording)
    sign_in @admin
  end

  teardown do
    RecordingStudioAccessible.configuration.access_actor_eligible = @previous
  end

  test "a known ineligible actor gets the same invitation response as an unknown email" do
    allow_only(@admin, @eligible)

    eligible = post_share(@eligible.email)
    unknown = post_share("eligibility-share-unknown@example.com")
    known = post_share(@known.email)

    assert_equal 302, unknown[:status]
    assert_equal unknown[:status], known[:status]
    assert_equal "Invitation sent.", unknown[:notice]
    assert_equal unknown[:notice], known[:notice]
    assert_nil unknown[:alert]
    assert_nil known[:alert]
    assert_equal unknown[:path], known[:path]
    assert_equal "You were invited to Eligibility Share Workspace", unknown[:subject]
    assert_equal unknown[:subject], known[:subject]
    assert_nil User.find_by(email: "eligibility-share-unknown@example.com")
    assert_equal 1, invitations_for("eligibility-share-unknown@example.com")
    assert_equal 1, invitations_for(@known.email)
    refute access_for(@known)
    assert_equal 302, eligible[:status]
    assert_nil eligible[:notice]
    assert access_for(@eligible)
    assert_equal 0, invitations_for(@eligible.email)
    assert_equal "You were given access to Eligibility Share Workspace", eligible[:subject]
  end

  private

  def allow_only(*actors)
    ids = actors.map(&:id)
    RecordingStudioAccessible.configuration.access_actor_eligible = ->(actor) { ids.include?(actor&.id) }
  end

  def post_share(email)
    ActionMailer::Base.deliveries.clear
    post "/recording_studio_accessible/recordings/#{@recording.id}/accesses", params: {
      access: { email: email, role: "view" }
    }
    {
      status: response.status,
      notice: flash[:notice],
      alert: flash[:alert],
      path: URI.parse(response.location.to_s).path,
      subject: ActionMailer::Base.deliveries.last&.subject
    }
  end

  def invitations_for(email)
    RecordingStudioAccessible::AccessInvitation.unclosed.where(email: email).count
  end

  def access_for(actor)
    RecordingStudioAccessible::DirectAccessQuery.access_recordings_for_actor(
      recording: @recording, actor: actor
    ).any?
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end
