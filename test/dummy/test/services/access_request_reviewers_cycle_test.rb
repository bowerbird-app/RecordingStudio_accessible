# frozen_string_literal: true

require "timeout"
require_relative "../test_helper"

class AccessRequestReviewersCycleTest < ActiveSupport::TestCase
  setup do
    @writer = create_user("access-request-reviewer-cycle-writer@example.com")
    @folder_admin = create_user("access-request-reviewer-cycle-folder@example.com")
    @other_admin = create_user("access-request-reviewer-cycle-other@example.com")
    Current.actor = @writer

    workspace = Workspace.create!(name: "Access Request Reviewer Cycle")
    root = create_root_recording(workspace)
    folder = Folder.create!(workspace: workspace, name: "Cycle", summary: "Cycle", position: 0)
    other = Folder.create!(workspace: workspace, name: "Other", summary: "Other", position: 1)
    @folder = create_child_recording(recordable: folder, parent_recording: root)
    @other = create_child_recording(recordable: other, parent_recording: root)
    create_direct_access_recording(actor: @folder_admin, role: :admin, parent_recording: @folder)
    create_direct_access_recording(actor: @other_admin, role: :admin, parent_recording: @other)
  end

  test "a two-node cycle returns reviewers without hanging" do
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_recordings
      SET parent_recording_id = #{connection.quote(@other.id)}
      WHERE id = #{connection.quote(@folder.id)}
    SQL
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_recordings
      SET parent_recording_id = #{connection.quote(@folder.id)}
      WHERE id = #{connection.quote(@other.id)}
    SQL

    folder = RecordingStudio::Recording.find(@folder.id)
    assert_raises(RecordingStudio::TreeWalkError) { folder.self_and_ancestors }

    reviewers = Timeout.timeout(5) do
      RecordingStudioAccessible::AccessRequestReviewers.for(folder)
    end

    assert_equal [@folder_admin.id], reviewers.map(&:id)
  end

  private

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end
end
