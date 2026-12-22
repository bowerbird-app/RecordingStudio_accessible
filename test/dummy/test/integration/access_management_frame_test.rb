# frozen_string_literal: true

require_relative "../test_helper"

class AccessManagementFrameTest < ActionDispatch::IntegrationTest
  FRAME_ID = "demo-access-editor-screen"

  setup do
    ActionMailer::Base.deliveries.clear

    @admin = create_user("frame-admin@admin.com")
    @editor = create_user("frame-editor@admin.com")
    @viewer = create_user("frame-viewer@admin.com")
    @new_user = create_user("frame-new@admin.com")

    workspace = Workspace.create!(name: "Frame Workspace")
    @root_recording = create_root_recording(workspace)
    grant_access(@admin, :admin, @root_recording)
    grant_access(@editor, :edit, @root_recording)
    grant_access(@viewer, :view, @root_recording)
  end

  test "the full page still renders the layout and the half-width lists" do
    sign_in @admin

    get root_recording_accesses_path

    assert_response :success
    assert_includes @response.body, 'aria-label="Page navigation"'
    assert_includes @response.body, "Manage access"
    assert_select "turbo-frame", count: 0
    refute_includes @response.body, "flat-pack--modal"
    assert_people_list_in_two_column_grid(people_list_for(@editor.email))
    add = css_select("a").find { |node| node.text.include?("+ Access") }
    assert_nil add["data-turbo-frame"]
    assert_nil add["data-fp-nav"]
    edit = css_select("a").find { |node| node.text.squish == "Edit" }
    assert_nil edit["data-fp-nav"]
  end

  test "a turbo frame request renders manage access without the page layout" do
    sign_in @admin

    get root_recording_accesses_path, headers: frame_headers

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen][data-title='Manage access']"
    assert_select "turbo-frame##{FRAME_ID}", text: /#{Regexp.escape(@editor.email)}/
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] .fp-button-group-menu", count: 1
    assert_select "turbo-frame##{FRAME_ID} .fp-button-group-menu", count: 1
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] .fp-button-group-menu__row.fp-button-group--outlined[data-fp-style=default]"
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] [data-variant=joined]", count: 0
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[data-fp-style=ghost].fp-control-size-sm", text: "+ Access"
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[data-fp-style=primary]", count: 0
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[data-fp-style=secondary]", count: 0
    refute_includes css_select("turbo-frame##{FRAME_ID} [data-fp-screen]").first.children.reject { |node|
      node["data-fp-screen-header-actions"]
    }.map(&:text).join, "+ Access"
    registered = request.env[FlatPack::PageNavRegistryHelper::REQUEST_KEY].items
    assert_equal 1, registered.size
    add = registered.find { |item| item.label == "+ Access" }
    assert add, "expected + Access to stay registered"
    assert_equal :secondary, add.role
    assert_equal FRAME_ID, add.data[:turbo_frame]
    assert_equal "push", add.data[:fp_nav]
    add_link = css_select("turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a").find { |node| node.text.include?("+ Access") }
    assert_equal "push", add_link["data-fp-nav"]
    edit = css_select("turbo-frame##{FRAME_ID} a").find { |node| node.text.squish == "Edit" }
    assert_equal FRAME_ID, edit["data-turbo-frame"]
    assert_equal "push", edit["data-fp-nav"]
    assert_select "turbo-frame##{FRAME_ID} [data-recording-studio-accessible-people-list]"
    assert_people_list_full_width(people_list_for(@editor.email))
    assert_select "turbo-frame##{FRAME_ID} img[onload*='flat-pack--navigable']"
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[aria-label='Back']", count: 0
    refute_includes response.body, "data-recording-studio-default-layout"
    refute_includes response.body, "<html"
    refute_includes response.body, "flat-pack--modal"
    refute_includes response.body, "data-modal-id"
    refute_includes response.body, 'aria-label="Page navigation"'
    remove = css_select("turbo-frame##{FRAME_ID} form[id^='remove-access-form']").first
    assert_nil remove["data-turbo"]
  end

  test "a browser turbo stream accept still returns the html frame" do
    sign_in @admin

    get root_recording_accesses_path, headers: frame_headers(stream: true)

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen][data-title='Manage access']"
  end

  test "add, role change, remove, and invite stay inside the frame" do
    sign_in @admin

    get "#{root_recording_accesses_path}/new", headers: frame_headers

    assert_response :success
    assert_modal_access_form("Share access")
    refute_includes response.body, "<html"

    post root_recording_accesses_path, params: { access: { email: "", role: "view" } }, headers: frame_headers

    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_modal_access_form("Share access")
    assert_includes response.body, "User is required"
    refute_includes response.body, "<html"

    post root_recording_accesses_path,
         params: { access: { email: @new_user.email, role: "view" } },
         headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_select "turbo-frame##{FRAME_ID}", text: /#{Regexp.escape(@new_user.email)}/
    assert_select "turbo-frame##{FRAME_ID} [data-recording-studio-accessible-people-list]"
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[aria-label='Back']", count: 0
    refute_includes response.body, "<html"
    assert_equal "view", direct_access_recording_for(@new_user).recordable.role

    access_recording = direct_access_recording_for(@new_user)
    get "#{root_recording_accesses_path}/#{access_recording.id}/edit", headers: frame_headers

    assert_modal_access_form("Edit access")
    refute_includes response.body, "<html"

    patch "#{root_recording_accesses_path}/#{access_recording.id}",
          params: { access: { role: "edit" } },
          headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_equal "edit", direct_access_recording_for(@new_user).recordable.role
    assert_select "turbo-frame##{FRAME_ID}", text: /Edit/
    assert_select "turbo-frame##{FRAME_ID} [data-recording-studio-accessible-people-list]"
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[aria-label='Back']", count: 0
    refute_includes response.body, "<html"

    patch "#{root_recording_accesses_path}/#{access_recording.id}",
          params: { access: { role: "nope" } },
          headers: frame_headers

    assert_response :unprocessable_entity
    assert_modal_access_form("Edit access")
    assert_includes response.body, "Role is invalid"
    refute_includes response.body, "<html"

    delete "#{root_recording_accesses_path}/#{access_recording.id}", headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_includes response.body, "Access removed."
    assert_select "turbo-frame##{FRAME_ID}"
    assert_nil direct_access_recording_for(@new_user)
    refute_includes response.body, "<html"

    post root_recording_accesses_path,
         params: { access: { email: "missing-frame@example.com", role: "view" } },
         headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_includes response.body, "Invitation sent."
    assert_select "turbo-frame##{FRAME_ID}", text: /missing-frame@example.com/
    invitation = RecordingStudioAccessible::AccessInvitation.find_by!(email: "missing-frame@example.com")

    post resend_path(invitation), headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_select "turbo-frame##{FRAME_ID}", text: /missing-frame@example.com/
    refute_includes response.body, "<html"

    delete invitation_path(invitation), headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_includes response.body, "Invitation revoked."
    assert_select "turbo-frame##{FRAME_ID}"
    refute_includes response.body, "missing-frame@example.com"
  end

  test "access requests stay inside the frame" do
    sign_in @admin
    pending = RecordingStudioAccessible.request_access(
      recording: @root_recording, actor: @new_user, message: "Need a look"
    )
    assert pending.success?, pending.error

    get root_recording_accesses_path, headers: frame_headers

    slot = css_select("turbo-frame##{FRAME_ID} [data-fp-screen-header-actions]").first
    requests_link = slot.css("a").find { |link| link.text.include?("Access requests") }
    assert requests_link, "expected Access requests in the header actions"
    chip = requests_link.at_css(".fp-button__count")
    assert_equal "1", chip.text.squish
    assert_equal "true", chip["aria-hidden"]
    assert_includes chip["class"].to_s, "badge-danger-background-color"
    refute_includes chip["class"].to_s, "badge-default-background-color"
    assert_includes requests_link.at_css(".sr-only").text, "1 pending"
    assert_nil slot.css("a").find { |link| link.text.include?("+ Access") }.at_css(".fp-button__count")
    requests = request.env[FlatPack::PageNavRegistryHelper::REQUEST_KEY].items.find { |item| item.label == "Access requests" }
    assert requests, "expected Access requests to stay registered"
    assert_equal "1", requests.badge
    assert_equal "1 pending", requests.badge_label
    assert_equal :danger, requests.badge_style
    assert_equal :secondary, requests.role
    assert_equal FRAME_ID, requests.data[:turbo_frame]
    assert_includes requests.href, recording_studio_accessible.recording_access_requests_path(@root_recording)
    assert_includes requests.href, "host_frame=#{FRAME_ID}"

    get recording_studio_accessible.recording_access_requests_path(@root_recording), headers: frame_headers

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "turbo-frame##{FRAME_ID}", text: /#{Regexp.escape(@new_user.email)}/
    assert_select "turbo-frame##{FRAME_ID} a", text: "Manage access"
    review = css_select("turbo-frame##{FRAME_ID} a").find { |node| node.text.squish == "Review" }
    assert_equal FRAME_ID, review["data-turbo-frame"]
    assert_nil review["data-modal-id"]
    assert_includes review["href"], "host_frame=#{FRAME_ID}"
    refute_includes review["href"], "presentation=modal"
    refute_includes response.body, "<html"
    refute_includes response.body, "id=\"access-request-review\""

    get review["href"], headers: frame_headers

    assert_response :success
    assert_select "turbo-frame##{FRAME_ID} form"
    assert_select "turbo-frame##{FRAME_ID} button", text: "Approve"
    form = css_select("turbo-frame##{FRAME_ID} form").first
    assert_nil form["data-turbo"]
    assert_nil form["data-turbo-frame"]

    post form["action"], params: { status: "approved", role: "view", return_to: "list" }, headers: frame_headers

    assert_response :redirect
    follow_redirect!(headers: frame_headers)
    assert_select "turbo-frame##{FRAME_ID}"
    assert_includes response.body, "Request approved."
    refute_includes response.body, "<html"
    assert RecordingStudioAccessible.authorized?(actor: @new_user, recording: @root_recording, role: "view")
  end

  test "an actor who cannot manage access is forbidden in the frame and on the page" do
    sign_in @viewer

    get root_recording_accesses_path
    assert_response :forbidden

    get root_recording_accesses_path, headers: frame_headers
    assert_response :forbidden
    refute_includes response.body, "Manage access"
    refute_includes response.body, "turbo-frame"

    post root_recording_accesses_path,
         params: { access: { email: @new_user.email, role: "view" } },
         headers: frame_headers
    assert_response :forbidden

    get recording_studio_accessible.recording_access_requests_path(@root_recording), headers: frame_headers
    assert_response :forbidden
    refute_includes response.body, "Access requests"
  end

  test "the dummy editor menu opens the host modal and the plain item stays a link" do
    sign_in @admin
    press_kit = PressKit.create!(
      workspace: @root_recording.recordable,
      name: "Frame kit",
      summary: "A kit with an editor modal."
    )
    press_kit_recording = create_child_recording(recordable: press_kit, parent_recording: @root_recording)
    switch_to_root(@root_recording)

    get "/"

    assert_response :success
    plain = css_select("a[role=menuitem]").find { |node| node["data-turbo-frame"].blank? && node.text.include?("Access") }
    modal = css_select("a[role=menuitem][data-modal-id=demo-access-editor]").first
    assert plain
    assert_includes plain["href"], "/recordings/#{@root_recording.id}/accesses"
    assert_nil plain["data-turbo-frame"]
    assert modal
    assert_equal "demo-access-editor-screen", modal["data-turbo-frame"]
    assert_includes modal["href"], "/recordings/#{press_kit_recording.id}/accesses"
    assert_select "turbo-frame#demo-access-editor-screen"
  end

  private

  def assert_modal_access_form(title)
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen][data-title=?]", title
    assert_select "turbo-frame##{FRAME_ID} h1", count: 0
    assert_select "turbo-frame##{FRAME_ID}", text: /#{Regexp.escape(@root_recording.recordable.name)}/
    assert_select "turbo-frame##{FRAME_ID} [data-fp-screen-header-actions] a[aria-label='Back']", count: 0
    assert_select "turbo-frame##{FRAME_ID} a[aria-label='Back']", count: 0
    refute_includes css_select("turbo-frame##{FRAME_ID}").text, "Manage access"
    refute_includes response.body, "chevron-left"
    assert_select "turbo-frame##{FRAME_ID} img[onload*='flat-pack--navigable']"
  end

  def frame_headers(stream: false)
    headers = { "Turbo-Frame" => FRAME_ID }
    headers["Accept"] = if stream
      "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"
    else
      "text/html, application/xhtml+xml"
    end
    headers
  end

  def root_recording_accesses_path
    "/recording_studio_accessible/recordings/#{@root_recording.id}/accesses"
  end

  def resend_path(invitation)
    "/recording_studio_accessible/recordings/#{@root_recording.id}/access_invitations/#{invitation.id}/resend"
  end

  def invitation_path(invitation)
    "/recording_studio_accessible/recordings/#{@root_recording.id}/access_invitations/#{invitation.id}"
  end

  def create_user(email)
    User.find_by(email: email) || User.create!(email: email, password: "Password", password_confirmation: "Password")
  end

  def grant_access(user, role, parent_recording)
    create_direct_access_recording(actor: user, role: role, parent_recording: parent_recording)
  end

  def direct_access_recording_for(user)
    RecordingStudioAccessible::DirectAccessQuery.access_recordings_for(@root_recording)
                                                .find { |recording| recording.recordable.actor == user }
  end

  def people_list_for(email)
    Nokogiri::HTML(@response.body).css("ul.flat-pack-list-divided").find { |list| list.text.include?(email) } ||
      flunk("expected a people list containing #{email}")
  end

  def people_list_grid(list)
    card = list.ancestors.find { |node| node["class"].to_s.split.include?("fp-card") }
    column = card.ancestors.find { |ancestor| ancestor["class"].to_s.split.include?("fp-grid__item") }
    assert column, "expected the people list in a grid column"
    assert_equal [ column ], column.parent.element_children.to_a
    column.parent
  end

  def assert_people_list_in_two_column_grid(list)
    classes = people_list_grid(list)["class"].to_s.split
    assert_includes classes, "md:grid-cols-2"
  end

  def assert_people_list_full_width(list)
    classes = people_list_grid(list)["class"].to_s.split
    assert_includes classes, "grid-cols-1"
    refute_includes classes, "md:grid-cols-2"
  end

  def switch_to_root(root_recording)
    patch "/recording_studio_root_switchable/v1/root_switch?scope=workspaces", params: {
      root_switch: { root_recording_id: root_recording.id, return_to: "/" }
    }

    assert_redirected_to "/"
  end
end
