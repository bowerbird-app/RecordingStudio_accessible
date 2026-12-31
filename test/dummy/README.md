# Dummy App

This Rails app demonstrates **Recording Studio Accessible** as a separately installed addon on top of RecordingStudio. It pins RecordingStudio `v7.17.0`, RecordingStudioRootSwitchable `v0.22.1`, FlatPack `v0.5.42`, Trashable `v1.3.4`, Users `v0.59.0`, Metrics `v0.11.1`, Notifications `v0.32.2`, Admin `v2.34.1`, Orderable `v0.12.4`, and (dummy only) Recording Studio Internationalization `v0.3.1` so the demo matches the versions this addon is tested with. The importmap does not pin `flat_pack/heroicons`. Trashable is a dummy dependency. The app loads `recording_studio_trashable/query` so the kept filter is registered, and it does not load the Trashable engine. Accessible does not depend on Trashable. Layouts use FlatPack's rounded theme (`data-theme="rounded"`). The Tailwind entry scans component sources and does not redeclare FlatPack color or radius tokens. Dummy offers English and French. The language selector sits in the top nav, to the left of the workspace switcher. French keys live in `config/locales/fr.yml`. The engine does not ship French.

Dummy tests under `test/unit/` boot this app so they can use the real Recording, Access, User, Current, and FlatPack constants instead of swapping them in the gem suite.

## What it proves

- the host app installs `recording_studio_accessible` separately from `recording_studio`
- the addon mounts its own engine at `/recording_studio_accessible`
- seeded access data resolves through `RecordingStudioAccessible.role_for` and `RecordingStudioAccessible.authorized?`
- Workspace, Folder, and MessageGroup enable `:action_audiences` so the dummy can store per-action audience rules and workspace limits (API only; no picker UI)
- message groups demonstrate first-owner bootstrap on an accessible child under shared `MessageRoot`, then later members through `grant_access` (including `authorized_through?` with the demo workspace)
- the host app uses folders and pages as recordable demo content
- the demo initializer auto-creates missing users only to keep the walkthrough short; host apps should usually verify or route missing emails before granting access

## Quick Start

```bash
bundle install
bin/dev
```

`bin/dev` runs `bin/rails db:prepare` before starting Rails and Tailwind, so it will create or migrate the dummy database when needed.

The dummy Tailwind entry file scans FlatPack, RecordingStudio, and this addon's views/components. After changing companion gem pins, run `bin/rails tailwindcss:build` so utility classes from those gems are regenerated. The build first writes Bundler gem `@source` paths so FlatPack classes are included even when gems are installed outside `vendor/bundle`.

Then sign in with:

- Email: `admin@admin.com`
- Password: `Password`

Additional seeded users:

- `editor@admin.com`
- `viewer@admin.com`
- `page_owner@admin.com`
- `outsider@admin.com`

All use `Password`.

Cursor Cloud Agents start this dummy from the repo `.cursor/` hooks. Sign-in
is the same as above. See [Cursor skills in Cloud Agents](../../docs/cursor-skills.md).

## Seeded Workspaces

- `Accessible Demo Workspace` grants the admin root access, viewer access to all `access_user_*` accounts, and editor access to the Client onboarding folder.
- `Restricted Demo Workspace` grants only the admin root access and editor access to its Private planning folder. The viewer has no access, making it suitable for checking cross-workspace access controls.

## Seeded message groups

Shared-forest demo uses dummy class `MessageRoot` (`shared: true`). README examples may say `MessagesRoot` for the same pattern.

- `Client launch thread`, `Press photos`, `Caption notes`, and `Shared note 1` through `Shared note 9` sit under `Messages Root`.
- The first owner of each group is `admin@admin.com`, granted with `bootstrap_owner_access!`.
- Later access uses `grant_access`. `Client launch thread` also has the through-workspace grant. The viewer has a direct view grant on all twelve, so Shared with me has a second page.

Home and `/message_groups` both list groups the signed-in person can see.

## Useful Routes

- `/` - dummy app demo with seeded folders, pages, cards, message groups, and access results
- `/tree` - recording hierarchy using FlatPack Tree
- `/message_groups` - message groups under the shared messages root
- `/recording_studio_accessible` - addon status/demo page
- `/users/sign_in` - Devise sign-in page
