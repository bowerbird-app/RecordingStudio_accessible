# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [0.71.0] - 2026-12-31

### Changed
- Ruby 3.3.14 (.ruby-version) for CVE-2026-132825.
- Security: lockfile dependency updates. Root: `bootsnap` 1.25.0 → 1.27.1, `jwt` 3.3.0 → 3.6.0, `msgpack` 1.8.4 → 1.8.8, `nokogiri` 1.19.7 → 1.20.0, `omniauth` 2.4.2 → 2.4.3, `puma` 7.2.2 → 7.2.5, `rdoc` 8.1.0 → 8.2.0, `simplecov` 0.22.0 → 1.3.3. Dummy: `bootsnap` 1.25.0 → 1.27.1, `brakeman` 7.1.1 → 8.1.1, `jwt` 3.3.0 → 3.6.0, `kamal` 2.12.0 → 2.13.0, `nokogiri` 1.19.7 → 1.20.0, `omniauth` 2.4.2 → 2.4.3, `puma` 7.2.3 → 7.2.5, `rdoc` 8.1.0 → 8.2.0. Dummy `msgpack` stays at 1.8.7. `hashie` stays at 5.2.0: `omniauth` requires `hashie` `>= 3.5.2` and `snaky_hash` requires `hashie` `>= 0.1.0`, `< 7`, and no advisory requires 6.x.
- Dummy Gemfile pin change, not lockfile-only: `image_processing` `~> 1.2` → `~> 2.0` (major). The dummy lock moves `image_processing` 1.14.0 → 2.3.4 and drops `mini_magick`, `ruby-vips`, and `ffi`. The dummy app does not use image variants.
- Other transitive moves come from the RS gem bumps: `faraday` 2.15.1 → 2.17.0, `net-http` 0.10.0 → 0.11.1, `redis-client` 0.31.0 → 0.32.0, `pretender` 1.0.0 (`recording_studio_user` 0.59), `anonymous_loader` 0.1.5 → 0.1.7, `auth-sanitizer` 0.2.5 → 0.2.7, `snaky_hash` 2.0.9 → 2.0.11, `version_gem` 1.1.17 → 1.1.19. Major lock moves: `simplecov` 0.22.0 → 1.3.3 (root), `brakeman` 7.1.1 → 8.1.1 (dummy), `image_processing` 1.14.0 → 2.3.4 (dummy). `hashie` is not a major move; both locks stay on 5.2.0.
- Development, test, and dummy pins moved to the current Recording Studio and FlatPack tags: `recording_studio` `v7.8.0` → `v7.17.0`, `flat_pack` `v0.3.14` → `v0.5.42`, `recording_studio_trashable` `v1.2.3` → `v1.3.4`, `recording_studio_metrics` `v0.9.2` → `v0.11.1`, `recording_studio_admin` `v2.19.1` → `v2.34.1`, `recording_studio_api` `v1.31.0` → `v1.33.0`, `recording_studio_attachable` `v0.33.2` → `v0.49.2`, `recording_studio_cache` `v0.7.1` → `v0.10.0`, `recording_studio_icons` `v0.4.2` → `v0.5.0`, `recording_studio_logs` `v0.8.2` → `v0.9.0`, `recording_studio_moveable` `v6.0.3` → `v6.1.1`, `recording_studio_user` `v0.38.0` → `v0.59.0`, `recording_studio_root_switchable` `v0.16.1` → `v0.22.1`, `recording_studio_notifications` `v0.19.5` → `v0.32.2`, `recording_studio_mcp` `v0.46.0` → `v0.58.0`, `recording_studio_oauth` `v0.26.0` → `v0.30.0`, and `recording_studio_site_settings` `v0.6.0` → `v0.7.1`. `recording_studio_internationalization` stays at `v0.3.1`. Admin `2.34` needs `recording_studio_orderable` `v0.12.4`, so that git-only companion is now pinned in the root and dummy Gemfiles.

### Upgrade notes
- No Accessible migration. Runtime gemspec dependencies are unchanged: `rails` `~> 8.1.0` and `recording_studio` `>= 7.7.0`, `< 8.0`. Grants, roles, routes, and public helper signatures are unchanged.
- Hosts that only install this gem do not pick up the development and dummy pin moves. Companion gems used by the dummy app and the gem test bundle now resolve the tags above.

## [0.70.0] - 2026-12-22

### Fixed
- `recording_studio_accessible_avatars` and the `recording_studio_accessible_access_menu_item` badge now list the same actor types as the manage-access people list. By default that is `User`. Non-User grants still authorize.

### Added
- `RecordingStudioAccessible.actors_with_access`, `RecordingStudioAccessible::AccessGrantList.rows_for`, and `RecordingStudioAccessible.access_recordings_for` accept optional `actor_types:`. `nil` keeps every actor type. A string, symbol, class, or array keeps those types. `[]` returns no rows.

### Upgrade notes
- No Accessible migration. `authorized?`, `role_for`, `roles_for`, and last-admin protection are unchanged. Non-User actors still authorize and still count as admins.
- Avatar groups and the Access menu badge now follow `config.access_management_listed_actor_types`, the same list as manage access and `recording_studio_accessible_viewer_avatars`. Default `["User"]` hides other types from those helpers. Set the config to include more types, or leave it blank to list every type.
- Query callers that omit `actor_types:` still receive every actor type. Pass `actor_types:` only when a list should hide some types.

## [0.69.8] - 2026-12-22

### Changed
- Manage access in a host modal renders the people list full width. The standalone page still uses a two-column grid with the list in the first column.

### Upgrade notes
- No Accessible migration. Grants, roles, routes, and public helper signatures are unchanged.
- A copied `recording_accesses/index` that always wraps the list in `cols: 2` should use `cols: 1` (or no two-column grid) when `access_modal_id` is present.

## [0.69.7] - 2026-12-21

### Changed
- Manage access, Share access, Edit access, Access requests, an access request, and actor access points no longer show the top-nav close button. The round back arrow stays. Modal and frame navigation is unchanged.

### Upgrade notes
- No Accessible migration. Grants, roles, and routes are unchanged.
- Full-page access screens no longer pass `anchor_href` to `flat_pack_page_nav`. `anchor_url` is no longer read or forwarded. Hosts that linked with `anchor_url` can drop that query param. `back_url` still travels with manage-access links and redirects.
- `recording_access_anchor_url` and `actor_access_points_anchor_url` are gone. A copied view that still calls them should drop the close href.

## [0.69.6] - 2026-12-20

### Changed
- Share access and Edit access inside a host modal are one screen each. The dialog title is `Share access` or `Edit access`, and the recording name sits underneath as the subtitle. Flatpack's navigable modal back button, on the left of the header, returns to the Manage access people list. The full-width `Manage access` link and the second heading inside the form are gone. The full-page forms are unchanged.

### Upgrade notes
- No Accessible migration. Grants, roles, routes, and public helper signatures are unchanged.
- A host modal whose frame id is `#{modal_id}-screen` now receives `flat_pack_modal_screen` for the add and edit forms, the same wrapper Manage access already uses. The screen title is the form title. `+ Access` and Edit use `data-fp-nav="push"` so the dialog's own back button appears. A copied add or edit form that still renders the in-frame heading and the `Manage access` back link should use that screen instead.
- A turbo frame that is not a Flatpack screen id still renders the heading and the `Manage access` back link.

## [0.69.5] - 2026-12-20

### Changed
- Manage access shows one people list. Direct grants, pending invitations, and inherited people share that list. Direct rows still show only the role. Inherited rows still show the role and the source, for example "View · Accessible Demo Workspace". The page title and recording subtitle stay. The `+ Access` and `Access requests` buttons stay. The frame uses the same list.
- The list no longer shows "People with direct access", "No one has direct access yet", "Other people with access", or "Access granted elsewhere". The section dividers above those headings are gone. When nobody has access, the list area stays blank.

### Upgrade notes
- No Accessible migration. Grants, roles, routes, and public helper signatures are unchanged. Who appears on the page is unchanged. Each row keeps its existing menu.
- Combined order is direct grants, then pending invitations, then inherited people. That is the same order the two sections used.
- `manage.direct_title`, `manage.empty_here`, `manage.inherited_title`, and `manage.inherited_subtitle` stay in the locale and the copy pack so an existing override does not error. The screen does not show them. A copied `recording_accesses/index` that still renders those headings should render one list instead.
- A host that retitles manage access, such as the dummy Teams workspace, keeps its page title. The list heading from `manage.direct_title` is no longer shown.

## [0.69.4] - 2026-12-20

### Changed
- Manage access registers `Access requests` with `badge_style: :danger`. The pending count uses Flatpack's danger badge, the same count chip as before.

### Upgrade notes
- No Accessible migration. Public method signatures, counts, and access decisions are unchanged.
- Hosts that draw the registered manage-access group see a danger count on `Access requests` when that recording has a pending request. Flatpack `>= 0.3.14` already accepts `badge_style:`. No pin bump.

## [0.69.3] - 2026-12-19

### Changed
- Inside a request query cache, `role_for` and `authorized?` reuse the resolved grant for the same actor and recording. `roles_for` writes that grant for each resolved recording. A later check in the same request still runs `before_service`, `around_service`, and `after_service`. The cache key includes the actor type and id, the recording id, `parent_recording_id`, and `root_recording_id`. A nil role is stored as a snapshot, so a deny is reused too. Any database write clears the query cache, including a grant, revoke, role change, trash, or dependent-manager change.

### Upgrade notes
- No Accessible migration. Public method signatures are unchanged. Access decisions are unchanged.
- Hosts that check the same recording more than once in one request, or that call `roles_for` and then `role_for` or `authorized?` on those recordings, issue fewer grant queries. Hooks still run on every call. An `around_service` hook can still replace a cached grant.
- `test/dummy/script/benchmark_roles_for.rb` now also measures 50 sibling pages under one press-center folder: looped `role_for`, repeated `authorized?` and `role_for` on one page, `roles_for`, and `roles_for` followed by per-page checks.

## [0.69.2] - 2026-12-16

### Changed
- Development and dummy Gemfiles pin Recording Studio API `~> 1.31` at tag `v1.31.0`.
- The dummy API initializer sets `config.root_type = "Workspace"`. Dummy recordable type APIs declare typed output keys, `output_keys: { name: { type: "string" } }`.
- The dummy no longer sets `api_management_authorization_required`. Recording Studio API 1.26 removed that setter. Leaving the assignment raises at boot.

### Upgrade notes
- No gem code change. No Accessible migration. Access decisions are unchanged.
- The gemspec has no Recording Studio API dependency.

## [0.69.1] - 2026-12-16

### Added
- `recording_studio_accessible_viewer_avatars` shows the same Flatpack AvatarGroup of people who have access, for anyone who can view the recording. It is read-only: no "+ Access" button, no lock button, and no link to manage access. Overflow is a count only. When nobody listed has a face, or the current actor cannot view, it renders nothing. Faces follow `access_management_listed_actor_types` (User by default), the same list as the access page.

### Upgrade notes
- No Accessible migration. `recording_studio_accessible_avatars`, the manage-access gate, and the Access menu item are unchanged.
- Hosts that want faces in a conversation header or other view-only chrome can call `recording_studio_accessible_viewer_avatars(recording)`. Pass `scope: :all` when inherited grants should count, matching the existing helper.

## [0.69.0] - 2026-12-15

### Changed
- Manage access registers `+ Access` and `Access requests` with `register_page_nav`. The Recording Studio default layout draws that group. The page no longer puts its own button group in `:page_nav_right`.
- A turbo-frame request still skips the layout and still calls `register_page_nav` once. When the frame id is a Flatpack navigable screen (`#{modal_id}-screen`), the response is `flat_pack_modal_screen` with `page_nav: true`. That draws the same registration into `data-fp-screen-header-actions`. Both actions register as `:secondary`. Flatpack `0.3.14` draws that group with the ghost role map, outlined, small, and `collapse: :menu`, the same as the core layout. Close stays last. The body does not draw a second group. `Access requests` is registered only when that recording has a pending request. The count is `badge:` and the spoken phrase is `requests.pending_count` (`%{count} pending`). The registered links still set `data-turbo-frame` to the host frame id.
- Manage access keeps the page title at the layout size. A Flatpack divider sits above each people heading, in the same grid column as that heading and list. The direct section is "People with direct access" and has no subtitle. The inherited section is "Other people with access" with "Access granted elsewhere". When nobody is added directly, the line is "No one has direct access yet". The frame uses the same divider, headings, and line.

### Upgrade notes
- No Accessible migration. Grants, roles, routes, and public helper signatures are unchanged.
- Hosts on the Recording Studio default layout (7.7 and 7.8) see the same buttons in the top nav. A host layout that only rendered `:page_nav_right`, and does not call `page_nav_button_group`, hides these actions until it draws the registered group the way the core layout does.
- A copied `recording_accesses/index` that still renders `header_actions` or `recording_studio_page_nav_right` should call `register_page_nav` instead. The `header_actions` partial is gone.
- Hosts need Flatpack `>= 0.3.14`. `0.3.12` adds `badge:` on `register_page_nav`. `0.3.13` adds `page_nav:` on `flat_pack_modal_screen`. `0.3.14` defaults that group to ghost, small, outlined, and `collapse: :menu`. This repo tests Recording Studio `v7.8.0` and Flatpack `v0.3.14`. Bump the host pin. Do not rerun `flat_pack:install`. Do not rebuild Tailwind for this patch. Copy `flat_pack/application.css` if the host copies that file by hand (`.fp-button__count`, `.fp-button__count--end`, and the dialog header menu trigger).
- A host editor modal still supplies the empty frame. Press Kits uses `FlatPack::Modal::Component` with `navigable: true` and frame `pk-editor-2xl-screen`. Accessible answers with one screen for that frame id. It does not render a second dialog. The registered `+ Access` link still names that frame. A frame id that is not `#{modal_id}-screen` stays a plain turbo frame and does not draw the group.
- The manage-access empty card is gone. `manage.empty_title`, `manage.empty_subtitle`, `manage.direct_subtitle`, and `manage.empty_from_parent` stay in the locale and the copy pack so an existing override does not error. The screen does not show them. The empty line is `manage.empty_here` ("No one has direct access yet"). The direct heading is `manage.direct_title`. A copied index that still renders the empty card should use the divider, that heading, and that line in the first column of the section grid.

## [0.68.1] - 2026-12-15

### Changed
- `recording_studio_accessible_access_menu_item` passes Flatpack `icon: "users"` by default (the heroicon group of people). Pass `icon:` to use another existing Flatpack menu icon. Badge, label, and `data:` are unchanged.

### Upgrade notes
- No Accessible migration. Grant checks, roles, and manage-access screens are unchanged.
- Access dropdown rows now show the `users` icon next to the label. Pass `icon:` only when a host menu should use a different existing Flatpack icon.

## [0.68.0] - 2026-12-14

### Added
- `config.access_management_listed_actor_types` chooses which actor types appear on the manage-access people lists (`/recordings/:recording_id/accesses`). It defaults to `["User"]`, so the page hides non-User actors. Direct and inherited rows both use it.

### Upgrade notes
- No Accessible migration. Grant checks, roles, last-admin protection, and `access_actor_types` are unchanged.
- Manage access now lists only User rows by default. Grants for other actor types still authorize; they stay off that page. Set `config.access_management_listed_actor_types` to include more types if you want them on the list.

## [0.67.0] - 2026-12-10

### Added
- Manage access can render inside a host turbo frame. A request whose `Turbo-Frame` header is set skips the page layout and wraps the screen in that frame. Add, role change, remove, and invite stay in the frame. The access requests list and review opened from that screen stay there too.
- `recording_studio_accessible_access_menu_item` takes an optional `data:` hash and passes it to the Flatpack menu item. Omit it and the item is still a plain link to the full page.

### Upgrade notes
- No Accessible migration. Grant checks, roles, and the full manage-access page are unchanged.
- To open manage access in a host editor modal, pass `data:` from the menu call. Flatpack puts those keys on the menu link. Press Kits uses `data: helpers.presskits_editor_open_data(size: "2xl")`, which is `data-modal-id` and `data-turbo-frame` (`pk-editor-2xl` and `pk-editor-2xl-screen`). The host modal supplies the empty frame. Accessible does not render a dialog.
- A wide editor size (`2xl`, or `xl`) fits the people lists. `lg` (`pk-editor`) is a tight fit.
- While that screen is open, access-request filter and review links may include `host_frame` so the next page still targets the same frame. It is a frame id, not a redirect.

## [0.66.1] - 2026-12-07

### Changed
- Audience checks read the root id already stored on the recording (`root_recording_id`, or the recording's own id). They no longer load the root recording row. Allow and deny stay the same. The query cache key is still `[:recording_studio_accessible_audience_root, id]`.

### Upgrade notes
- No Accessible migration. `effective_audience`, `authorized_action?`, and `set_audience_constraint!` keep the same arguments and the same results.
- `AudienceQuery.constraint_recording_for` and `AudienceSnapshot#constraint_for` take `root_id:` instead of a root recording. `AudienceSnapshot.load_for_root` takes that id.

## [0.66.0] - 2026-12-07

### Added
- `revoke_access` accepts `email` as an alternative to `actor_id`. Pass exactly one. Both is `errors.actor_or_email` ("Give an actor id or an email, not both."), the same copy GrantAccess uses. Neither is `errors.give_actor_or_email` ("Give an actor id or an email.").
- An email that matches an account removes that person's direct grant on the recording and cancels any unclosed invitation for that address through `Services::RevokeAccessInvitation`. Unclosed includes expired invitations. Accepted invitations are not cancelled. The 200 JSON includes `invitation_cancelled`.
- An email with no account still cancels an unclosed invitation for that address, expired ones included. The 200 JSON is `revoked: true` and `invitation_cancelled: true`.
- `errors.email_has_no_access` ("No one with that email has access here.") when the email has neither a direct grant nor an unclosed invitation on this recording. Inherited-only access is the same error. A grant on another recording is left alone.

### Changed
- MCP and OpenAPI titles and copy for `revoke_access` describe `actor_id` or `email`, and that open invitations are cancelled. They no longer say invitations stay stored. Grant, update, and revoke still name the list tool only when `list_access` is enabled on that type's public API.
- The revoke 200 schema documents optional `invitation_cancelled`. The `actor_id` payload still returns `revoked` and `actor`.

### Upgrade notes
- No Accessible migration. The `actor_id` path, last-manager guard, and helper signatures are unchanged. `actor_id` is no longer required in the input contract because `email` is the other identifier.
- Hosts that copy locale files should add `errors.email_has_no_access` ("No one with that email has access here.") and `errors.give_actor_or_email` ("Give an actor id or an email.").
- Revoking a grant and cancelling an invitation are two writes. They are not one transaction. If the invitation cancel fails after the grant is gone, retry the same email. The grant stays revoked. The invitation is still open.

## [0.65.5] - 2026-12-07

### Fixed
- `errors.access_recording_invalid` now says the person has no direct access here, so there is nothing to change or remove. Update, revoke, and the API lookup that finds a direct grant share that wording.

### Upgrade notes
- No Accessible migration. The locale key is unchanged. Only the English message text changes. Hosts that copy locale files should use the new wording if they want the same sentence.

## [0.65.4] - 2026-12-07

### Fixed
- Grant, update, and revoke MCP tool descriptions name the matching list tool only when `list_access` is enabled on that type's public API. Hosts that omit `list_access` get actor_id wording that does not point at a tool the caller cannot see.

### Upgrade notes
- No Accessible migration. Grant checks, payloads, helper signatures, and tool names are unchanged. MCP descriptions for grant, update, and revoke change only when `list_access` is not on the public API for that type.

## [0.65.3] - 2026-12-04

### Fixed
- The `grant_access` HTTP 200 schema is `type: "object"` with a `oneOf` of a direct grant and a pending invitation. Claude's MCP `tools/list` accepts that shape.

### Upgrade notes
- No Accessible migration. Grant checks, payloads, and helper signatures are unchanged. Hosts that mount MCP see the same two grant shapes, now under a top-level object type.

## [0.65.2] - 2026-12-02

### Changed
- Manage access places each people list in the first column of a two-column grid from the `md` breakpoint up, and in a single column below that. The direct list and the other-people list each sit in their own card with the default border and no padding. The list rows, dividers, section titles, and empty state stay as they are.
- `+ Access` sits in the outlined button group as a ghost button. `Access requests` joins that group when the recording has a pending request, with the count on the label. `collapse: :menu` shows the row from 768px up and the menu below that.

### Upgrade notes
- No Accessible migration. Grant checks, roles, and helper signatures are unchanged.
- Hosts that call `render_access_people_list` get the card and the grid. A host view that builds the people list itself keeps that markup.
- Hosts that copied the manage access index should set `collapse: :menu` on that button group and drop `overflow: true`. Use `style: :ghost` on `+ Access` and `Access requests`. Render `Access requests` only when the pending count is positive. The count stays in the button text, so the phone menu shows it too.

## [0.65.1] - 2026-12-02

### Fixed
- `roles_for(actor:, recordings:)` no longer keeps the last role when two objects share an id. If those objects differ on `parent_recording_id` or `root_recording_id`, each of them is nil. Copies that still share the same parent and root stay on the `role_for` result.
- `before_service` runs for every distinct recording before the one shared read, so a hook that changes a grant or other authorization state is visible to every recording in that call, not only the recording whose hook just ran. If a hook needs the isolation of sequential `role_for`, it must not change grants or authorization state. `around_service` and `after_service` run after the read, once per distinct recording, with the role from the read. A same-id copy does not run the hooks again. A raising hook, or an `around_service` hook that does not return a Result, raises out of `roles_for` the same way it raises out of `role_for`. The ambiguous same-id copies above stay nil and do not run the hooks.
- A failed shared read is logged at error with the error class and the actor's class and id. The log does not include the error message. Every recording in that call is still nil.
- Lists longer than 100 recordings are read in chunks of 100. Each chunk is one ancestor query and one grant query. The role for each recording stays the same.
- `test/dummy/script/benchmark_roles_for.rb` exits unless `RAILS_ENV` is development or test.

### Upgrade notes
- No Accessible migration. `role_for` and `authorized?` are unchanged. `roles_for(recording)` still returns the declared role names.
- Hosts that pass two in-memory views of one recording id, with different parent or root ids, now get nil for that id.
- Hosts with `AuthorizationService` hooks now see those hooks from `roles_for`, once per distinct recording. `before_service` runs for every distinct recording before the one shared read, so a hook that changes a grant or other authorization state is visible to every recording in that call, not only the recording whose hook just ran. If a hook needs the isolation of sequential `role_for`, it must not change grants or authorization state. A hook that raises, or an `around_service` hook that does not return a Result, raises out of `roles_for`.
- A list longer than 100 recordings uses one ancestor query and one grant query per chunk of 100.

## [0.65.0] - 2026-12-02

### Added
- `RecordingStudioAccessible.roles_for(actor:, recordings:)` returns each recording's effective role. The role matches `role_for` for that actor and recording. Saved recordings share one ancestor query and one grant query, then the same dependent-grant manager preload as `role_for`. A cycle or a walk past the depth cap uses the single-recording walk for that recording only. A failed shared read returns nil for every recording in the call.

### Upgrade notes
- No Accessible migration. `role_for` and `authorized?` are unchanged. `roles_for(recording)` still returns the declared role names for that recording. Pass `actor:` and `recordings:` for the batch.

## [0.64.0] - 2026-12-02

### Added
- `config.access_actor_eligible` takes an actor and must return exactly true. The default returns true. `RecordingStudioAccessible.access_actor_eligible?(actor)` reads it. A truthy value that is not true, a non-callable, and a raised error are ineligible. A raise is logged at warn with the actor's class and id.

### Changed
- `request_access`, `grant_access` (direct grants, self-delegated grants, and access-request approval), `accept_access_invitation`, and `bootstrap_owner_access!` reject an ineligible actor with `errors.actor_not_eligible`. Bootstrap has no exemption. `update_access` rejects an ineligible actor only when the new role outranks the current one. Downgrades and same-role saves stay allowed. `invite_access` does not grant a known actor who is ineligible. It sends the email invitation instead, and the manage-access form does the same. Accept runs the check again after reloading the actor. `role_for`, `authorized?`, and `allowed?` do not call the hook. `AccessCreationContext.allow`, direct `RecordingStudio.record` writes, and `AccessGrantIntegrity` bypass it by design.

### Upgrade notes
- No Accessible migration. Leave `config.access_actor_eligible` unset and every actor stays eligible. Grants already written still read the same way.
- Hosts that copy locale files should add `errors.actor_not_eligible` ("Actor is not eligible for access").

## [0.63.0] - 2026-12-01

### Changed
- `role_for` and `authorized?` load manager recordings for dependent grants once per dependency hop, with each manager's access row and parent recording. Allow and deny stay the same, including a manager that is trashed, off-root, lower ranked, missing, or part of a cycle. A revoked manager stays denied, which relies on revoke trashing the manager. A manager row that the load does not return is denied.

### Upgrade notes
- No Accessible migration. No public API change. Access checks, roles, and grant outcomes are unchanged.

## [0.62.0] - 2026-11-30

### Changed
- The addon always loads its own access models. The core-mode loader is gone: `Compatibility.integration_mode`, `core_access_present?`, `addon_provides_access?`, and `warn_if_core_access_present!` are removed. `warn_on_core_conflict` is removed. The migrations generator always copies the access migrations. The demo home page no longer shows an integration mode.
- Creation guards still mix into `RecordingStudio::Recording`, `RecordingStudio::Access`, `RecordingStudio::AccessRequest`, `RecordingStudio::AccessConstraint`, and `RecordingStudio::AccessRule` from the engine boot hooks.

### Upgrade notes
- No Accessible migration. Access checks, roles, and grant outcomes are unchanged.
- Delete `config.warn_on_core_conflict` from `config/initializers/recording_studio_accessible.rb`. A leftover `warn_on_core_conflict` key in `config/recording_studio_accessible.yml` is ignored.
- Run `bin/rails generate recording_studio_accessible:migrations` if the host app does not already have the addon access tables.

## [0.61.2] - 2026-11-30

### Fixed
- Access request reviewer lookup walks the target with `recording.self_and_ancestors`. A cycle or a chain past the depth cap used to loop forever. It now stops and emails direct admins on the target only. A normal tree still emails the same admins, nearest recording first. Access checks are unchanged.

### Upgrade notes
- No Accessible migration. No public API change.
- Hosts do not need to change the submitted-request notifier. A cyclic or overlong recording tree no longer hangs that email. Those requests email direct admins on the target recording only.

## [0.61.1] - 2026-11-26

### Changed
- `grant_self_delegated_access` updates an existing grant in place when the actor, recording, and `depends_on` match and the requested role is different. That includes a grant an admin made with `grant_access` that already depends on the member's own access. The grant id stays the same. The write uses `upsert_access_recording!` with `:role_change`. Same role and `depends_on` is still a no-op. The new role still cannot exceed the member's live role. An existing grant that does not depend on the member's access is still refused.

### Upgrade notes
- No Accessible migration. No public API change.
- Hosts that reconnect a Connect client at a new role no longer need to trash the grant first. A grant that already depends on the member's access can change role in place, even if an admin created it. A grant that does not depend on the member's access still raises `errors.self_delegated_existing_grant`.

## [0.61.0] - 2026-11-26

### Added
- `RecordingStudioAccessible.grant_self_delegated_access` writes a grant through the same path as `grant_access`, but skips the manage-access admin check. The manager must already hold a role on that recording. The granted role cannot be higher than that role. `depends_on` is required and must be the manager's own Access recording on that root, so the grant ends when the member loses access. An existing grant with the same role and `depends_on` is returned as-is only while that role is still within the member's own role. Any other existing grant on the target is refused.

### Upgrade notes
- No Accessible migration. `grant_access` still requires manage-access (`:admin` by default).
- Call `grant_self_delegated_access` when a view or edit member needs to grant a target actor a role at or below their own, such as connecting an OAuth client to their account. Pass `depends_on:` as the member's own Access recording. Hosts that copy locale files should add `errors.self_delegated_not_a_member`, `errors.self_delegated_existing_grant`, and `errors.self_delegated_depends_on_invalid`. A missing `depends_on` uses `errors.dependent_missing_manager`. A role above the member's own uses `errors.role_exceeds_manager`.

## [0.60.1] - 2026-11-23

### Changed
- Access tool names use `RecordingStudioMcp::ToolName.type_singular_snake` and `RecordingStudioMcp::ToolName.type_public_token`. A registered API public name wins over the class name. `FeaturedIn::PressKit` stays `grant_access_to_press_kit`.

### Upgrade notes
- No Accessible migration.
- Hosts that mount MCP need `recording_studio_mcp` `>= 0.46`, `< 0.47`. This gem still does not depend on it. Registration stays a no-op when MCP is not loaded.

## [0.60.0] - 2026-11-23

### Changed
- Recording Studio MCP tools are registered per recordable type that enables `:accessible` and exposes the access actions on the API. A press kit gets `list_access_to_press_kit`, `grant_access_to_press_kit`, `update_access_to_press_kit`, and `revoke_access_to_press_kit`. The names come from the type's public name. There is no shared `grant_access` tool and no Access group.
- A type that does not enable `:accessible` gets none of these tools. Registration is a no-op when Recording Studio MCP is not loaded. The gemspec does not depend on it. Hosts that mount MCP pin `>= 0.45`, `< 0.46`.

### Upgrade notes
- No Accessible migration. Grant checks, required roles, and the HTTP actions are unchanged.
- Hosts that called these actions through MCP `capability_action`, a typeless `grant_access`, or a `Type--action` name switch to the per-type names. Include `RecordingStudioAccessible::McpCopy.tool_names` on the MCP server. The caller passes the recording id. The tool already names the type.
- Users, presskits, presscenters, featured_in, and any other host MCP server that exposed these actions need that include. They do not need an Accessible schema change. Do not add Users as a dependency of this gem. A type still has to be on the API before MCP can publish a tool for it.
- `override_openapi` still sets per-type title, description, and `tag_suffix` for the HTTP docs and for the MCP group suffix. Keys you leave out stay on the generic copy.
- OpenAPI titles, summaries, descriptions, and field text now describe the HTTP endpoint, its body, and its JSON response. MCP wording stays in `McpCopy` and is not copied into those docs. The docs do not name the built-in roles.
- MCP tools register from the engine `to_prepare` hook. Grant and update tool descriptions name the `role` field and do not name built-in roles.

## [0.59.2] - 2026-11-23

### Changed
- `AudienceNotAllowed` from `set_audience!` names the audiences allowed for that recording and action. The list is the set for that call, and it can include `granted`. An empty set uses `errors.audience_not_allowed_none`.

### Upgrade notes
- No Accessible migration. No public API change. Hosts that copy `errors.audience_not_allowed` should add `%{audiences}` and `errors.audience_not_allowed_none`.

## [0.59.1] - 2026-11-23

### Changed
- `errors.audience_unauthorized` now says a higher role is needed (for example admin), instead of only "You cannot change who can do this".

### Upgrade notes
- No Accessible migration. No public API change. Hosts that copy this string in their own locales should match the new wording.

## [0.59.0] - 2026-11-19

### Added
- A recordable can add roles to the ranking with `accessible_roles`. The order you write is the rank for that type. `accessible_roles :view, :download, :edit, :admin` places `download` between view and edit. Built-in names keep their relative order. Two types that share a name have to agree, and a reversed pair raises when the class loads.
- A role is ranked on a recording only when that recording's type lists it. Rank SQL stays the three built-in branches until some type declares a custom role. After that, the grant's type picks the rank.
- English copy for the `download` role: "Download". Other custom names stay humanized.

### Changed
- `authorized?` fails closed for a custom role the target type does not declare. `authorized?(role: :download)` on a workspace or an admin root is false, even for an admin there. An admin grant on a press kit that declares `download` satisfies it.
- A kit-level `download` grant satisfies view on that kit and on descendants. It does not satisfy edit. `authorized?(role: :download)` on a descendant that does not declare `download` is false.
- An editor can grant a declared custom role ranked at or below edit. `actors_with_access(minimum_role: :view)` includes holders of those roles. A dependent grant of a declared role no longer fails as unranked. A name stored on a type that does not list it stays unranked.
- Exact-name checks are unchanged: `authorized_for_role?`, `authorized_for_any_role?`, and a `granted` audience still match the stored name. One grant per actor per recording stays. `RecordingStudio::AccessRoles::ORDER` stays the built-in map.

### Upgrade notes
- No Accessible migration. No new gem dependency.
- Hosts that already declare a custom role now rank that name. Review editors who can grant it, dependent grants, and `actors_with_access` floors.
- Recording Studio Admin does not need a change. It passes one role symbol to `authorized?` and stores `required_role` as a string. A custom role on an admin root that does not declare it returns false.
- Types with no custom roles keep today's checks.

## [0.58.0] - 2026-11-19

### Added
- A signed-out visit to a pending share link stores `{ via: "share", recording_id: }` through `RecordingStudioUser.remember_signup_source!` when that method exists. The recording id is the saved invitation's `recording_id`.
- A signed-out visit or submit on an access request stores `{ via: "access_request", recording_id: }` from the recording the route loaded. A host with no sign-in path still gets unauthorized and stores nothing.

### Upgrade notes
- No Accessible migration. No new gem dependency. Users 0.38.0 provides `remember_signup_source!`. A host on older Users, or without Users, keeps the same redirect.
- Grants, invitation acceptance, access requests, roles, and public helpers are unchanged.
- Read `source` on `registration.completed.recording_studio_user`. Check access for the new account before you treat `recording_id` as a recording it may use.

## [0.57.0] - 2026-11-19

### Added
- `RecordingStudioAccessible.shared_with(actor:, cursor: nil)` lists items shared directly with an actor, across every workspace. Each row has the grant's role and the owning workspace. A workspace grant is left out, and so are items in that workspace. Trashed grants, revoked grants, trashed items, and items under a trashed ancestor are left out. A dependent grant is included only when it is effective.
- `config.shared_item_resolver` returns `{ title:, url: }` for an item, or nil to hide that row. Leave it unset and every row stays hidden.
- Mounted page `GET /recording_studio_accessible/shared_with` for any signed-in actor. Each row is the item name as a link, with the workspace on the line under it. The list is the first column of a two-column grid from the medium breakpoint, and one column below that. Copy is `recording_studio.accessible.shared_with`.

### Upgrade notes
- No Accessible migration. Grants, roles, and existing helpers are unchanged.
- Set `config.shared_item_resolver` or the page stays empty. The screen does not guess a url.
- The route is on the engine mount. A host that draws these routes by hand adds `get "shared_with", to: "shared_with#index"`.

## [0.56.0] - 2026-11-19

### Fixed
- `authorized?` and `role_for` load a saved recording's ancestors in one query, then reuse that parent chain for the rest of the request. Sibling checks no longer repeat the recursive walk and the per-id recording load. A write clears the chain. A cycle or a chain past the depth cap still walks `parent_recording` in memory. Roles are unchanged.
- `access_recordings_for_actor_in` preloads the Access row with the grant recordings, so one lookup does not load each access record on its own.

### Changed
- Development and dummy pins move to Recording Studio `v7.8.0` and FlatPack `v0.2.0`. Trashable `v1.2.3`, Metrics `v0.9.2`, Admin `v2.19.1`, API `v1.19.0`, Attachable `v0.33.2`, Cache `v0.7.1`, Icons `v0.4.2`, Logs `v0.8.2`, Moveable `v6.0.3`, Users `v0.38.0`, Notifications `v0.19.5`, Root Switchable `v0.16.1`, and Internationalization `v0.3.1` move with them.
- The dummy drops the manual `flat_pack/heroicons` importmap pin. Role icons render as server-side SVGs.

### Upgrade notes
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.
- No Accessible migration. The gemspec still requires Recording Studio `>= 7.7.0`, `< 8.0`, and does not require FlatPack 0.2. Hosts that stay on FlatPack 0.1.x still resolve.

## [0.55.0] - 2026-11-18

### Added
- `RecordingStudioAccessible::Api.override_openapi` accepts optional `tag_suffix`. A host can put the four access actions in their own docs group for one recordable type. `title` is optional. Pass at least one of `title`, `description`, or `tag_suffix`. Only keys you pass are stored, so a `tag_suffix` alone keeps the generic title and description.

### Upgrade notes
- No Accessible migration. Tool names, auth, required roles, and grant behavior stay the same.
- `openapi_for(action, type:)` includes `tag_suffix` only for a type that set it. Other types, and a call with no type, stay the same.

## [0.54.1] - 2026-11-18

### Changed
- Development and dummy pins move to Recording Studio `v7.7.1`, FlatPack `v0.1.378`, Trashable `v1.2.0`, Metrics `v0.9.1`, Admin `v2.19.0`, API `v1.15.0`, Attachable `v0.32.1`, Icons `v0.4.1`, Logs `v0.8.1`, Moveable `v6.0.1`, Users `v0.36.0`, and Notifications `v0.19.4`. Cache `v0.7.0`, Root Switchable `v0.16.0`, and Internationalization `v0.3.0` stay where they are.
- The dummy copies Recording Studio API `v1.15.0`'s `add_owner_to_recording_studio_api_api_clients` migration so an API client can store `owner_type` and `owner_id`. It also ships a minimal `config/recording_studio_api.yml` (`shared: {}`) so API `1.12+` can boot.

### Upgrade notes
- No Accessible migration. The gemspec still requires Recording Studio `>= 7.7.0`, `< 8.0`.
- A host that loads Recording Studio API `1.12` or newer needs `config/recording_studio_api.yml`. The dummy ships a minimal file with `shared: {}`.

## [0.54.0] - 2026-11-17

### Changed
- `AccessPath` builds `path_recordings` from `Recording#ancestors` on a persisted recording: the recording, then the nearest parent, up to the top. That is one ancestor walk instead of a `parent_recording` query per level. A recording that is not persisted still walks `parent_recording` in memory. A cycle or a chain past the ancestor depth cap does the same, so `role_for` stays that walk's result.

### Upgrade notes
- No Accessible migration. Recording Studio `>= 7.7.0` is already required.
- `role_for`, `authorized?`, and `authorized_recordings` are unchanged. A trashed ancestor stays on the path.

## [0.53.0] - 2026-11-17

### Changed
- Revoke and role changes refuse when the grant's current role is above the manager's ceiling. The check is `RoleCeiling.allowed?`, the same check grants use. The failure is `errors.role_exceeds_manager` ("You can only grant a role you already hold.").
- `access_actor_types` no longer accepts `:all`. Hosts list actor type names. `Configuration#all_access_actor_types_allowed?` is gone. API actor lookup constantizes and finds a record only for a type name in that list.

### Upgrade notes
- No Accessible migration. `role_for`, `authorized?`, and `authorized_recordings` are unchanged.
- A permissive `access_management_authorizer` can still let an editor manage access. That editor cannot revoke a grant, or change its role, when the grant's current role is above the editor's ceiling.
- Replace `config.access_actor_types = :all` with the actor type names that may receive grants, for example `["User", "Workspace"]`. The symbol `:all` is stored as the type name `"all"` and does not admit every class.

## [0.52.0] - 2026-11-17

### Changed
- Access requests no longer sign a visitor in. The email, code, and resend screens are gone, along with `AccessRequestIntake`, `AccessRequestAccount`, `AccessRequestSignIn`, and `AccessRequestIntent`.
- A signed-out visitor on the request page is sent to the host sign-in and returns to that same request URL. Signed-in actors still use the request form, the gate, and the manager list.

### Upgrade notes
- No Accessible migration. The intent table migrations are removed with the model.
- Sign-in stays in the host app. Accessible does not collect an email or a one-time code for a request. `authorized?` and request decisions are unchanged.
- Drop host copy that pointed at the email or code step (`email_title`, `verify_title`, and the other code-step keys).

## [0.51.0] - 2026-11-17

### Changed
- Accessible no longer depends on `recording_studio_trashable` and no longer loads `recording_studio_trashable/query`.
- In-memory grant checks call `Recording#kept?`. Relation filters still use `Recording.kept`. Joined SQL still uses `RecordingStudio.kept_sql`.

### Upgrade notes
- No Accessible migration. `authorized?` is unchanged when the host registers a kept filter.
- Register a kept filter, for example by installing Trashable, so a trashed grant stays out of `role_for`, `authorized?`, `authorized_recording_ids`, `authorized_recordings`, and `access_grants_for`. Until a filter is registered, `kept` and `kept?` match every recording, and a trashed grant counts.
- Revoke still destroys a trashed grant.

## [0.50.0] - 2026-11-17

### Added
- `access_grants_for(actor:, role: nil)` returns an unloaded relation of the actor's kept Access recordings on every root. The actor type is `ActorType.for`. `role` keeps grants at that rank or higher. A nil actor or an unknown role returns `Recording.none`. A trashed grant is left out.

### Upgrade notes
- No Accessible migration. `authorized?` and `role_for` are unchanged.

## [0.49.0] - 2026-11-17

### Changed
- Require Recording Studio `>= 7.7.0`, `< 8.0`. Development and dummy pins move to `v7.7.0`.
- A kept grant on a root uses `Recording.within` (`for_root`) and trusts `root_recording_id`. The per-request stored-root check is gone.
- A child grant no longer probes for a row outside the parent chain, and it no longer falls back to the full parent statement. The walk stops when a parent repeats.
- A broad page filters `root_recording_id` to the workspace. A type uses `(root_recording_id, recordable_type, created_at, id)`. A folder anchor and an untyped list use `(root_recording_id, created_at, id)`. Each row checks ancestry. Order by `created_at`, `id` and the limit stops.
- A subtree of at most 2,000 recordings is one `id = ANY` array. The page is an `EXISTS` ancestry check, so overlapping grants do not repeat a row.

### Upgrade notes
- No Accessible migration. Install Recording Studio `>= 7.7.0`, `< 8.0` and run its migrations, including the one that enforces `root_recording_id` and the one that replaces `index_rs_recordings_on_root_recording` with `index_rs_recordings_on_root_created_at_id`. This repo tests Recording Studio `v7.7.0`.
- `authorized?` is unchanged. On valid data, `authorized_recording_ids` and `authorized_recordings` return the same rows as before.
- `root_recording_id` integrity is Recording Studio's responsibility. A parent cycle from a raw write is a core write-path concern.

## [0.48.0] - 2026-11-17

### Added
- `authorized_recordings(actor:, root:, scope: RecordingStudio::Recording.all, role: :view, recordable_type: nil)` returns an unloaded relation of the recordings `authorized?` would allow under that root. Order it, add a keyset condition, and limit it. A kept grant on the root still uses `Recording.within` when the stored root matches the parent chain. A child grant keeps its seeds in the query, joined from the actor's grants, and pages with a seeded semi-join or from the root creation index. The rows match `authorized_recording_ids`. `authorized_recordings_supported?` is false when a custom authorization service does not implement the query.

### Upgrade notes
- No Accessible migration. `authorized?` is unchanged. The ids from `authorized_recording_ids` are unchanged.
- Page an authorized list with `authorized_recordings`. A custom authorization service must implement `authorized_recordings`, or callers keep using `authorized_recording_ids`. Calling it when the service does not implement it raises `RecordingStudioAccessible::Error`.

## [0.47.1] - 2026-11-17

### Changed
- MCP and OpenAPI copy for `grant_access`, `list_access`, `revoke_access`, and
  `update_access`. Summaries, action descriptions, and input field descriptions
  now say what each action does, where ids come from, what is rejected, what a
  repeat call does, and what it returns. Caller-permission wording is gone.
  Action names, fields, and behavior are unchanged.

### Upgrade notes
- Bump to `0.47.1`. No migration. MCP and OpenAPI text for Accessible access
  actions changed. Action names and fields did not.

## [0.47.0] - 2026-11-17

### Changed
- `authorized_recording_ids` seeds a child grant, a weaker root grant, or a
  request for a recording that is not a root from that actor's kept grants.
  It walks up from those grants, then walks down only the seeded subtrees.
  A kept grant on the root still uses `Recording.within` when the stored root
  matches the parent chain. If a row stores a seed other than the recording
  you asked for, or a grant outside that tree has a row that stores it while
  its parent does not, that call uses the previous full statement. The ids
  match `authorized?`.

### Upgrade notes
- No Accessible migration. `authorized?` is unchanged. The ids from
  `authorized_recording_ids` are unchanged.

## [0.46.0] - 2026-11-17

### Changed
- Require Recording Studio `>= 7.4.0`, `< 8.0`. Development and dummy pins
  move to `v7.4.0`.
- `authorized_recording_ids` uses `Recording.within` (`for_root`) when the
  actor's kept grant on the root meets the role and the manager chain is
  valid, and the stored root matches the parent chain. That path does not
  walk descendants. A child grant, a weaker root grant, a recording that is
  not a root, or a stored root that disagrees with the parent chain still
  uses the parent walk. The ids match `authorized?` on the recordings under
  that root.

### Upgrade notes
- No Accessible migration. `authorized?` is unchanged. The ids from
  `authorized_recording_ids` are unchanged.
- Install Recording Studio `>= 7.4.0`, `< 8.0`. Run its migration for
  `index_rs_recordings_on_root_type_created_at_id` on
  `recording_studio_recordings (root_recording_id, recordable_type, created_at, id)`,
  newest first. This repo tests Recording Studio `v7.4.0`.

## [0.45.1] - 2026-11-16

### Changed
- Trashable is `>= 0.17.0`, `< 2.0`. Recording Studio stays `>= 7.0`, `< 8.0`.

### Upgrade notes
- No migration. Install Trashable `>= 0.17.0`, `< 2.0`. This repo still tests Trashable `v0.17.0`.

## [0.45.0] - 2026-11-16

### Changed
- The default `mounted_page_authorizer` allows an actor with an admin grant on the recording from `admin_root_resolver`. A nil actor or a missing admin root is denied. A host-set `mounted_page_authorizer` still replaces the default.
- The mounted demo pages no longer read a workspace, a root, or users. The index shows sample addresses. The email preview renders the access-granted template with `viewer@example.com`, `admin@example.com`, and the label Sample workspace.

### Upgrade notes
- This is a behavior change for hosts that relied on the old default, which treated admin on the first workspace root as enough. Set `config.admin_root_resolver` and grant those people the admin role on that root, or set `config.mounted_page_authorizer`.
- The demo pages pass `recording: nil`. An override that required the old workspace root has to resolve its own recording, or call `RecordingStudioAccessible.admin?(actor:, role: :admin)`.
- No migration. Access-management pages are unchanged.

## [0.44.1] - 2026-11-15

### Changed
- `recordings_for` and `recording_ids_for` resolve the actor's role on the parent once. When that role meets `minimum_role`, every kept direct child is included. Otherwise one grant query keeps the children whose own grant meets `minimum_role`. A child whose root recording is not on the parent path can still qualify from a grant on that root.
- This list no longer loads audience rules. A public audience still does not add a child, and a narrower audience still does not remove one.

### Upgrade notes
- No migration and no caller change. Allow and deny results are unchanged. The relation is still the ids that passed during the call, so a child created after the call stays out.

## [0.44.0] - 2026-11-15

### Changed
- Require Recording Studio `>= 7.0`, `< 8.0` and Trashable `>= 0.17.0`, `< 1.0`.
- Development pins move to Recording Studio `v7.0.0`, Trashable `v0.17.0`,
  Metrics `v0.9.0`, Admin `v2.16.0`, and Users `v0.30.0`. The dummy also pins
  Root Switchable `v0.15.1` and Internationalization `v0.3.0`.
- The dummy creates roots with `RecordingStudio.create_root_recording!`.
  Lookups stay on `root_recording_for`: the engine home and actor access
  points, and the workspace bootstrap assertion after create.
- The dummy sets `config.authorize_write` so a present actor may write,
  including a new root where `root_recording` is nil. It does not set
  `allow_unauthorized_writes`.
- The dummy sets Users `minimum_password_length` to 6. Users 0.30 defaults
  that to 12, and the demo password is `Password`.

### Upgrade notes
- No Accessible migration. `authorized?` is unchanged.
- Install Recording Studio `>= 7.0`, `< 8.0` and Trashable `>= 0.17.0`, `< 1.0`.
- `root_recording_for` only finds a root. Create one with
  `RecordingStudio.create_root_recording!(recordable, actor:, impersonator:, metadata:)`.
- Set `config.authorize_write` and pass an actor on writes. Do not set
  `allow_unauthorized_writes`.

## [0.43.1] - 2026-11-15

### Changed
- Allow recording_studio < 8.0 (core 7 phase 1)

### Upgrade notes
- No migration. The gemspec accepts Recording Studio `>= 6.1`, `>= 6.14.0`, `< 8.0`.
  This repo still tests Recording Studio `v6.14.0`.

## [0.43.0] - 2026-11-14

### Added
- `config.admin_root_resolver` names the admin root recording. `admin_root(context: {})`
  returns that recording when it is a root with no parent and `Recording.kept`
  includes it. `admin?(actor:, role: :view, context: {})` is true when the actor
  holds that role on the root. Both fail closed. A resolver error is logged at warn.

### Upgrade notes
- No migration. `authorized?` is unchanged. Install Recording Studio `~> 6.1`,
  `>= 6.14.0` and Trashable `~> 0.10`, `>= 0.16.0`. Set `admin_root_resolver`.
  This gem does not read Admin configuration.

## [0.42.0] - 2026-11-14

### Changed
- Kept-recording filters use `RecordingStudio::Recording.kept` and
  `RecordingStudio.kept_sql`. Accessible no longer calls
  `recording_studio_trashable_kept_sql` or checks for a `trashed_at` column.
- Development pins move to Recording Studio `v6.14.0` and Trashable `v0.16.0`.
  The gemspec floors are `recording_studio ~> 6.1`, `>= 6.14.0` and
  `recording_studio_trashable ~> 0.10`, `>= 0.16.0`.

### Upgrade notes
- No Accessible migration. Install Recording Studio `~> 6.1`, `>= 6.14.0`
  and Trashable `~> 0.10`, `>= 0.16.0`.
- With Trashable's query entry loaded, trashed grants stay hidden where they
  were. `authorized?`, `authorized_root_recording_ids`, and
  `authorized_recording_ids` still include a trashed recording when the grant
  is kept.
- Until a recording filter is registered, `kept` and `kept_sql` match every
  recording. Accessible no longer hides a row by reading `trashed_at` itself.

## [0.41.0] - 2026-11-14

### Added
- `authorized_recording_ids(actor:, root:, role: :view, recordable_type: nil)`
  returns an unloaded one-column relation of recording ids under `root` that
  `authorized?` allows. The query is a recursive CTE over `parent_recording_id`.
  Pass it to `where`. `authorized_recording_ids_supported?` is false when the
  configured authorization service does not implement the query, and calling
  it raises instead of returning a set.

### Upgrade notes
- No migration. `authorized?` is unchanged. A custom authorization service
  must implement `authorized_recording_ids`, or callers keep using `authorized?`.

## [0.40.0] - 2026-11-14

### Changed
- Dependent voiding appends its deleted events with
  `RecordingStudio.record_events!`. Each voided grant still gets one deleted
  event, in void order, and a failure still rolls the batch back. Each event
  stores `root_recording_id`. `events_count` still updates once per recordable
  after commit.
- Development pins move to Recording Studio `v6.13.0`. The gemspec floor is
  `recording_studio ~> 6.1`, `>= 6.13.0`.

### Upgrade notes
- No Accessible migration. Install Recording Studio `~> 6.1`, `>= 6.13.0`.
- Hosts that have not run Recording Studio's `root_recording_id` migration on
  `recording_studio_events` (added before 6.13.0) need that core migration.
  Recording Studio 6.13.0 adds no migration of its own.
- `DeletedAccessEventInsert` is gone. Access checks are unchanged.

## [0.39.0] - 2026-11-14

### Added
- `authorized_root_recording_ids(actor:, role: :view)` returns a one-column
  relation of root recording ids that `authorized?` allows on that root.
  Pass it to `where`. `authorized_root_recording_ids_supported?` is false when
  the configured authorization service does not implement the query, and
  calling it raises instead of returning a set.

### Upgrade notes
- No migration. `root_recordings_for` and `root_recording_ids_for` are
  unchanged. A custom authorization service must implement
  `authorized_root_recording_ids`, or callers keep using `authorized?`.

## [0.38.0] - 2026-11-14

### Changed
- Audience checks load the rules and constraints for a root in one recordings
  query and resolve each recording in memory. Allow and deny stay the same,
  including a narrowed audience, a dependent grant, and a trashed rule or
  recording.

### Upgrade notes
- No migration and no caller change. `effective_audience` and
  `authorized_action?` still take one recording. Repeat checks for that root
  reuse the query cache until a write clears it.

## [0.37.0] - 2026-11-14

### Changed
- Dependent voiding records the deleted events for a batch in one insert and
  checks last-admin once per parent recording. Each voided grant is still
  destroyed, so destroy callbacks still run. The grants removed, the deleted
  events, and a last-admin rollback stay the same.

### Upgrade notes
- No migration and no caller change. A void that would remove the last admin
  still rolls back the whole batch.

## [0.36.0] - 2026-11-14

### Breaking
- `access_management_actor_scope` no longer defaults to every user. Manage
  access and actor-id grants raise `RecordingStudioAccessible::ConfigurationError`
  until the host sets a scoped lookup. This does not change `authorized?` or
  `role_for`. Hosts must add
  `config.access_management_actor_scope = ->(_controller) { User.order(:email) }`.

### Changed
- Duplicate access repair groups candidate grants in SQL and loads only those
  rows. Dependent voiding destroys in batches and still runs destroy callbacks.
  The last-admin check stays around the whole void. Audience narrowing rewrites
  disallowed descendant rules in batches; each rewrite still revises the rule
  and logs the fallback event.

### Upgrade notes
- Set `config.access_management_actor_scope` to the people manage access and
  actor-id grants may list. An unset scope raises.

## [0.35.0] - 2026-11-14

### Changed
- `recordings_for` loads the actor's grants on the shared ancestor path once,
  the grants on every candidate child once, and the audience rules and
  constraints for those children once. Each child still uses the same role
  precedence as `role_for`. The children that stay are unchanged.
- Manage access, the avatar rollup, and the last-admin check read one preloaded
  grant set. Actors load per type, and each actor's effective role is computed
  once. Inside a locked revoke or role change, `LastAdminGuard` keeps that
  lookup and reads grants again after the write, with the query cache off.

### Upgrade notes
- No migration and no caller change for `recordings_for`. A public audience
  still does not list a child with no grant.
- No migration and no public API change. Effective roles are unchanged.

## [0.34.0] - 2026-11-14

### Changed
- The access-request index finds parents the actor administers in SQL, then
  pages those requests. The default authorizer still means effective admin on
  the parent, an ancestor, or the root, including dependent grants and trashed
  rows the way `authorized?` does. A custom `access_management_authorizer` is
  still called for each parent. A request stays hidden unless that check
  allows its parent.
- `root_recordings_for` and `root_recording_ids_for` apply the dependent-grant
  check in SQL and return distinct root ids from that subquery. The roots
  are the same set as before.
- Development pins move to Recording Studio `v6.7.0`, FlatPack `v0.1.356`,
  Trashable `v0.14.0`, Attachable `v0.23.0`, Users `v0.28.1`, Metrics `v0.8.0`,
  Cache `v0.6.3`, Admin `v2.13.0`, Logs `v0.7.4`, API `v0.23.0`, Moveable
  `v4.1.1`, and Icons `v0.2.1`. Dummy also pins Root Switchable `v0.15.0` and
  Notifications `v0.15.0`. Internationalization stays `v0.2.0`.
- Dummy recordings gain Trashable's nullable `purge_at` column. Dummy writes
  set `authorize_write` and `allow_unauthorized_writes` so seeds and tests can
  record before an actor is signed in.

### Upgrade notes
- No migration and no API change for the access-request index. Page size and
  who can see a request are unchanged.
- No migration and no API change for the root-list query. Callers do not
  need to change.
- Gemspec constraints are unchanged. Re-bundle to pick up the companion release tags.
- Hosts on Recording Studio 6.5+ need `config.authorize_write`, or
  `config.allow_unauthorized_writes` when writes happen with no actor.
- Install Trashable `0.14.0`'s `purge_at` migration and restamp existing trash
  with `bin/rails recording_studio_trashable:restamp_purge_at`.

## [0.33.0] - 2026-11-13

### Added
- `RecordingStudioAccessible.actors_with_access(recording:, minimum_role: :view)`
  returns each actor with an effective role on that recording. The role is the
  strongest kept grant on the same path `role_for` uses. Actors load in batches
  per polymorphic type. Missing actors are skipped. Invitations and audience
  gates are not included.

### Changed
- `list_access` (`AccessGrantList.rows_for`) and `LastAdminGuard` use that
  batched lookup. Direct and inherited output, source, and pending invitations
  stay. A grant that is not effective (a dependent whose manager does not hold)
  is omitted. An inherited effective grant for that actor still shows.

### Upgrade notes
- No migration.
- `list_access` no longer returns an ineffective dependent grant. Filter
  nothing new to drop those rows; they are already gone. Call
  `actors_with_access` when you need the effective set rather than the grant
  list.

## [0.32.0] - 2026-11-13

### Added
- `RecordingStudioAccessible::Api.override_openapi` sets a per-type OpenAPI
  `title` and `description` for Accessible capability actions. Other types keep
  the generic `ACTION_DEFINITIONS` copy. Lookup is `openapi_for(action, type:)`.
  Registration now passes that lookup to Recording Studio API as `openapi_for:`,
  so OpenAPI and the MCP catalog use the per-type copy.
- `grant_access`, `list_access`, `revoke_access`, and `update_access` document
  real 200 schemas for the payloads those handlers already return.

### Changed
- `grant_access` with `actor_id` defaults `actor_type` to User when User is
  allowed, matching `update_access` and `revoke_access`. If User is not
  allowed, `actor_type` is still required.
- Generic OpenAPI descriptions and field wording for the four access actions
  now say that a second grant revises a direct grant, a known email is granted
  immediately, and inherited grants and invitations are not updated or
  revoked.
- Demoting the last admin uses
  "Add another admin before changing the last admin's role." Revoke still uses
  "Add another admin before removing the last one." `LastAdminGuard` is
  unchanged.

### Upgrade notes
- No migration.
- Clients may omit `actor_type` on `grant_access` when granting a User and
  User is in `access_actor_types`.
- Last-admin role-change errors now use `errors.last_admin_role_change`.
- Host gems can override title and description per recordable type without
  changing Accessible's generic copy. Recording Studio API 0.23.0 reads the
  registered `openapi_for:` callable.

## [0.31.0] - 2026-11-12

### Added
- `grant_access` and `update_access` API/MCP describe list default roles
  from `RoleSet::DEFAULT_NAMES` on the `role` field. Types may declare
  others. Validation stays on `role_valid_for?`.
- `list_access` includes unclosed email invitations from
  `AccessInvitation.pending_rows_for`. Those rows use `status: pending`
  (or `expired`), plus `email` and `role`. Direct and inherited grants
  use `status: granted`.

### Upgrade notes
- `list_access` `grants` is no longer grants-only. Pending invitation
  rows have no `actor`. Filter `status: granted` if you still want
  accepted grants alone.

## [0.30.0] - 2026-11-11

### Added
- `before_access_grant` runs before the new-access page
  (`source: :new_access`) and the invitation page
  (`source: :new_invitation`), after the existing access check. On new
  access, `role` and `actor` are nil and `granted_by` is the current
  actor. On the invitation page, `actor` is the signed-in invitee, `role`
  is the invitation role, and `granted_by` is the inviter.
  `GrantRefused` redirects or shows the alert the same way a refused write
  does. Any other error does not render the form. The write path is
  unchanged.

### Upgrade notes
- No migration. Leave `config.before_access_grant` unset and page
  behaviour stays the same.
- `:new_access` has a nil role and a nil grantee. `granted_by` is the
  current actor. `:new_invitation` uses the signed-in invitee, the
  invitation role, and the inviter, same as `:invite_acceptance`.

## [0.29.0] - 2026-11-11

### Added
- `config.before_access_grant` runs before a grant is created or its role
  changes. Default `nil` keeps current behaviour. The callable receives a
  frozen `GrantContext`. Raise `RecordingStudioAccessible::GrantRefused`
  (`message`, optional `redirect_to`) to refuse. Manage access redirects
  to that host path with `flash[:alert]`, or stays on the current page
  with the alert only. API `grant_access` / `update_access` return 422
  with the message (and `redirect_to` in the error details when set),
  not 500.
- The hook runs in `AccessGrantWriter#upsert_access_recording!` after the
  recording lock and built-in checks, so `grant_access`, `update_access`,
  invite acceptance, and access-request approval share one write path.
  Invite creation also runs it (`source: :invite`). Acceptance is the
  authoritative check.

### Upgrade notes
- Additive. Leave the config unset and nothing changes.
- Set `config.before_access_grant` for a host policy such as a seat cap.
  Count direct grants on the locked recording. This gem does not know
  about Stripe, plans, seats, or teams.
- `bootstrap_owner_access!` does not call the hook. A first owner is never
  blocked by default.
- `GrantRefused` is not wrapped in a service Result. Rescue it in a host
  controller if you call `grant_access` outside the mounted UI. Pass
  `redirect_to` when the host has a page that should show the flash.

## [0.28.0] - 2026-11-11

### Changed
- Default actor labels prefer a person's full name. `actor_label_for`
  (manage-access rows, API `list_access` `actor.label`, and other callers)
  joins `first_name` and `last_name` (blank parts skipped), then the same
  join on `RecordingStudioUser.profile_for(actor)`, then `name`, then
  `email`, then `Type #id`. One present part is used on its own. Host
  `config.access_management_actor_label` still wins.
- Manage-access list subtitles are the role only. Email is not repeated
  when the title is a name. Pending, expired, actor type, and inherited
  source stay on that line.
- Manage-access list items show a FlatPack avatar in the leading slot.
  The photo is duck-typed from `avatar` or `image` on the actor, then
  `RecordingStudioUser.profile_image_recording_for` when Users is loaded.
  Missing photos and pending invitations use FlatPack's user icon.
  `config.access_management_actor_avatar` replaces that default.

### Upgrade notes
- Behaviour change on the default label. People with a first or last name,
  or a Users profile, now show that name instead of email. Restore
  email-first labels with
  `config.access_management_actor_label = ->(actor) { actor.email }`,
  or keep a host callable that already sets the label.
- Hosts that copied the 0.27.1 list and joined `Role · email` when the
  title was a name should drop the email from the subtitle.
- Hosts that copied the manage-access list should pass `leading:` on
  each `FlatPack::List::Item` (photo or user icon). Restore a host photo
  with `config.access_management_actor_avatar`.

## [0.27.1] - 2026-11-11

### Changed
- Manage access lists people as `FlatPack::List` items (`layout: :items`,
  divider) instead of a `FlatPack::Table`. Each grant is one item: name as
  the title, role and email on a wrapping subtitle (pending invitations and
  inherited source stay on that line), and the existing actions dropdown as
  the trailing control. One markup at every width. Long emails wrap. When
  the title is already the email, the subtitle omits the email.
- `+ Access` and `Access requests` both sit in the outlined ButtonGroup
  overflow. A pending count is appended to the Access requests label so it
  still shows in the menu. The group still does not use `collapse: :menu`.

### Upgrade notes
- Hosts that copied the manage-access index should render
  `FlatPack::List::Component` / `FlatPack::List::Item` for people and
  inherited grants, not `FlatPack::Table`. Put `Access requests` in the
  ButtonGroup overflow (`overflow: true`) with `+ Access`. Do not set
  `collapse: :menu`.
- Grants, roles, policies, public helpers, and
  `config.access_management_copy` are unchanged.

## [0.27.0] - 2026-11-11

### Added
- `config.access_management_copy` retitles manage-access chrome for one
  recording. The callable receives `recording:` and `controller:` and returns
  nil, `{ scope: "featured_in.teams" }`, a hash of chrome keys, or both
  `scope` and `copy`. Lookup is host scope, then
  `recording_studio.accessible.*`. A missing host key, a raise, or junk
  keeps the defaults. Copy is resolved from the recording, never from a query
  param.

### Upgrade notes
- Additive. Default is nil, so existing screens keep current copy.
- Set `config.access_management_copy` when one recording needs different
  titles (for example Teams). A host locale file still changes every
  manage-access screen.
- Chrome only: titles, empty state, + button, requests title, access menu
  default, and the generated `recording_access_management_link` default.
  Flashes, errors, mail, invitation accept, role names, and
  `recordables.access.label` are unchanged.
- Regenerating `recording_studio_accessible:access_management --link-helper`
  switches the generated link default from hardcoded English to this lookup.

## [0.26.0] - 2026-11-11

### Changed
- `revoke_access`, `update_access` (when a role drops below admin), and
  `VoidDependentAccesses` refuse a write that would leave a recording with no
  effective admin. Effective admin is a kept, ranked `:admin` grant on the
  recording or an ancestor, the same resolution as `authorized?` /
  `AccessGrantList`. Pending invitations, trashed grants, and dependents whose
  manager is invalid do not count. The whole write rolls back. Destroying the
  recording itself is not guarded. `revoke_access_invitation` is not blocked.

### Added
- `RecordingStudioAccessible::LastAdminError` and copy key
  `recording_studio.accessible.errors.last_admin` ("Add another admin before
  removing the last one."). The manage-access UI flashes that text. Recording
  Studio API `update_access` and `revoke_access` return 422 with the same
  message.
- `allow_last_admin_removal: true` on `revoke_access` and `update_access`,
  passed through to the dependent-void cascade, for teardown and staff scripts.

### Upgrade notes
- Mild behaviour change. A host that relied on removing the last admin (for
  example emptying a workspace before delete) should pass
  `allow_last_admin_removal: true` or destroy the recording instead.
- Helper signatures stay compatible. The new keyword defaults to `false`.

## [0.25.0] - 2026-11-10

### Added
- Recording Studio API member actions `list_access`, `grant_access`,
  `update_access`, and `revoke_access` (`capability: :accessible`,
  `required_role: :admin`). They wrap the same policy and services as the
  manage-access UI. Inherited grants appear in `list_access` and cannot be
  updated or revoked. An email grant uses `invite_access`.
- `RecordingStudioAccessible.update_access` and `revoke_access` facades next
  to `grant_access`.

### Upgrade notes
- Additive. The gem does not depend on Recording Studio API. Actions register
  only when that gem is loaded. Current RS_API still needs each type API to
  list the actions in `capability_actions`. A later RS_API release may enable
  them for types that already declare `:accessible`.
- `RecordingStudio::Access` is not an API resource. List rows name the actor
  and the source recording only. `list_access` does not include pending
  invitations.
- `grant_access` with `actor_id` requires `actor_type` and only grants types
  the manage-access UI can grant. Email remains the people invite path.
- Shared roots 404 on every access action, matching the UI. `actor_type` is
  allowlisted before constantize. A host registration of the same action name
  with a different `required_role` is left in place and warned.

## [0.24.2] - 2026-11-05

### Changed
- Lockfiles move to Rails `8.1.4.1`, rack `3.2.8`, nokogiri `1.19.7`,
  loofah `2.25.3`, and rails-html-sanitizer `1.7.2`. Dummy also moves
  net-ssh to `7.3.8`. Bundler also pulled `io-console` `0.9.5`.

### Upgrade notes
- Run `bundle update rails rack nokogiri loofah rails-html-sanitizer`
  (and `net-ssh` if you lock it) so hosts pick up the same floors.

## [0.24.1] - 2026-11-04

### Changed
- Development pins move to Recording Studio `v6.3.0`, FlatPack `v0.1.341`,
  Users `v0.26.6`, Metrics `v0.7.2`, and Cache `v0.6.2`. Dummy also pins
  Root Switchable `v0.11.4`, Internationalization `v0.2.0`, and
  Notifications `v0.14.7`. Trashable is `v0.12.2`. Admin stays at
  `v2.5.1`. view_component stays at `4.19.0`.
- Cache, Users, Metrics, Internationalization, and Notifications now
  declare `recording_studio >= 6.1.0`, so Bundler no longer needs
  `test/support/widen_recording_studio_requirement.rb`.
- Lockfiles did not pick up extra RubyGems version changes besides those
  companion pins. Dummy Internationalization in the lockfile moves from
  `0.1.2` to `0.2.0` to match the `v0.2.0` tag. Cache in both lockfiles
  moves from `0.5.0` to `0.6.2`.
- Manage access keeps `Access requests` (and its pending count) in the
  outlined ButtonGroup row at every width. `+ Access` sits in that group's
  overflow menu. The group does not use `collapse: :menu`.

### Upgrade notes
- Point development and dummy Gemfiles at the tags above and run bundle
  update for those gems. The gemspec floor stays `recording_studio ~> 6.1,
  >= 6.1.0`.
- Hosts that copied the manage-access index should keep `Access requests`
  with `overflow: false` and put `+ Access` in the ButtonGroup overflow
  (`overflow: true`). Do not set `collapse: :menu`; that hides the pending
  count on phones.

## [0.24.0] - 2026-10-29

### Added
- `RecordingStudioAccessible.recordings_for` returns the direct child
  recordings one actor can access under a parent recording.
  `recording_ids_for` returns those ids. A ranked floor uses the same
  rule as `authorized?`. A blank floor keeps any effective grant.

### Upgrade notes
- Additive API. `authorized?`, grant writers, and `root_recordings_for`
  keep their current behavior.
- A blank `minimum_role` (`nil`, `""`) keeps a child that has any
  effective grant, including an unranked name such as `download`. That
  matches `root_recordings_for`. A ranked floor still uses
  `authorized?`. A present unranked floor (`:download`) stays empty.
- `recordings_for` returns an `ActiveRecord::Relation`.
  `root_recordings_for` returns an Array.
- The relation includes kept children only. A trashed child can still pass
  `authorized?` and stays out of this list.
- The actor is exact. Through-access stays on `authorized_through?`.

## [0.23.1] - 2026-10-28

### Changed
- Split `Configuration` into focused mixins so size cops apply without excludes.

## [0.23.0] - 2026-10-27

### Behaviour changes
- The default current-actor resolver reads `Current.actor`. It no longer
  falls back to `controller.current_user`, public or private, and no longer
  swallows errors. Hosts must set `Current.actor` or set
  `access_management_current_actor_resolver`.
- A present `config/recording_studio_accessible.yml` that cannot be parsed
  now fails at boot. A missing file still leaves configuration defaults.

### Changed
- Gem-suite tests no longer swap `RecordingStudio::Recording`, `Access`,
  `User`, `Current`, `ActiveRecord`, or `AccessGrantedMailer` with
  `const_set`. PORO cases that need those host constants now boot the dummy
  app under `test/dummy/test/unit/` and stub through Minitest or the public
  API. Helper tests use the real FlatPack components.

## [0.22.2] - 2026-10-27

### Changed
- Access request modals use FlatPack Modal. Open access-request dialogs
  still hide on `turbo:before-cache`, so Back/Forward does not restore a
  stale open modal. The request message uses Quote, modal headings use
  PageTitle (subtitle markup is `mt-2 text-lg`), and gate answers use
  List. Manage access actions use ButtonGroup. Table cells keep the
  table's own cell chrome instead of extra spans.
- `access_person_cell`, `access_actor_type_cell`, `access_role_cell`,
  `inherited_access_source_cell`, `inherited_access_source_role_cell`,
  `pending_invitation_role_cell`, and `inherited_access_actions_cell`
  return plain strings instead of styled spans. Person names no longer
  use `font-medium`.
- FlatPack stays at `0.1.319` or newer. ButtonGroup `variant: :outlined`
  first shipped in `0.1.307`.

### Removed
- Dummy `FlatPack::Tree` stand-in. The dummy tree page uses the real Tree
  component.

## [0.22.1] - 2026-10-27

### Changed
- Development pins move to FlatPack tag `v0.1.320`, Trashable `v0.12.0`,
  Attachable `v0.22.0`, Users `v0.25.2`, and Metrics `v0.6.1`. Dummy also
  pins Root Switchable `v0.11.0` and Notifications `v0.13.1`. Recording
  Studio stays at `v6.1.0`. Admin stays at `v2.5.1` because `v2.7.0`
  depends on `recording_studio_logs`.
- Cache, Users, Metrics, Internationalization, and Notifications still
  declare `recording_studio ~> 4.2`. Dummy Bundler still loads
  `test/support/widen_recording_studio_requirement.rb` so those gemspecs
  accept `6.1.0`.
- Install and access-management generators copy the access-granted mailer templates from one source.

### Removed
- Stop tracking SimpleCov `coverage/` output.
- Drop the dummy app's unused Rails-new GitHub workflow and Dependabot files.
- Remove leftover dummy scripts, the copied Flatpack page-nav controller, and the unused SVG icon sprite.
- Dummy FlatPack prepends for Root Switchable PageNav keywords and Card
  `style:`. Root Switchable `v0.11.0` no longer needs them.
- Dummy `UsesDefaultLayout` stub. Trashable `v0.12.0` no longer includes
  that removed Recording Studio module.

## [0.22.0] - 2026-10-26

### Changed
- Engine screens use Recording Studio's layout lookup. `config.layout` is
  `nil` until a host sets it. `nil` uses `RecordingStudio.configuration.layout`,
  then `recording_studio/default_layout`.
- Page titles come from `content_for :title` and `content_for :subtitle`.
  Back and close use `flat_pack_page_nav`. Manage access puts `+ Access`
  and `Access requests` in `recording_studio_page_nav_right`. The
  `+ Access` label is the button text, with no extra plus icon. Both
  actions use the default button style. Pending
  access requests on that recording add a count on `Access requests`.
  The direct-access table has no "People with access" section title.
  Access request filters are Flatpack pills. The active filter is the grey
  pill. A pending request badge uses the primary style. Approved and denied
  badges use the default style. On one request, the date is the page
  subtitle under the heading. The message stays in the page.
- Access-request modal frames still render with no document layout. On a
  full page, the same step shows one heading from the layout.
- Development pins move to `recording_studio` `v6.1.0` and `flat_pack`
  `0.1.319`. The gemspec floor is `~> 6.1`, `>= 6.1.0`.
- The access request list uses one Review button in the Actions column.
  The list has no note column. Review opens the request page in a modal,
  with the same heading, date, quoted message, gate answers, and Approve
  and Deny tabs. The Approve tab submits with Approve. The Deny tab submits
  with Deny. A save from that modal returns to the current filter. A save
  from the full request page stays on that page. The name still links to
  the request.

### Removed
- `recording_studio_accessible/blank` and
  `recording_studio_accessible/access_request` layouts.
- `accessible_document_attributes` and
  `recording_studio_accessible_flash_style`.

### Upgrade notes
- No migration. Install Accessible `0.22.0` with Recording Studio `>= 6.1.0`
  (this repo tests `v6.1.0`) and Flatpack `0.1.319`. Trashable stays
  `recording_studio_trashable ~> 0.10`. Do not add `recording_studio_user`
  to the Accessible gemspec.
- Leave `config.layout` unset to use the core layout, then the default
  shell. Set `RecordingStudio.configuration.layout` for every gem, or set
  `RecordingStudioAccessible.configuration.layout` for these screens only.
  A callable is `->(controller:) { "admin" }` and must return a layout name,
  `nil`, or `false`. A blank name or a positional parameter raises when you
  assign it. A bad return value raises when the screen renders.
- `false` skips the document layout and does not fall through to the core
  layout. Access-request Turbo frames still skip the layout, and they do
  not call a layout callable.
- A denied actor still fails closed before a layout callable runs.
- The date on a request page is the subtitle. A copied `access_requests/show`
  view that still prints the date in the body shows it twice until that
  copy moves the line into `content_for :subtitle` and the modal heading.
- Host `layout` `only` / `except` conditions no longer wrap these screens.
  The default shell does not set `html lang`. A host layout can.
- Delete host copies of the blank and access-request layouts. Replace an
  inline page title with `content_for`. Replace an inline page nav with
  `flat_pack_page_nav`. `FlatPack::Card` no longer accepts `style:`.
- Manage access no longer registers `+ Access` or `Access requests` with
  `register_page_nav`. Those actions render in
  `recording_studio_page_nav_right`. A host layout must render
  `:page_nav_right` or the buttons stay hidden. A copied
  `recording_accesses/index` view needs the same move.
- Sibling gems that still require `recording_studio` below 5 need a Bundler
  widen (see `test/support/widen_recording_studio_requirement.rb`) until
  those gems declare `>= 6.1.0`.
- Host copies of the access request list that still render an actions menu,
  or separate Approve and Deny buttons, need one Review button. The label is
  `requests.review`. Drop the note column from a copied list. Review loads
  the request page with `presentation=modal`. A copied `access_requests/show`
  view should quote the requester message and label the submit buttons
  Approve and Deny. A save from that modal returns to the list and keeps the
  filter. A save from the full request page stays on that page. A decision
  posted from the collection list returns to that list. A decision posted
  from any other list URL returns to that recording's request list, on the
  same filter.

## [0.21.0] - 2026-10-21

### Added
- `recording_studio_accessible_access_menu_item(recording, dropdown)` adds an
  Access row to a Flatpack `Button::Dropdown`. The label is
  `recording_studio.accessible.manage.access_menu` ("Access"). Pass `label:`
  to override it for one call. The row links to the same manage-access path
  as `recording_studio_accessible_avatars`. A badge shows how many people
  have access (`scope:` defaults to `:direct`, same as the avatar helper).

### Upgrade notes
- No migration. The avatar-group button is unchanged, including the `+ Access`
  label when nobody has an avatar yet.
- Hosts that copy `config/locales/en.yml` into another locale should add
  `manage.access_menu`. A missing translation still falls back to English
  through `Copy.t`.
- Flatpack dropdown items have a leading icon and a trailing badge. They do
  not have an avatar slot, so this row uses the badge for the count.

## [0.20.1] - 2026-10-20

### Added
- `config.layout`, a layout name or a callable (`controller:` keyword). When it
  is unset, each engine screen keeps the layout it uses today. Mounted docs
  stay on the host layout. Manage access, invitations, actor access points,
  and access-request pages stay on the engine layouts.

### Changed
- Development and dummy pins move to `recording_studio` `v4.7.1`, `flat_pack`
  `v0.1.275`, `recording_studio_trashable` `v0.11.2`, `recording_studio_admin`
  `v2.5.1`, and the other Recording Studio release tags named in the Gemfiles.
  The core gemspec floor is `~> 4.7, >= 4.7.1`. Trashable stays `~> 0.10`.
  `recording_studio_user` stays out of the gemspec.
- Engine page nav uses Flatpack's ordered rows (`with_close`). The close href
  is still a known route or the validated same-origin navigation helper.
- The manage-access primary button says `+ Access`. The new-access page is
  titled `Share access`, and its submit button says `Give access`. The role
  field is Flatpack's button radio group, with an icon on each role. The
  param stays `access[role]` and the role values are unchanged.
- Engine forms use Flatpack's medium width (`max-w-xl`, the same cap as a
  medium Flatpack modal). Phone screens stay full width of their container
  because that cap is wider than a phone.
- Share access, edit access, and access-request submit buttons have `pt-6`
  above them. Edit access is not wrapped in a card, so the form lines up with
  the title the same way Share access does. Width stays `max-w-xl`.

### Upgrade notes
- No migration.
- Hosts that override an engine page nav view need `with_back`, `with_link`,
  `with_close`, `with_action`, or `with_item`. Flatpack 0.1.274 removed the
  old PageNav keywords, and they now raise. This repo pins Flatpack `v0.1.275`.
- Leave `config.layout` unset to keep current layouts. Set a layout name, or a
  callable, when engine screens should use a host layout. The callable runs
  while the screen renders. It does not replace authentication or access
  checks. A denied actor stays denied when the callable raises. Access-request
  modal frames still render without a document layout.
- Hosts and tests that assert the old labels need the new copy. `Add access`
  is `+ Access`. `New access` is `Share access`. `Create access` is
  `Give access`.

## [0.20.0] - 2026-10-16

### Fixed
- An unregistered access-request action uses the `:default` gate on the form
  and again when the request is created.
- One pending request per person and target is enforced inside the row lock
  and by a partial unique index on the live pending row.
- Leaving approved revokes the grant even when that grant recording is trashed.
- A manager can grant a role they hold or a weaker ranked role. An admin can
  grant any role that recording accepts.
- Unexpected service errors are logged and shown as a generic message.
- A disabled email gets the same code page as any other email. Visitor
  codes go through `RecordingStudioUser.request_otp!`. A throttled result
  shows the rate-limit message. Issued and suppressed results show the same
  code page.

### Added
- `RecordingStudio::AccessRequest`, a child recordable of the target. Submit,
  re-submit, approve, deny, and reopen each revise the snapshot and append
  an event, so who did it and when stay on the history.
- `RecordingStudioAccessible.request_access`, `transition_access_request`,
  `approve_access_request`, and `deny_access_request`. One open request per
  person and target. A manager can move a request among pending, approved,
  and denied. Approval grants access in the same transaction. Leaving approved
  revokes that grant. Returning to pending clears the review stamps.
- Visitor screens for email, code, the request, and the confirmation. Each
  works as a full page and inside a Flatpack modal. The email step shows the
  recording's name or title, asks for a name, and passes that name to
  `complete_email_proof!` when the account is created. The request form does
  not ask for a role. The manager chooses the role when approving. Visitor
  copy can be overridden per flow with `copy:` or an I18n scope.
- Optional pre-request gate, `register_access_request_gate`, keyed by the
  requested action. An unregistered action uses the `:default` gate. The step sits after
  the email code and before the note. `create` checks it again. Continuation
  URLs must stay on the same host. A raising gate shows an alert and does not
  record the request. Sanitized answers are stored as `gate_metadata` on the
  snapshot at submit and re-submit, and managers see them beside the note.
  The name is required only when the user model requires one. A signed-in
  person skips the email code. Visitors get an account through Recording
  Studio Users (`request_otp!`, `verify_otp!`, `complete_email_proof!`). There
  is no guest path.
- `access_request_modal` for locked screens. Approval sends the existing
  access-granted email. Managers get `AccessRequestSubmittedMailer`. Hooks:
  `:access_request_submitted`, `:access_request_approved`, `:access_request_denied`,
  `:access_request_reopened`. Denial mail is sent only when
  `access_request_denied_notifier` is set.
- Manager index for one recording or many. `access_requests_index` embeds the
  same slice the engine routes render. The host passes the recordings.
  `AccessManagementPolicy` decides which rows are visible. Pending is the
  default status filter. The name column shows the requester, with the email
  underneath, or the email alone when there is no name. Notes stay on one line.
  Several recordings add a linked recording column. The row menu moves the
  request to another status.
  Further pages load with Flatpack infinite scroll.
- The request page names who asked and which recording, then the message and
  the date. Gate answers sit flush with that text. Approve and Deny are underline tabs.
  Approve picks a role with inline radios and icons. Save runs that status transition.
  The page, the email step, the code step, and the request form each work as
  a full page and inside the access request modal.

### Upgrade notes
- Run `rails generate recording_studio_accessible:migrations` and migrate.
  New tables: `recording_studio_access_requests` and
  `recording_studio_access_request_intents`. `gate_metadata` is added to
  `recording_studio_access_requests`.
- Accessible does not depend on Users in the gemspec. Users already depends
  on Accessible, and a gemspec dependency would cycle. Hosts that want the
  email-code screens add `recording_studio_user` 0.24.0 (with notifications
  and cache) the same way Messages does. Visitor codes call `request_otp!`.
  Point `Rails.cache` at a shared atomic store, and add a case-insensitive
  unique index on `users.email`. Without Users, `request_access` still works
  for an existing signed-in actor; the email step tells the visitor that
  codes are unavailable.
- The approve role picker uses Flatpack `RadioGroup` `variant: :inline`
  (Flatpack 0.1.212 or newer). The dummy pins Flatpack `v0.1.248`.

## [0.19.1] - 2026-10-16

### Changed
- Development and dummy Gemfiles pin `recording_studio_trashable` at `v0.11.0`.
  The gemspec constraint stays `~> 0.10`.

### Upgrade notes
- No migration. Hosts that resolve Trashable `~> 0.10` need no change.

## [0.19.0] - 2026-10-14

### Added
- English fallback for shipped `recording_studio.accessible.*` keys when the
  active locale has no translation: `Copy.t` / `accessible_t` route through
  `RecordingStudio.t`, which resolves loaded `:en` (host English overrides
  included), then the caller's `default:`, then the merged shipped-English
  table. This gem registers `config/locales/en.yml` at boot via
  `RecordingStudio::Translation.register_shipped_english`.
- Behavioral coverage: a locale with no translations renders loaded English on
  manage access; a boot-loaded host English override for the rarely shown
  `manage.expired` label wins on a real page; keys deleted from the loaded
  backend still render this gem's English through `RecordingStudio.t` (not
  "Translation missing", not a 500) with raise-on-missing on and off; en.yml
  drift guard rejects hand-copied English `default:`s; registration of this
  gem's `en.yml` path is asserted.

### Changed
- Depends on `recording_studio ~> 4.7` for `register_shipped_english`.
- Gem call sites look up copy through `Copy.t` / `RecordingStudio.t` so
  fallback English comes from the loaded `:en` backend or the registered
  gem-shipped table (no hand-copied Ruby string defaults that can drift).
- Public message constants (`GRANT_DENIED_MESSAGE`, bootstrap messages,
  duplicate-grant errors, recordable `LABEL`s / `WRITE_ERROR` /
  `NAME_DEFAULT`) remain for API compatibility; displayed copy no longer
  passes them as `default:`.

### Upgrade notes
- Install Accessible `0.19.0` with RecordingStudio `~> 4.7`. No migration.
  English hosts need no change.
- Hosts that enable raise-on-missing translations no longer raise for
  gem-shipped `recording_studio.accessible.*` keys looked up through
  `RecordingStudio.t` / `Copy.t` / `accessible_t` when the active locale
  lacks the key. Host overrides in the active locale still win; host `:en`
  overrides win on the loaded-English fallback step.
- Partial pluralization in a non-English locale (for example French with only
  `one`) still raises `I18n::InvalidPluralizationData` — the English fallback
  does not fill missing plural keys.
- A missing `_html` key with a caller `default:` now follows
  `RecordingStudio.t` / view `t` escaping (args escaped, template markup
  kept) instead of main's `Copy.t` whole-template escaping. No in-gem call
  site does this.
- `en.yml` is unchanged. Prefer `RecordingStudio.t` / `Copy.t` for gem keys
  when adding new call sites so missing locales keep the same fallback.

## [0.18.1] - 2026-10-14

### Changed
- `ControllerAuth#authenticate_recording_studio_actor!` logs a `Rails.logger.warn` naming the configured `authentication_method` when that hook is not defined on the controller. The response stays `:unauthorized` (same outcome as before).

### Upgrade Notes
- Install Accessible `0.18.1`. No migration. No API change.

## [0.18.0] - 2026-10-13

### Added
- `RecordingStudioAccessible::ControllerAuth` concern for sibling Recording Studio addon engines: class macro `recording_studio_auth config:, prefix:` wires authenticate + `Current.actor` before_actions and defines private one-line helpers (`authenticate_<prefix>_actor!`, `<prefix>_actor`, `current_<prefix>_root` helper, `set_<prefix>_current_actor`) so Rails does not treat them as actions.
- Shared helpers: `authenticate_recording_studio_actor!`, `recording_studio_actor`, `authorize_recording!(recording, role:)`, `current_recording_studio_root`, and `require_root!`.
- Divergence options for sibling gems:
  - status codes, `:head` / `:plain` / callable `response_style`, `plain_bodies`
  - `set_current_actor`, `actor_resolution` (`:current_then_method`, `:method_then_current`, `:method_only`, `:configured_as_is`)
  - method-name overrides (`authenticate_method`, `actor_method`, `set_current_actor_method`, `root_method`) for site_settings-style names
  - `authenticate: false`, `require_actor`, `on_missing_actor_for_root`, `actor_resolver`, `root_resolver` for stripe-style flows
- Macro guards: prefix must match `/\A[a-z_][a-z0-9_]*\z/`, second call raises, options are frozen, class attributes are class-only readers.
- Dummy-app coverage for the macro, each shared method, `action_methods` exclusion, blank `Current.actor` via `.presence`, nil-recording authorize, actor_resolution validation, site_settings names, and stripe require-root flow.
- Documents that `authentication_method` is the approved exception to “sign-in belongs in Users”: Users already depends on Accessible for permissions, so Accessible cannot depend on Users; hosts point the hook at Devise (for example `authenticate_user!`).

### Upgrade Notes
- Install Accessible `0.18.0`. No migration.
- Addon engines may replace duplicated ApplicationController auth with:

```ruby
include RecordingStudioAccessible::ControllerAuth

recording_studio_auth(
  config: -> { RecordingStudioX.configuration },
  prefix: :x
)
```

- Pass options only when a gem’s previous status codes, method names, or response style differed from the presskits defaults (`head :unauthorized` / `head :forbidden`). Host overrides of the generated private helpers keep working.

## [0.17.0] - 2026-10-13

### Changed
- Soft-trash predicates in dependent-access effectiveness and access-record
  lifecycle call `recording_studio_trashable_kept?` when present, otherwise
  fall back to `trashed_at.nil?` (same as main for duck-typed objects that
  expose `trashed_at` without Trashable helpers).
- Scope filters that were `where(trashed_at: nil)` now use additive
  `where(recording_studio_trashable_kept_sql)` (byte-equivalent kept filter).
  They do **not** call `recording_studio_trashable_active`, which
  `unscope(where: :trashed_at)` first and can diverge under a host
  `default_scope` that already constrains `trashed_at`.
- Depends on `recording_studio_trashable ~> 0.10` via
  `require "recording_studio_trashable/query"` only (Gemfile pin: git tag
  `v0.10.0`, `require: false`). Does not load the Trashable Rails engine,
  importmap/assets, `:trashable` capability, CopyHelper, or trash metrics.

### Upgrade Notes
- Install Accessible `0.17.0` and resolve `recording_studio_trashable` `~> 0.10`
  (git tag `v0.10.0` or equivalent). Prefer `require: false` plus Accessible’s
  query require; hosts that want Trashable UI still load the full engine
  themselves.
- No Accessible migration. Hosts that already have `trashed_at` keep the same
  active-row filtering; column-existence / `respond_to?(:trashed_at)` guards
  remain so boots without the column still work.
- Revoke / dependent void still hard-destroy Access recordings
  (`destroy!`). Accessible does not call `RecordingStudioTrashable.void_recording!`
  (that API is for soft-void writers such as Oauth).
- Partial-index `WHERE` clauses stay unqualified `trashed_at IS NULL` per
  Trashable guidance.
- Version is `0.17.0` (not `0.16.0`) so it does not collide with the open
  ControllerAuth PR `#34`, which reserves `0.16.0`.

## [0.15.0] - 2026-10-12

### Added
- English Rails I18n keys for HomeController demo method/invite copy, call-time recordable labels, and remaining user-facing service/validation errors under `recording_studio.accessible.*`.
- Host English override coverage: test-only fixture `test/dummy/test/locales/accessible_host_override.en.yml` plus an integration test that appends that file last to `I18n.load_path`, calls `I18n.backend.load_translations` on it, asserts a nested key wins on a real manage-access page, then restores the load path and a deep snapshot of the I18n backend (no bare `I18n.reload!`).
- Locale regression: every `lib/**/*.rb` file must not mention `i18n.load_path` / `I18n.load_path`. Unit tests seed gem English via `I18n.backend.store_translations` instead of appending the locale file to the load path.
- Rendered-page asserts cover engine home snapshot labels (methods, user invites, email preview).

### Changed
- Creation-guard and bootstrap/integrity failures resolve through `Copy.t(..., default: <constant English>)` while public message constants stay for API compatibility.
- Validation `errors.add` for former English-string types passes `Copy.t(..., default: <main's English>)` as the String type (ActiveModel 8.1 ignores `message:` for Strings); symbol-typed invitation errors keep `errors.add(attr, :sym, message: ...)`. In non-English locales, `errors.details` carries the translated string for those former String types.
- Recordable `recordable_type_label` / `recordable_name` / `audience_write_error` resolve at call time; `recording_studio_recordable label:` stays English (class-load DSL).
- Layout title / `application-name` meta pass an English `default:` so non-HTML surfaces never emit “Translation missing”.

### Upgrade Notes
- Install Accessible `0.15.0`. No migration.
- English hosts need no change. Copy new `recording_studio.accessible.home.methods.*`, `home.user_invites.statuses.*`, `home.user_invites.setup.*`, `recordables.*`, and `errors.*` keys into host locale files when translating.
- Hosts override by defining the same nested keys in their own `config/locales`. Public constants (`GRANT_DENIED_MESSAGE`, bootstrap messages, duplicate-grant errors, recordable `LABEL`s) remain; displayed copy follows the locale with those constants as `default:`.

## [0.14.0] - 2026-10-10

### Added
- Registrable action audiences (`public`, `signed_in`, `granted`, plus `register_audience`) and per-action host config `config.action_audiences`.
- `RecordingStudio::AccessConstraint` (workspace limit) and `RecordingStudio::AccessRule` (per-recording audience), with history, trash, and at most one live row per action per recording.
- Public API: `effective_audience`, `audience_options_for`, `set_audience!`, `set_audience_constraint!`, `granted_roles_for`.
- Persistent fallback: narrowing a workspace rewrites now-disallowed descendant rules to `granted` with an `audience_fallback` event. Relaxing never restores the old audience.
- `:action_audiences` capability so hosts opt types in independently of `:accessible`.

### Changed
- `authorized_action?` uses audience resolution for actions listed in `action_audiences` (audience predicate, or granted when `granted_override` is on). Unconfigured actions keep their existing policies.
- `register_audience` raises if the name is a built-in (`public`, `signed_in`, `granted`) or the internal `denied` sentinel.
- `set_audience!` locks the workspace root (then the target recording) and re-checks the allowed set inside the transaction so a concurrent workspace limit cannot leave a now-disallowed audience stored.
- Fallback events include the rule revision id in their idempotency key.
- Boot logs a warning when `config.action_audiences` takes over an action that already has a host `define_action` policy.

### Upgrade Notes
- Install Accessible `0.14.0`, then run:

```bash
bin/rails generate recording_studio_accessible:migrations
bin/rails db:migrate
```

- Existing apps do nothing until they set `config.action_audiences` and enable `:action_audiences` on the types that should hold rules and workspace limits.
- Copy `recording_studio.accessible.audiences.*` into host locale files when translating picker labels.
- `granted` stays in every allowed set. An action with no valid `granted_roles` is denied.
- Narrowing host `config.action_audiences` does not rewrite stored rules; only `set_audience_constraint!` persists fallback.
- No audience UI ships here. Host screens should use `audience_options_for` with Flatpack `RadioGroup`. Staff limits belong in Recording Studio Admin.

## [0.13.0] - 2026-10-09

### Added
- English Rails I18n keys for remaining gem views: actor access points and engine demo/docs home pages (`home.*`, `actor_access_points.*` under `recording_studio.accessible`).

### Changed
- Actor access points and engine home demo screens resolve static interface copy through `accessible_t` / `Copy.t` (English output unchanged).
- Actor access point role cells use `accessible_role_name` so role labels follow `recording_studio.accessible.roles.*`.
- `Copy.role_name` returns an empty string for nil or blank roles instead of looking up the roles hash.

### Upgrade Notes
- Install Accessible `0.13.0`. No migration.
- English hosts need no change. To translate the new screens, copy `recording_studio.accessible.actor_access_points.*` and `recording_studio.accessible.home.*` into host locale files.
- Engine demo/docs home copy is now overridable; controller-supplied method and invite-status examples stay English developer content.

## [0.12.0] - 2026-10-08

### Added
- Customer invitation, mail, and manage-access copy uses Rails I18n under `recording_studio.accessible.*`. The gem ships English only in `config/locales/en.yml`.
- `config.access_notification_locale` lets the host pick the locale for invitation and access-granted mail. Default is the current locale. No new database column.

### Changed
- Dummy pins FlatPack `v0.1.208` and adds Recording Studio Internationalization (dummy only) with a French locale file covering every engine key.

### Upgrade Notes
- Install Accessible `0.12.0`. No migration.
- Copy `recording_studio.accessible.*` into host locale files for other languages.
- Config callables for subjects, actor labels, and missing-actor errors still win over locale defaults.
- Role labels look up `recording_studio.accessible.roles.<name>` and fall back to humanize for custom host roles.
- Invitation and access-granted mail render inside `I18n.with_locale`. Override with `access_notification_locale` when the host already knows the recipient's language.

## [0.11.2] - 2026-10-06

### Changed
- Dummy credentials use the shared Recording Studio development master key. `RAILS_MASTER_KEY` writes gitignored `test/dummy/config/master.key`.

## [0.11.1] - 2026-10-02

### Changed
- Development and dummy companion pin for RecordingStudio moved from git tag `v4.2.0` to `v4.2.2` (gem version `4.2.1`).

## [0.11.0] - 2026-10-02

### Added
- `accessible_roles` declares the direct role names for one recordable class. A class with no declaration still uses `view`, `edit`, and `admin`.
- `RecordingStudioAccessible.authorized_for_any_role?` walks the existing access path and returns true when the actor has any listed role.
- `RecordingStudioAccessible.authorized_for_role?` matches one exact role name on that same path.
- `RecordingStudioAccessible.roles_for` and `role_valid_for?` read the role names for a recording.

### Changed
- `recording_studio_accesses.role` stores the role name as a string. The migration converts `0`, `1`, and `2` to `view`, `edit`, and `admin` only after it checks that no other integer is stored.
- Grant, update, and invitation writes accept a role only when the target context declares it. Authorization matching does not reject an ancestor role for being outside the target context's list.
- Manage access role choices come from the target context. Labels are the humanized role names.
- A dependent grant whose role, or whose manager role, is outside `view`, `edit`, and `admin` fails with "Dependent access requires a ranked role". Ranked dependent grants stay on the existing cap.

### Upgrade Notes
- Install Accessible `0.11.0`, then run:

```bash
bin/rails generate recording_studio_accessible:migrations
bin/rails db:migrate
```

- No model changes are required. Existing `authorized?` checks keep the `view < edit < admin` hierarchy.
- `RecordingStudio::AccessRoles::ORDER` is unchanged and is not a host setting.
- A context that omits `admin` cannot use `bootstrap_owner_access!`, because that command still grants `admin`.
- Dependent grants still require a ranked role on both sides. Custom names stay on independent grants and on `authorized_for_role?` / `authorized_for_any_role?`.
- Rollback of the role-column migration is allowed only while every role is `view`, `edit`, or `admin`. A custom role name stops the rollback so it is not rewritten.

## [0.10.1] - 2026-10-01

### Fixed
- Manage access "People with access" rows render inside the table columns. Grant and invitation cells were written into the row before the cells, so the browser lifted them out of the table.

### Changed
- The dummy Tailwind entry no longer redeclares FlatPack color or radius tokens. `data-theme="rounded"` is the theme that shows.

### Upgrade Notes
- Install Accessible `0.10.1`. No migration.
- Hosts that copied the old dummy Tailwind token block (`--color-primary`, `--radius-md`, and the related `--color-fp-*` names) into their own stylesheet should remove it so `data-theme="rounded"` can apply.

## [0.10.0] - 2026-10-01

### Added
- Pending access invitations. `AccessInvitation` stores intent for an email that does not yet belong to an actor. `RecordingStudio::Access` remains the only authorization record.
- `RecordingStudioAccessible.invite_access`, `accept_access_invitation`, and `revoke_access_invitation`.
- `AccessInvitationMailer`, plus engine routes to show, accept, resend, and cancel an invitation.

### Changed
- An unknown email in the mounted access-management flow now creates a pending invitation. The default missing-actor handler used to return a not-found error for that email.
- `invite_access` returns success only after the configured invitation notifier hands the message off. A failed notification leaves the invitation row in place and returns an error. A later invite or resend can retry delivery. A failed resend does not replace a token that was already delivered. The new token, role, manager, expiry, and last sent time are stored only after the replacement handoff succeeds.
- Invitations do not authorize anyone until accepted. `authorized?` and `role_for` ignore them.

### Upgrade Notes
- Install Accessible `0.10.0`, then run:

```bash
bin/rails generate recording_studio_accessible:migrations
bin/rails db:migrate
```

- To keep the previous unknown-email behavior, return `MissingActorResolution.invalid(...)` from the missing-actor handler.
- A custom `access_invitation_notifier` reports success with a truthy handoff, such as the delivered mail. Return `false`, `nil`, or an object whose `success?` is false to report failure. A raised error is also failure. The default notifier fails when it cannot build an acceptance URL, and it does not send that mail.

## [0.9.1] - 2026-09-02

Cloud Agent Builds for this gem now match Billing 0.9.13. Boot files are
tracked. A warm snapshot skips provision and still fetches skills.

### Added
- `.cursor/fetch-skills.sh`, `.cursor/install.sh`, `.cursor/start.sh`, and
  `.cursor/environment.json` for Cloud Agent boot. Install skips apt,
  ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are
  already usable. A skippable provision failure does not fail the Build.
  Fetch-skills always runs last. Start only brings PostgreSQL up.

### Upgrade Notes
- No host or schema changes. Rebuild the Cloud Agent environment with Draft
  off so Build loads the pack.

## [0.9.0] - 2026-09-01

### Added
- Dependent grants now void when the manager Access recording is moved.
  Dependents stay at the old node and are destroyed; they do not follow the
  manager to the new parent. Moveable's `move_to!` updates
  `parent_recording_id` (and `root_recording_id` on a cross-root transfer);
  Accessible hooks that Recording lifecycle instead of adding a second ACL.

### Changed
- `VoidDependentAccesses` / `VoidDependentAccessesJob` accept `moved: true`
  so a manager move voids dependents even when they would still look
  same-root/role-capped until the grant is gone.

### Upgrade Notes
- Install Accessible `0.9.0`. No new migration.
- Independent grants are unchanged: they are not voided or relocated when a
  manager Access moves.
- Role-weaken via revise already voided dependents in 0.8.0 (it is not a
  silent clamp to the lower role). Trash and destroy still void dependents.
- `authorized?` still fail-closes off-root/weaker immediately. Void on move
  is the reconnect floor so the dependent is gone, not a stale sibling at
  the old node.

## [0.8.0] - 2026-09-01

### Added
- Dependent Access grants: `grant_access` can pass `depends_on:` with another
  Access recording on the same root. The dependent role cannot exceed that
  manager grant's role.
- `authorized?` and `role_for` re-check the manager invariant at authorize
  time and fail closed if the manager Access is missing, trashed, off-root,
  or weaker than the dependent — even if a void job has not run yet.
- `VoidDependentAccesses` / `VoidDependentAccessesJob` void dependent grants
  when a manager Access is revised, trashed, or destroyed.
- `depends_on_recording_id` on `recording_studio_accesses` stores the manager
  Access recording id (stable across `revise`).

### Upgrade Notes
- Run `bin/rails generate recording_studio_accessible:migrations` then
  `bin/rails db:migrate` to add `depends_on_recording_id`.
- Independent grants are unchanged. To cap a grant by another Access recording:

  ```ruby
  result = RecordingStudioAccessible.grant_access(
    recording: recording,
    actor: actor,
    role: :view,
    manager_actor: current_actor,
    depends_on: manager_access_recording
  )
  ```

- `manager_actor` is still who performed the grant. `depends_on` is the Access
  recording this grant is capped by and dies with. Do not add a second ACL.

## [0.7.0] - 2026-08-21

### Added
- `bootstrap_owner_access!` now also grants the first `:admin` on an empty
  accessible child under a shared root (for example a MessageGroup under dummy
  `MessageRoot`, or a Profile under a shared People root).

### Changed
- **Breaking dependency floor:** requires RecordingStudio `~> 4.2` (tested
  against `4.2.0`).
- Dummy app pins RecordingStudio `v4.2.0`, RecordingStudioRootSwitchable
  `v0.5.0`, and FlatPack `v0.1.133`.
- Dummy seeds bootstrap the first MessageGroup owner, then use `grant_access`
  for later members (including the through-workspace grant).
- Dummy home lists seeded message groups under the shared messages root.

### Upgrade Notes
- Upgrade RecordingStudio to `4.2.0` or newer before installing Accessible
  `0.7.0`.
- Call `bootstrap_owner_access!` on an empty owned root **or** on an empty
  accessible child under a shared root. Shared roots themselves stay rejected
  with the same message as `grant_access`.
- 0.6.1 returned `"Recording must be a root recording"` (`NON_ROOT_MESSAGE`)
  for a Profile under shared People (and dummy MessageGroup under MessageRoot).
  0.7.0 succeeds on that shape; the method still returns a result object.
- Do not bootstrap a Folder or Page under an owned Workspace just because it is
  empty.
- After a successful bootstrap, continue using `grant_access` for invites.
  Do not add an `access_management_authorizer` mutex, ENV bootstrap, or
  `AccessCreationContext.allow` workaround.
- Dummy companion pins: RecordingStudio `v4.2.0`, Root Switchable `v0.5.0`,
  FlatPack `v0.1.133`. FlatPack 0.1.133 buttons use `href:` (not `url:`),
  sidebar items use `text:` (not `label:`), and PageNav close uses
  `anchor_href:`.

## [0.6.1] - 2026-08-20

### Added
- `RecordingStudioAccessible.bootstrap_owner_access!` and
  `Services::BootstrapOwnerAccess` for the first `:admin` grant on an empty
  owned root recording, using the same Access write path as `grant_access`.
- Shared grant writer (`Services::AccessGrantWriter`) shared by grant and
  bootstrap so bootstrap cannot invent a parallel Access creation path.
- `SharedRootAccess.target?` also consults `RecordingStudio.shared_root_type?`
  when available, so shared-root grant surfaces fail closed consistently.

### Changed
- Dummy seeds bootstrap owned demo roots with `bootstrap_owner_access!` and
  create further demo grants through `grant_access` instead of
  `AccessCreationContext.allow`.
- Dummy `access_actor_types` include `Workspace` so seed through-actor grants
  stay on the supported grant path.

### Fixed
- `ensure_current_impersonator_accessor!` now uses `method_defined?` and clears
  stale same-named `CurrentAttributes` instances after `Current` is replaced,
  so grant/bootstrap/integrity writes do not call a missing `impersonator`
  method.

### Upgrade Notes
- Replace demo ENV authorizer patterns and host-facing
  `AccessCreationContext.allow` first-owner setup with
  `RecordingStudioAccessible.bootstrap_owner_access!(recording:, actor:)`.
- Call bootstrap only on owned roots (`shared: false`). Shared roots remain
  rejected; put grants on descendants beneath the shared root.
- After a successful bootstrap, continue using `grant_access` for invites and
  membership. The default `access_management_authorizer` is unchanged.
- Intended consumers: host apps and `recording_studio_users` create-first-root.
  Root Switchable should select the bootstrapped root afterward.

## [0.6.0] - 2026-08-20

### Added
- Shared-root access rules for RecordingStudio core 4.1: refuse new or updated direct grants on shared roots, keep revoke available for legacy grants, and hide mounted access management on shared roots.
- `RecordingStudioAccessible::SharedRootAccess` helper and `Compatibility.access_management_allowed?` for shared-root-aware access-management checks.
- `root_recordings_for` and `root_recording_ids_for` now exclude shared roots from actor-owned bucket lists while descendant authorization continues to work.

### Changed
- **Breaking dependency floor:** requires RecordingStudio `~> 4.1` (tested against `4.1.0`).
- Dummy app pins RecordingStudio `v4.1.0` and RecordingStudioRootSwitchable `v0.4.0`.
- Dummy `MessageRoot` is now a shared root without `:accessible`; `MessageGroup` remains the accessible host type under it.
- Dummy Tailwind now scans Bundler gem paths (including rbenv installs) and pins Turbo so FlatPack layout, buttons, and sidebar controllers load.

### Upgrade Notes
- Upgrade RecordingStudio to `4.1.0` or newer before installing Accessible `0.6.0`.
- Declare shared roots with `shared: true` on root recordables, but do **not** enable `:accessible` on shared root types. Enable `:accessible` on domain children beneath the shared root instead.
- New grants and updates on shared roots fail with: "Grant access on objects below a shared root, not on the shared root itself." Revoke legacy shared-root grants if needed.
- `root_recordings_for` / `root_recording_ids_for` no longer return shared roots. Use descendant grants or product-specific listing when you need shared-root context.

## [0.5.1] - 2026-08-16

### Changed
- Development and dummy-app bundles now track RecordingStudio `3.0.3` and Rails `8.1.3.1`.
- Dummy app pins FlatPack `v0.1.129` (ViewComponent 4) and RecordingStudioRootSwitchable `v0.3.5` instead of floating GitHub `main` / older tags.
- Aligned the dummy Tailwind `@source` paths and FlatPack theme tokens with RecordingStudio 3.0.3 so FlatPack 0.1.129 component classes are included in the build.
- Aligned public gem lockfiles between the engine and dummy app for Devise, PostgreSQL, Tailwind, RuboCop, Turbo, Solid Queue, and related compatible updates. Puma 8, Solid Cable 4, SimpleCov 1, Brakeman 8, image_processing 2, and RecordingStudio 4.0 are intentionally deferred.
- Added `minitest-mock` for the engine test suite so Minitest 6 (pulled in by Rails 8.1.3.1) still supports the existing `Object#stub` helpers.

### Upgrade Notes
- Hosts already on RecordingStudio `~> 3.0` can keep that constraint. This release is tested against `3.0.3`.
- RecordingStudio `4.0.0` is not supported yet. `recording_studio_root_switchable` 0.3.5 still requires RecordingStudio `~> 3.0`.
- Dummy-app hosts that copy this Gemfile should pin FlatPack to a release tag. `v0.1.129` is a ViewComponent 4 upgrade from the previous `0.1.33` lock.

## [0.5.0] - 2026-08-12

### Changed
- Breaking: new polymorphic access grants now fail closed when `config.access_actor_types` is blank or `nil`. Configure an explicit allowlist such as `["User", "Workspace"]`, or opt in to arbitrary persisted actor types with the security-sensitive exact symbol `:all`. Existing grants continue to authorize and can still be updated or revoked.

### Fixed
- Effective hierarchy access resolution now selects the strongest valid role granted on the target recording or an applicable ancestor. Actors with weaker descendant grants and stronger ancestor grants may receive broader authorization results.
- Same-parent malformed direct-access duplicates now resolve deterministically to their strongest valid role, independent of row order.

### Added
- Added the dry-run-by-default `recording_studio_accessible:access_grants:integrity` task and lifecycle-backed repair service for inspecting and repairing malformed active duplicate grants without schema or RecordingStudio recording/recordable architecture changes.

### Upgrade Notes
- Before deploying, configure `config.access_actor_types` with the persisted polymorphic types that may receive new grants. A blank or `nil` value now rejects every new grant; use `:all` only when arbitrary persisted actor types are intentional.
- Audit authorization flows that treated a weaker direct descendant grant as a restriction. The effective role now uses the strongest valid grant on the target recording or any applicable ancestor.
- Run `bin/rails recording_studio_accessible:access_grants:integrity` before deployment to report malformed same-parent duplicates. Repair only after reviewing the report with `DRY_RUN=false` and a persisted manager actor GlobalID; no database migration is required.

## [0.4.1] - 2026-07-02

### Added
- Added `ActionRegistry` for centralized action authorization: host apps can register named actions with metadata and define authorization policies via `RecordingStudioAccessible.register_action` and `RecordingStudioAccessible.define_action`
- Added `CheckRegistry` for reusable authorization predicates: host apps can define named checks via `RecordingStudioAccessible.define_check` and evaluate them with `RecordingStudioAccessible.check`
- Added `RegistryClassMethods` module providing the full registry API surface: `registered_actions`, `registered_action?`, `action_registration_for`, `defined_actions`, `action_policies`, `action_defined?`, `defined_checks`, `check_defined?`
- Added `authorized_action?` as a first-class query method that delegates through the action registry to evaluate registered action policies
- Added `Configuration#register_action` and `Configuration#authorized_action?` convenience delegates for host app initializer usage
- Added comprehensive regression coverage for action registration, definition, authorization, metadata introspection, and deep-frozen immutable registries

### Changed
- Action definitions are deep-frozen after registration to prevent accidental mutation of policy procs and metadata
- Registry introspection methods are hardened with exhaustive coverage for edge cases around missing, unregistered, and undefined actions and checks

### Fixed
- Resolved RuboCop lint issues in registry source files

## [0.4.0] - 2026-07-01

### Added
- Added `RecordingStudioAccessible.authorized_through?` and `RecordingStudioAccessible.role_through` for explicit through-actor authorization checks
- Added `config.authorize_actor_through` so host apps can define when one actor may use another actor's direct access grants
- Added configurable access-actor allowlisting through `config.access_actor_types` to constrain which polymorphic actor types may receive new grants
- Added navigation URL sanitization for mounted access-management flows to reject unsafe redirect and anchor targets

### Changed
- `RecordingStudioAccessible.grant_access` now rejects disallowed actor types before creating or revising direct access grants
- Access lifecycle services now resolve the acting manager through the configured current-actor resolver when `manager_actor` is omitted
- The mounted workspace actor access-point page now authorizes against access-management policy and the resolved actor instead of relying on the broader mounted-page authorization
- Updated generator templates, README guidance, and the dummy app to document through-actor access, actor allowlisting, and mounted access-management behavior

### Fixed
- Hardened mounted actor access-point lookups to validate UUID and actor-type params and fail closed on malformed or unauthorized requests
- Hardened mounted access-management redirects by filtering unsafe `back_url` and `anchor_url` values
- Expanded regression coverage for through-actor authorization, actor access-point authorization, and manager-actor attribution during grant flows

## [0.3.2] - 2026-06-17

### Added
- Added configurable access avatar helper support through `RecordingStudioAccessible.configuration`
- Added generator support for initializer defaults used by access avatar helper configuration

### Changed
- Refined access avatar helper rendering to behave consistently with and without FlatPack availability
- Updated README guidance for configuring and using access avatar helpers

### Fixed
- Hardened avatar helper guard behavior to avoid runtime issues when FlatPack components are unavailable
- Expanded regression coverage for avatar helper and configuration behavior
- Hardened access grant validation to block duplicate active direct access recordings for the same actor under the same parent recording
- `RecordingStudioAccessible.grant_access` now consistently deduplicates pre-existing duplicate direct grants within the same parent scope before updating role state

## [0.3.1] - 2026-06-05

### Changed
- Updated Recording Studio Accessible for RecordingStudio `3.0.0` capability-owned child recordables
- Replaced addon-maintained `RecordingStudio::Access` parent injection and placement policy with RecordingStudio core capability enablement and parent checks
- Removed the addon-owned `recording_studio_accessible_children` workaround in favor of direct `RecordingStudio.enable_capability(:accessible, on: ...)` usage

### Fixed
- Updated the dummy app, README, and regression coverage to follow the final RecordingStudio 3 capability API
- Removed stale generated dummy app artifacts that caused RuboCop failures during full validation

### Upgrade Notes
- Breaking: host apps must use RecordingStudio `~> 3.0`
- `RecordingStudio::Access` remains child-only, but its effective parents now come from enabling the `:accessible` capability with `RecordingStudio.enable_capability(:accessible, on: YourRecordable)`
- Remove any `include RecordingStudioAccessible::AllowsAccessibleChildren` or `recording_studio_accessible_children :access` usage from host apps and replace it with direct RecordingStudio capability enablement
- Continue creating direct grants through `RecordingStudioAccessible.grant_access`; direct `RecordingStudio::Access` creation remains unsupported

## [0.2.1] - 2026-06-03

### Added
- `allow_accessible_children` declarations for hierarchy-aware recordables and matching dummy app coverage
- Focused regression coverage for placement policy, migration generation, access helpers, and RecordingStudio 2 access flows

### Changed
- Updated the `recording_studio` dependency target and compatibility layer for the RecordingStudio 2 follow-up release
- Refined direct-access queries, authorization helpers, and access record lifecycle handling for nested accessible content
- Refreshed the dummy app seeds and installation guidance to match the current RecordingStudio 2 setup

### Fixed
- `rake app:test` now runs the dummy app suite with the dummy app's Bundler context
- Removed redundant standard-library requires flagged by RuboCop

### Upgrade Notes
- If a host app expects child recordings to participate in access lookups, declare those relationships with `allow_accessible_children`

## [0.2.0] - 2026-06-03

### Added
- Initial extraction scaffold for Recording Studio Accessible
- Compatibility-aware access loading, generators, and dummy app demo

### Changed
- Direct creation of `RecordingStudio::Access` and direct access recordings is blocked when this addon is loaded
- The creation guards also apply in compatibility mode when RecordingStudio core still provides `RecordingStudio::Access`
- Host applications must use `RecordingStudioAccessible.grant_access` for new direct grants

### Upgrade Notes
- Replace any `RecordingStudio::Access.create!` plus `RecordingStudio::Recording.unscoped.create!` flow with `RecordingStudioAccessible.grant_access`
- Replace any `parent_recording.record(RecordingStudio::Access, ...)` usage with `RecordingStudioAccessible.grant_access`
- The supported service path centralizes placement checks, authorization, role validation, and duplicate direct-grant cleanup

[Unreleased]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.59.2...HEAD
[0.59.2]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.59.1...v0.59.2
[0.59.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.59.0...v0.59.1
[0.59.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.58.0...v0.59.0
[0.58.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.57.0...v0.58.0
[0.57.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.56.0...v0.57.0
[0.56.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.55.0...v0.56.0
[0.55.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.54.1...v0.55.0
[0.54.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.54.0...v0.54.1
[0.44.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.43.1...v0.44.0
[0.43.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.43.0...v0.43.1
[0.43.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.42.0...v0.43.0
[0.42.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.41.0...v0.42.0
[0.41.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.40.0...v0.41.0
[0.40.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.39.0...v0.40.0
[0.39.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.38.0...v0.39.0
[0.38.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.37.0...v0.38.0
[0.37.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.36.0...v0.37.0
[0.36.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.35.0...v0.36.0
[0.35.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.34.0...v0.35.0
[0.34.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.33.0...v0.34.0
[0.33.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.32.0...v0.33.0
[0.32.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.28.0...v0.29.0
[0.28.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.27.1...v0.28.0
[0.25.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.24.2...v0.25.0
[0.24.2]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.24.1...v0.24.2
[0.24.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.24.0...v0.24.1
[0.24.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.23.1...v0.24.0
[0.23.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.23.0...v0.23.1
[0.23.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.22.2...v0.23.0
[0.22.2]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.21.0...v0.22.0
[0.21.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.20.1...v0.21.0
[0.20.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.20.0...v0.20.1
[0.20.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.19.1...v0.20.0
[0.19.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.19.0...v0.19.1
[0.19.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.18.1...v0.19.0
[0.18.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.15.0...v0.17.0
[0.15.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.11.2...v0.12.0
[0.11.2]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.11.1...v0.11.2
[0.11.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.11.0...v0.11.1
[0.11.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.10.1...v0.11.0
[0.10.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.10.0...v0.10.1
[0.10.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.9.1...v0.10.0
[0.9.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.4.1...v0.5.0
[0.4.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.3.2...v0.4.0
[0.3.2]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.2.1...v0.3.1
[0.2.1]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/bowerbird-app/RecordingStudio_accessible/compare/v0.1.0...v0.2.0
