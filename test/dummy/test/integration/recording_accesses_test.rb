require_relative "../test_helper"
require "cgi"

class RecordingAccessesTest < ActionDispatch::IntegrationTest
  setup do
    ActionMailer::Base.deliveries.clear

    @admin = create_user("admin@admin.com")
    @editor = create_user("editor@admin.com")
    @viewer = create_user("viewer@admin.com")
    @new_user = create_user("new_user@admin.com")

    workspace = Workspace.create!(name: "Integration Workspace")
    @root_recording = create_root_recording(workspace)

    folder = Folder.create!(
      workspace: workspace,
      name: "Client onboarding",
      summary: "Folder-level access",
      position: 0
    )

    @folder_recording = create_child_recording(recordable: folder, parent_recording: @root_recording)

    grant_access(@admin, :admin, @root_recording)
    grant_access(@editor, :edit, @root_recording)
    grant_access(@viewer, :view, @root_recording)
  end

  test "admin can view the recording access page with the blank engine layout" do
    sign_in @admin

    get root_recording_accesses_path

    assert_response :success
    assert_match %r{<html[^>]*data-theme="rounded"}, @response.body
    assert_includes @response.body, 'aria-label="Page navigation"'
    assert_includes @response.body, "Manage access"
    assert_includes @response.body, "Integration Workspace"
    assert_includes @response.body, @editor.email
    assert_includes @response.body, "+ Access"
    assert_manage_access_actions([ "+ Access" ])
    assert_manage_access_registered_once
    add_access = manage_access_row_action("+ Access")
    assert_nil add_access.at_css("svg")
    assert_nil add_access.at_css(".fp-button__count")
    refute_includes @response.body, "Access requests"
    assert_includes add_access["href"], recording_studio_accessible.new_recording_access_path(@root_recording)
    assert_includes @response.body, @admin.email
    assert_includes @response.body, "Integration Workspace"
    assert_manage_access_section_heading("People with direct access")
    refute_includes @response.body, "Access granted here"
    refute_includes @response.body, "No one has direct access yet"
    refute_includes @response.body, "No direct access yet"
    refute_includes @response.body, "Direct access entries granted on this recording"
    refute_includes @response.body, "<table"
    refute_includes @response.body, ">Who<"
    refute_includes @response.body, ">Type<"
    refute_includes @response.body, ">Role<"
    assert_includes @response.body, "Edit"
    assert_includes @response.body, "flat-pack--button-dropdown"
    assert_includes @response.body, 'aria-label="Access actions"'

    editor_access_recording_id = direct_access_recording_for(@editor).id
    expected_remove_action = recording_studio_accessible.recording_access_path(@root_recording, editor_access_recording_id)

    expected_roles = { @admin => "Admin", @editor => "Edit", @viewer => "View" }
    expected_roles.each do |person, role|
      row = people_access_row(person.email)
      assert_equal "li", row.name
      assert_includes row.at_css(".fp-list-item-title").text, person.email
      subtitle = row.at_css(".fp-list-item-subtitle").text
      assert_includes subtitle, role
      refute_includes subtitle, person.email
    end

    remove_form = Nokogiri::HTML(@response.body).at_css(%(form[id="remove-access-form-#{editor_access_recording_id}"]))
    assert_equal "span", remove_form.parent.name

    assert_includes @response.body, %Q(form="remove-access-form-#{editor_access_recording_id}")
    assert_includes @response.body, ">Remove access<"
    assert_includes @response.body, %Q(<form id="remove-access-form-#{editor_access_recording_id}" class="hidden" action="#{expected_remove_action})
    assert_includes @response.body, %(name="_method" value="delete")
    refute_includes @response.body, "Main navigation"
    refute_includes @response.body, "Sign out"
    refute_includes @response.body, "Other people with access"
    refute_includes @response.body, "other-people-with-access"
    refute_includes @response.body, "Access point"
    assert_people_list_in_first_column(people_list_for(@editor.email))
  end

  test "manage access lists only user rows by default while other grants still authorize" do
    machine = Workspace.create!(name: "Hidden Machine Workspace")
    grant_access(machine, :view, @root_recording)

    sign_in @admin
    get root_recording_accesses_path

    assert_response :success
    assert_includes @response.body, @editor.email
    refute_includes @response.body, machine.name
    assert RecordingStudioAccessible.authorized?(actor: machine, recording: @root_recording, role: :view)

    get recording_accesses_path

    assert_response :success
    assert_includes @response.body, @admin.email
    refute_includes @response.body, machine.name
    assert RecordingStudioAccessible.authorized?(actor: machine, recording: @folder_recording, role: :view)
  end

  test "manage access lists extra actor types when the host overrides the list" do
    previous_listed = RecordingStudioAccessible.configuration.access_management_listed_actor_types
    machine = Workspace.create!(name: "Shown Machine Workspace")
    grant_access(machine, :view, @root_recording)
    RecordingStudioAccessible.configuration.access_management_listed_actor_types = %w[User Workspace]

    sign_in @admin
    get root_recording_accesses_path

    assert_response :success
    assert_includes @response.body, @editor.email
    assert_includes @response.body, machine.name
  ensure
    RecordingStudioAccessible.configuration.access_management_listed_actor_types = previous_listed
  end

  test "folder recording access page is available when the recordable has opted in" do
    sign_in @admin

    get recording_accesses_path

    assert_response :success
    assert_includes @response.body, "Client onboarding"
    assert_manage_access_section_heading("People with direct access")
    refute_includes @response.body, "Access granted here"
    assert_manage_access_empty_line("No one has direct access yet")
    refute_includes @response.body, "People below get access from"
    refute_includes @response.body, "No direct access yet"
    assert_manage_access_section_heading("Other people with access")
    assert_includes @response.body, "Access granted elsewhere"
    refute_includes @response.body, ">Actions<"
    assert_includes @response.body, 'aria-label="Access point actions"'
    assert_includes @response.body, "Manage access"
    inherited = people_access_row(@admin.email)
    assert_equal "li", inherited.name
    assert_includes inherited.at_css(".fp-list-item-subtitle").text, "Integration Workspace"

    expected_folder_index_path = recording_studio_accessible.recording_accesses_path(@folder_recording, back_url: "/", anchor_url: "/")
    expected_manage_access_path = recording_studio_accessible.recording_accesses_path(
      @root_recording,
      back_url: expected_folder_index_path,
      anchor_url: "/"
    )
    assert_includes @response.body, "href=\"#{CGI.escapeHTML(expected_manage_access_path)}\""
    inherited_list = people_list_for(@admin.email)
    assert_people_list_in_first_column(inherited_list)
    assert_inherited_heading_outside_list_card(inherited_list)
    assert_manage_access_empty_line("No one has direct access yet")

    post recording_accesses_path, params: {
      access: {
        email: @new_user.email,
        role: "view"
      }
    }

    assert_response :redirect
  end

  test "manage access empty state without inherited rows is one line" do
    workspace = Workspace.create!(name: "Launch plan")
    recording = create_root_recording(workspace)
    previous = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    sign_in @admin

    get "/recording_studio_accessible/recordings/#{recording.id}/accesses"

    assert_response :success
    assert_includes @response.body, "Manage access"
    assert_includes @response.body, "Launch plan"
    assert_manage_access_section_heading("People with direct access")
    refute_includes @response.body, "Access granted here"
    assert_manage_access_empty_line("No one has direct access yet")
    refute_includes @response.body, "People below get access from"
    refute_includes @response.body, "Other people with access"
    refute_includes @response.body, "No direct access yet"
    assert_select "#other-people-with-access", count: 0
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = previous
  end

  test "a frame request uses the same section hierarchy" do
    sign_in @admin

    get recording_accesses_path, headers: { "Turbo-Frame" => "demo-access-editor-screen" }

    assert_response :success
    assert_select "turbo-frame#demo-access-editor-screen [data-fp-screen][data-title='Manage access']"
    assert_manage_access_section_heading("People with direct access")
    assert_manage_access_section_heading("Other people with access")
    assert_manage_access_empty_line("No one has direct access yet")
    refute_includes @response.body, "Access granted here"
    refute_includes @response.body, "People below get access from"
    refute_includes @response.body, "No direct access yet"
    refute_includes @response.body, "<html"
  end

  test "manage access wraps direct and inherited people lists in first-column cards" do
    sign_in @admin

    direct_people = [
      create_user("direct-one@admin.com"),
      create_user("direct-two@admin.com"),
      create_user("direct-three@admin.com")
    ]
    direct_people.each { |person| grant_access(person, :view, @folder_recording) }

    get recording_accesses_path

    assert_response :success
    assert_manage_access_section_heading("People with direct access")
    refute_includes @response.body, "Access granted here"
    refute_includes @response.body, "No one has direct access yet"
    refute_includes @response.body, "No direct access yet"

    direct_list = people_list_for(direct_people.first.email)
    inherited_list = people_list_for(@admin.email)
    refute_equal direct_list, inherited_list

    direct_people.each do |person|
      assert_includes direct_list.text, person.email
    end
    assert_equal 3, direct_list.css("li[role='listitem']").size

    [ @admin, @editor, @viewer ].each do |person|
      assert_includes inherited_list.text, person.email
    end
    assert_operator inherited_list.css("li[role='listitem']").size, :>=, 2

    assert_people_list_in_first_column(direct_list)
    assert_people_list_in_first_column(inherited_list)
    assert_inherited_heading_outside_list_card(inherited_list)
  end

  test "recording access page anchor falls back to back_url when anchor_url is missing" do
    sign_in @admin

    get recording_accesses_path, params: { back_url: "/users/#{@admin.id}" }, headers: { "Referer" => "/users/#{@viewer.id}" }

    assert_response :success
    assert_includes @response.body, "href=\"/users/#{@admin.id}\""
    refute_includes @response.body, "href=\"/users/#{@viewer.id}\""
  end

  test "recording access page anchor prefers anchor_url param" do
    sign_in @admin

    get recording_accesses_path, params: {
      back_url: "/users/#{@admin.id}",
      anchor_url: "/#workspace-access"
    }

    assert_response :success
    assert_includes @response.body, 'aria-label="Close"'
    assert_includes @response.body, 'href="/#workspace-access"'
    refute_includes @response.body, "href=\"/users/#{@admin.id}\""
  end

  test "recording access page rejects unsafe navigation params" do
    sign_in @admin

    get recording_accesses_path, params: {
      back_url: "https://evil.example/users/#{@admin.id}",
      anchor_url: "javascript:alert(1)"
    }

    assert_response :success
    assert_includes @response.body, 'aria-label="Close"'
    assert_includes @response.body, 'href="/"'
    refute_match(/href="[^"]*evil\.example/i, @response.body)
    refute_match(/href="javascript:/i, @response.body)
  end

  test "manage access badges only this recording's pending access requests" do
    sign_in @admin

    pending = RecordingStudioAccessible.request_access(
      recording: @root_recording, actor: @new_user, message: "Need the workspace"
    )
    assert pending.success?, pending.error

    elsewhere = RecordingStudioAccessible.request_access(
      recording: @folder_recording, actor: create_user("folder-requester@admin.com"), message: "Need the folder"
    )
    assert elsewhere.success?, elsewhere.error

    approved = RecordingStudioAccessible.request_access(
      recording: @root_recording, actor: create_user("approved-requester@admin.com"), message: "Already reviewed"
    )
    assert approved.success?, approved.error
    decision = RecordingStudioAccessible.approve_access_request(
      request_recording: approved.value, manager_actor: @admin, role: "view"
    )
    assert decision.success?, decision.error

    get root_recording_accesses_path

    assert_response :success
    assert_manage_access_actions([ "+ Access", "Access requests" ])
    assert_manage_access_registered_once
    requests = manage_access_row_action("Access requests")
    assert_manage_access_pending_badge(requests, "1")
    assert_nil manage_access_row_action("+ Access").at_css(".fp-button__count")
    assert_includes requests["href"], recording_studio_accessible.recording_access_requests_path(@root_recording)

    get recording_accesses_path

    assert_response :success
    assert_manage_access_actions([ "+ Access", "Access requests" ])
  end

  test "manage access shows add and requests in the row and the phone menu" do
    sign_in @admin

    pending = RecordingStudioAccessible.request_access(
      recording: @root_recording, actor: @new_user, message: "Need the workspace"
    )
    assert pending.success?, pending.error

    get root_recording_accesses_path

    assert_response :success
    assert_manage_access_actions([ "+ Access", "Access requests" ])
    add_access = manage_access_row_action("+ Access")
    requests = manage_access_menu_action("Access requests")
    assert_manage_access_pending_badge(requests, "1")
    assert_includes add_access["class"].to_s, "fp-button"
    assert_includes requests["class"].to_s, "fp-menu-row"
    assert_includes add_access["href"], recording_studio_accessible.new_recording_access_path(@root_recording)
    assert_includes requests["href"], recording_studio_accessible.recording_access_requests_path(@root_recording)
    assert_includes @response.body, "@media (min-width: 768px)"
    assert_includes @response.body, "data-collapse-at=\"768\""
  end

  test "recording access page add access links preserve stable back_url and anchor_url" do
    sign_in @admin

    origin = "/#workspace-access"

    get root_recording_accesses_path, params: { back_url: origin, anchor_url: origin }

    assert_response :success

    assert_includes @response.body, %Q(href="#{recording_studio_accessible.new_recording_access_path(@root_recording)})
    assert_includes @response.body, "back_url=#{CGI.escape(recording_studio_accessible.recording_accesses_path(@root_recording, back_url: origin, anchor_url: origin))}"
    assert_includes @response.body, "anchor_url=#{CGI.escape(origin)}"
  end

  test "admin can view the new access page" do
    sign_in @admin

    get "#{root_recording_accesses_path}/new"

    assert_response :success
    assert_includes @response.body, "Share access"
    assert_includes @response.body, "Give access"
    assert_includes @response.body, 'name="access[role]"'
    assert_includes @response.body, 'value="view"'
    assert_includes @response.body, 'value="edit"'
    assert_includes @response.body, 'value="admin"'
    assert_includes @response.body, "max-w-xl"
    assert_select "form .pt-6 button[type=submit]", text: "Give access"
    refute_includes @response.body, "fp-card"
    %w[view edit admin].each do |role|
      assert_select "input[type=radio][name='access[role]'][value=?]", role do |inputs|
        assert_select inputs.first.parent, "svg"
      end
    end
    assert_includes @response.body, "User email"
    assert_includes @response.body, 'placeholder="email@example.com"'
    refute_includes @response.body, "Select an actor"
    refute_includes @response.body, "<h2>Recording</h2>"
  end

  test "new access page anchor uses anchor_url param" do
    sign_in @admin

    back_url = "#{root_recording_accesses_path}?back_url=/"
    anchor_url = "/#workspace-access"

    get "#{root_recording_accesses_path}/new", params: {
      back_url: back_url,
      anchor_url: anchor_url
    }, headers: { "Referer" => "#{root_recording_accesses_path}/new" }

    assert_response :success
    assert_includes @response.body, 'aria-label="Close"'
    assert_includes @response.body, "href=\"#{anchor_url}\""
  end

  test "admin can view the edit access page" do
    sign_in @admin

    access_id = direct_access_recording_for(@editor).id

    get "#{root_recording_accesses_path}/#{access_id}/edit"

    assert_response :success
    assert_includes @response.body, "Edit access"
    assert_includes @response.body, @editor.email
    assert_includes @response.body, "Update access"
    assert_includes @response.body, "max-w-xl"
    refute_includes @response.body, "fp-card"
    assert_select "form .pt-6 button[type=submit]", text: "Update access"
    refute_includes @response.body, "Edit role"
    refute_includes @response.body, "Change the role or delete this direct access entry"
    refute_includes @response.body, "<h2>Recording</h2>"
  end

  test "non-admin access managers are forbidden" do
    [ @viewer, @editor ].each do |person|
      sign_in person

      get root_recording_accesses_path

      assert_response :forbidden
      refute_includes @response.body, "+ Access"
    end

    sign_in @viewer
    post root_recording_accesses_path, params: {
      access: {
        email: @new_user.email,
        role: "view"
      }
    }

    assert_response :forbidden
  end

  test "admin can add, edit, and remove direct access" do
    sign_in @admin

    post root_recording_accesses_path, params: {
      access: {
        email: @new_user.email,
        role: "view"
      }
    }

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_includes @response.body, @new_user.email

    access_recording = direct_access_recording_for(@new_user)
    refute_nil access_recording
    assert_equal "view", access_recording.recordable.role

    patch "#{root_recording_accesses_path}/#{access_recording.id}", params: {
      access: {
        role: "edit"
      }
    }

    assert_response :redirect
    assert_equal 1, direct_access_recordings_for(@new_user).count
    assert_equal "edit", direct_access_recording_for(@new_user).recordable.role

    access_id = direct_access_recording_for(@editor).id
    access_record_id = direct_access_recording_for(@editor).recordable.id

    delete "#{root_recording_accesses_path}/#{access_id}"

    assert_response :redirect
    follow_redirect!
    assert_includes @response.body, "Access removed."
    assert_nil direct_access_recording_for(@editor)
    assert_nil RecordingStudio::Recording.unscoped.find_by(id: access_id)
    assert_nil RecordingStudio::Access.find_by(id: access_record_id)
  end

  test "removing the last admin flashes last_admin copy and keeps the grant" do
    sign_in @admin

    admin_access_id = direct_access_recording_for(@admin).id
    delete "#{root_recording_accesses_path}/#{admin_access_id}"

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal "Add another admin before removing the last one.", flash[:alert]
    assert_includes @response.body, "Add another admin before removing the last one."
    refute_nil direct_access_recording_for(@admin)
  end

  test "admin can invite an unknown email without creating a user or access grant" do
    sign_in @admin

    assert_no_difference -> { User.count } do
      assert_no_difference -> { RecordingStudio::Access.count } do
        assert_difference -> { RecordingStudioAccessible::AccessInvitation.count }, 1 do
          post root_recording_accesses_path, params: {
            access: {
              email: "missing@example.com",
              role: "view"
            }
          }
        end
      end
    end

    assert_response :redirect
    assert_equal "Invitation sent.", flash[:notice]
    follow_redirect!
    assert_includes @response.body, "Invitation sent."
    assert_includes @response.body, "missing@example.com"
    assert_includes @response.body, "Pending invitation"
    invitation_row = people_access_row("missing@example.com")
    assert_includes invitation_row.at_css(".fp-list-item-title").text, "missing@example.com"
    subtitle = invitation_row.at_css(".fp-list-item-subtitle").text
    refute_includes subtitle, "missing@example.com"
    assert_includes subtitle, "Pending invitation"
    assert_includes subtitle, "View"
    assert_includes @response.body, "Resend"
    assert_includes @response.body, "Cancel invitation"
    refute_includes @response.body, "Access granted to missing@example.com"

    assert_nil User.find_by(email: "missing@example.com")
    invitation = RecordingStudioAccessible::AccessInvitation.find_by!(email: "missing@example.com")
    assert_nil invitation.accepted_at
    assert_nil invitation.revoked_at
    assert_equal "view", invitation.role

    delivery = ActionMailer::Base.deliveries.last
    refute_nil delivery
    assert_equal ["missing@example.com"], delivery.to
    assert_equal "You were invited to Integration Workspace", delivery.subject
    assert_includes delivery.body.encoded, "Accept the invitation"
    assert_match %r{access_invitations/[A-Za-z0-9_-]{20,}}, delivery.body.encoded
    refute_includes delivery.body.encoded, "You were given access"
    refute_includes delivery.subject.to_s, "You were given access"
  end

  test "failed invitation delivery stays visible and resend can succeed" do
    sign_in @admin
    configuration = RecordingStudioAccessible.configuration
    previous = configuration.access_invitation_notifier
    configuration.access_invitation_notifier = ->(**) { false }

    assert_difference -> { RecordingStudioAccessible::AccessInvitation.count }, 1 do
      post root_recording_accesses_path, params: {
        access: { email: "undelivered@example.com", role: "view" }
      }
    end

    assert_response :unprocessable_entity
    assert_equal "Invitation could not be sent.", flash[:alert]
    assert_nil flash[:notice]
    assert_includes @response.body, "Invitation could not be sent."
    refute_includes @response.body, "Invitation sent."
    invitation = RecordingStudioAccessible::AccessInvitation.find_by!(email: "undelivered@example.com")

    configuration.access_invitation_notifier = previous
    assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
      post "#{root_recording_accesses_path.sub(%r{/accesses\z}, "")}/access_invitations/#{invitation.id}/resend"
    end

    assert_response :redirect
    assert_equal "Invitation sent.", flash[:notice]
    follow_redirect!
    assert_includes @response.body, "Invitation sent."
    assert_includes @response.body, "Pending invitation"
    assert_equal invitation.id, RecordingStudioAccessible::AccessInvitation.find_by!(email: "undelivered@example.com").id
  ensure
    configuration.access_invitation_notifier = previous
  end

  test "granting access deduplicates pre-existing direct grants for the same actor" do
    sign_in @admin

    stale_duplicate = grant_access(@new_user, :view, @root_recording)
    source_user = create_user("legacy-duplicate-source@example.com")
    second_recording = grant_access(source_user, :edit, @root_recording)
    connection = ActiveRecord::Base.connection
    connection.execute(<<~SQL.squish)
      UPDATE recording_studio_accesses
      SET actor_type = #{connection.quote(@new_user.class.base_class.name)}, actor_id = #{connection.quote(@new_user.id)}
      WHERE id = #{connection.quote(second_recording.recordable_id)}
    SQL

    assert_equal 2, direct_access_recordings_for(@new_user).count

    post root_recording_accesses_path, params: {
      access: {
        email: @new_user.email,
        role: "admin"
      }
    }

    assert_response :redirect

    remaining_recordings = direct_access_recordings_for(@new_user)
    assert_equal 1, remaining_recordings.count
    assert_equal "admin", remaining_recordings.first.recordable.role

    assert_nil RecordingStudio::Recording.unscoped.find_by(id: stale_duplicate.id)
    assert_nil RecordingStudio::Access.find_by(id: stale_duplicate.recordable_id)
  end

  test "admin can still surface a configured missing-user error" do
    sign_in @admin

    assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
      with_missing_actor_handler(lambda do |email:, **|
          RecordingStudioAccessible::MissingActorResolution.invalid(
            error: "Resolve #{email} before granting access"
          )
        end) do
        post root_recording_accesses_path, params: {
          access: {
            email: "invited@example.com",
            role: "view"
          }
        }
      end
    end

    assert_response :unprocessable_entity
    assert_includes @response.body, "Resolve invited@example.com before granting access"
    assert_nil User.find_by(email: "invited@example.com")
  end

  test "admin can be redirected into a host-app resolution flow" do
    sign_in @admin

    assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
      with_missing_actor_handler(lambda do |controller:, email:, **|
          {
            status: :requires_resolution,
            location: controller.main_app.user_path(@admin),
            alert: "Resolve #{email} before granting access"
          }
        end) do
        post root_recording_accesses_path, params: {
          access: {
            email: "needs-resolution@example.com",
            role: "view"
          }
        }
      end
    end

    assert_response :redirect
    assert_redirected_to "/users/#{@admin.id}"
    follow_redirect!
    assert_includes @response.body, @admin.email
    assert_nil User.find_by(email: "needs-resolution@example.com")
  end

  test "custom invited missing-actor handler stores nothing" do
    sign_in @admin

    assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
      assert_no_difference -> { User.count } do
        assert_no_difference -> { RecordingStudio::Access.count } do
          with_missing_actor_handler(lambda do |**|
            RecordingStudioAccessible::MissingActorResolution.invited(notice: "Sent from the host app.")
          end) do
            post root_recording_accesses_path, params: {
              access: {
                email: "handed-off@example.com",
                role: "view"
              }
            }
          end
        end
      end
    end

    assert_response :redirect
    assert_equal "Sent from the host app.", flash[:notice]
    assert_nil User.find_by(email: "handed-off@example.com")
    assert_empty ActionMailer::Base.deliveries
  end

  test "missing actor resolution rejects external redirect locations" do
    sign_in @admin

    assert_no_difference -> { RecordingStudioAccessible::AccessInvitation.count } do
      with_missing_actor_handler(lambda do |email:, **|
          {
            status: :requires_resolution,
            location: "https://evil.example/resolve?email=#{email}",
            alert: "Resolve #{email} before granting access"
          }
        end) do
        post root_recording_accesses_path, params: {
          access: {
            email: "external-resolution@example.com",
            role: "view"
          }
        }
      end
    end

    assert_response :redirect
    assert_redirected_to recording_studio_accessible.recording_accesses_path(
      @root_recording,
      back_url: "/",
      anchor_url: "/"
    )
    refute_includes @response.location, "evil.example"
    assert_nil User.find_by(email: "external-resolution@example.com")
  end

  private

  def with_missing_actor_handler(handler)
    previous_handler = RecordingStudioAccessible.configuration.access_management_missing_actor_handler
    RecordingStudioAccessible.configuration.access_management_missing_actor_handler = handler
    yield
  ensure
    RecordingStudioAccessible.configuration.access_management_missing_actor_handler = previous_handler
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end

  def grant_access(user, role, parent_recording, root_recording = parent_recording)
    create_direct_access_recording(actor: user, role: role, parent_recording: parent_recording)
  end

  def recording_accesses_path
    "/recording_studio_accessible/recordings/#{@folder_recording.id}/accesses"
  end

  def root_recording_accesses_path
    "/recording_studio_accessible/recordings/#{@root_recording.id}/accesses"
  end

  def direct_access_recordings_for(user)
    RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(@root_recording)
                                                .select { |recording| recording.recordable.actor == user }
  end

  def direct_access_recording_for(user)
    direct_access_recordings_for(user).first
  end

  def top_nav_right
    Nokogiri::HTML(@response.body).at_css(".fp-top-nav__right") ||
      flunk("expected the top nav right slot")
  end

  def manage_access_action_label(link)
    copy = Nokogiri::HTML.fragment(link.to_html).child
    copy.css(".fp-button__count, .sr-only").remove
    copy.text.squish
  end

  def assert_manage_access_pending_badge(link, count)
    chip = link.at_css(".fp-button__count")
    assert chip, "expected a pending count on Access requests"
    assert_equal count, chip.text.squish
    assert_equal "true", chip["aria-hidden"]
    assert_includes chip["class"].to_s, "badge-danger-background-color"
    refute_includes chip["class"].to_s, "badge-default-background-color"
    assert_includes link.at_css(".sr-only").text, "#{count} pending"
  end

  def manage_access_row_action(label)
    row = top_nav_right.at_css(".fp-button-group-menu__row") ||
      flunk("expected the button group row")
    row.css("a").find { |link| link.text.squish.include?(label) } ||
      flunk("expected #{label} in the button group row")
  end

  def manage_access_menu_action(label)
    panel = top_nav_right.at_css(".fp-button-group-menu__panel") ||
      flunk("expected the button group menu")
    panel.css("a.fp-menu-row").find { |link| link.text.squish.include?(label) } ||
      flunk("expected #{label} in the button group menu")
  end

  def assert_manage_access_registered_once
    groups = Nokogiri::HTML(@response.body).css(".fp-button-group-menu")
    assert_equal 1, groups.size, "expected the layout to draw the registered actions once"
    assert groups.first.ancestors.any? { |node| node["class"].to_s.split.include?("fp-top-nav__right") }
  end

  def assert_manage_access_actions(labels)
    menu = top_nav_right.at_css(".fp-button-group-menu") ||
      flunk("expected the collapsing button group")
    assert_equal "768", menu["data-collapse-at"]
    assert menu.at_css(".fp-button-group-menu__trigger")
    assert_nil menu.at_css(".fp-button-group__overflow")

    row_links = menu.at_css(".fp-button-group-menu__row").css("a")
    row_labels = row_links.map { |link| manage_access_action_label(link) }
    panel_labels = menu.at_css(".fp-button-group-menu__panel").css("a.fp-menu-row").map { |link| manage_access_action_label(link) }

    assert_equal labels, row_labels
    assert_equal labels, panel_labels
    row_links.each { |link| assert_equal "ghost", link["data-fp-style"] }
  end

  def people_access_row(email)
    Nokogiri::HTML(@response.body).css("li[role='listitem']").find { |row| row.text.include?(email) } ||
      flunk("expected a people-with-access row for #{email}")
  end

  def people_list_for(email)
    Nokogiri::HTML(@response.body).css("ul.flat-pack-list-divided").find { |list| list.text.include?(email) } ||
      flunk("expected a people list containing #{email}")
  end

  def assert_people_list_in_first_column(list)
    assert_includes list["class"].to_s, "flat-pack-list-divided"

    card = list.ancestors.find { |node| node["class"].to_s.split.include?("fp-card") }
    assert card, "expected the people list inside a card"
    classes = card["class"].to_s.split
    assert_includes classes, "border"
    assert_includes classes, "border-[var(--card-border-color)]"
    refute_includes classes, "border-2"
    assert_equal "none", card["data-fp-card-padding"]

    column = manage_access_section_column(card)
    assert_equal [ column ], column.parent.element_children.to_a
    assert column.at_css("[role='separator']"), "expected the divider in the same column as the list"
    assert column.at_css("h2"), "expected the heading in the same column as the list"
  end

  def manage_access_section_column(node)
    column = node.ancestors.find { |ancestor| ancestor["class"].to_s.split.include?("fp-grid__item") }
    assert column, "expected the section in a grid column"
    grid_classes = column.parent["class"].to_s.split
    assert_includes grid_classes, "grid"
    assert_includes grid_classes, "grid-cols-1"
    assert_includes grid_classes, "md:grid-cols-2"
    column
  end

  def assert_inherited_heading_outside_list_card(list)
    heading = Nokogiri::HTML(@response.body).at_css("#other-people-with-access")
    assert heading, "expected the other-people heading"
    card = list.ancestors.find { |node| node["class"].to_s.split.include?("fp-card") }
    refute_includes heading.ancestors, card
  end

  def assert_manage_access_section_heading(title)
    heading = Nokogiri::HTML(@response.body).css("h2").find { |node| node.text.squish == title }
    assert heading, "expected an h2 for #{title}"
    assert_includes heading["class"].to_s.split, "fp-heading--xl"
    page_title = Nokogiri::HTML(@response.body).at_css("h1")
    refute_includes page_title["class"].to_s.split, "fp-heading--xl" if page_title
    column = manage_access_section_column(heading)
    rule = column.at_css("[role='separator']")
    assert rule, "expected a divider in the same column as #{title}"
    assert_equal title, rule.xpath("following::h2").first.text.squish
  end

  def assert_manage_access_empty_line(text)
    line = Nokogiri::HTML(@response.body).css("p").find { |node| node.text.squish == text }
    assert line, "expected the empty line #{text}"
    assert_includes line["class"].to_s, "fp-type-body"
    assert_includes line["class"].to_s, "text-[var(--surface-muted-content-color)]"
    refute line.ancestors.any? { |node| node["class"].to_s.split.include?("fp-card") }
    assert_nil line.at_css("a, button")
    column = manage_access_section_column(line)
    assert column.at_css("[role='separator']"), "expected the divider in the same column as the empty line"
  end
end
