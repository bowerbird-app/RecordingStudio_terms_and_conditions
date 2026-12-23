# Recording Studio Terms and Conditions

A Recording Studio addon for terms and conditions.

- Rubygems: `recording_studio_terms_and_conditions`
- Module: `RecordingStudioTermsAndConditions`
- Source: [bowerbird-app/RecordingStudio_terms_and_conditions](https://github.com/bowerbird-app/RecordingStudio_terms_and_conditions)

This addon ships the **data shape, domain helpers, clickwrap Agree screen, embeddable Agree helpers, admin Terms screens, a public published URL, and a host gate**. Signed-in people who still need to accept the current published Terms and Conditions are sent to the same Agree screen. Signup records that acceptance from the notice beside the button. A later published Terms and Conditions version sends existing people back to Agree. A Privacy Policy publish does not. Hosts can drop `recording_studio_terms_agree` or `recording_studio_terms_continue_notice` onto a form.

## What's included

- **Recording Studio** 7 gem pinned and configured
- **Recording Studio Users Auth** (email, then password) with a pre-seeded admin user
- **Workspace**, **Folder**, and **Page** recordables seeded into the dummy host app
- **Terms** recordable (`RecordingStudioTermsAndConditions::Terms`, product label `"Terms"`) with Publishable opted in on the type. **Section** and **Clause** recordables sit under it. Staff and agents edit those. Release rebuilds the parent text.
- **Acceptance** append-only table for clickwrap receipts (not a recordable). New rows store a SHA-256 body digest of the live copy at accept time
- **Domain helpers** on `RecordingStudioTermsAndConditions`: `current_published_for` / `current_published_by_kind`, `pending_published_list` / `pending_published_for`, `accepted?`, `accepted_any?`, `accept!`, `requires_acceptance?`, `reaccepting?`, `reaccepting_actors_for`
- **Recording Studio API capability actions** (when Recording Studio API is loaded). Public reads: `terms_pending_published_list`, `terms_current_published_for`, `terms_accepted`. Admin authoring (operations API only): `terms_documents`, `terms_create`, `terms_update`, `terms_outline`, `terms_section`, `terms_clause`, `terms_changes`, `terms_preview`, `terms_add_section`, `terms_edit_section`, `terms_move_section`, `terms_remove_section`, `terms_add_clause`, `terms_edit_clause`, `terms_move_clause`, `terms_remove_clause`, `terms_release`, `terms_update_publishing`. Public and other non-operations named APIs do not register authoring. MCP hosts include `RecordingStudioTermsAndConditions::McpCopy.tool_names(api: :public)` and `api: :operations`. There is no accept action. This gem does not depend on Recording Studio API or MCP at runtime. Metrics stay on `RecordingStudioMetrics.register` (`metrics.rb`).
- **Published hook** `published.recording_studio_terms_and_conditions` after a Terms recording becomes currently published, including a Privacy Policy. Payload is `recording_id` and `terms_id` only. Hosts can still subscribe, call `reaccepting_actors_for`, drop staff, and send their own mail. That list is empty for a Privacy Policy. The gate redirects the next signed-in request only when Terms and Conditions are pending.
- **Terms update notice** when Recording Studio Notifications is loaded. The gem registers `terms_reacceptance` (`scope: :global`, `audience: :user`) and notifies each person `reaccepting_actors_for` returns. The title is "Terms and conditions have been updated". The link is the Agree screen. Hosts without Notifications skip this. Hosts that already send this notice can drop their custom glue.
- **Agree screen** for the pending live Terms and Conditions (**Agree and continue**, no checkbox). A Privacy Policy is not on this screen. No PageNav, no “By continuing…” line, and no version date under the heading. The pending document opens from a Flatpack button labeled “View terms and conditions” (`accept.view_terms`) into a Flatpack modal that shows the document title, the version date, and the full wording. The screen is a narrow column. The title, the document button, and **Agree and continue** are centered in that column. The modal wording stays left-aligned. That action stays after someone has already agreed, and a second continue does not change the receipt time. The action `accept!`s the pending live Terms and Conditions. The first visit says “Terms and Conditions”. An earlier accepted version says “We have updated our terms and conditions.”
- **Host helper** `recording_studio_terms_agree` / `recording_studio_terms_agree(inside_form: true)` — Flatpack checkbox only, HTML `required`. Wraps in `mt-3 mb-6` so there is a comfortable gap before the host Agree / Accept button. Pass `link_terms: true` to link “terms” in the same tab. Render `recording_studio_terms_privacy_link` for a new-tab link to the published Privacy Policy. That link is not part of the agreement sentence and does not write a receipt. Prefer `recording_studio_terms_agree_button` (Flatpack primary) for the CTA. On submit, call `accept!` for each pending live Terms and Conditions version
- **Host helper** `recording_studio_terms_continue_notice` — “By continuing, you agree to [app name]'s Terms & Conditions”. Default size is `:xs` with muted Flatpack copy. The notice sits in `mt-3 mb-3` above the button that follows it (signup **Sign up**, or a host form). The gem Agree screen does not render this line. The Terms words open a Flatpack Modal. Pass `link: false` for plain text. Put `recording_studio_terms_privacy_link` next to the notice when the host wants a Privacy Policy link. On a host POST that uses the helper, `accept!` each pending live Terms and Conditions version with `{ "source" => "continue_notice" }`
- **Gate** on the host `ApplicationController`: the next signed-in request redirects to Agree until the pending live Terms and Conditions are accepted (0 or 1), and again after a new Terms and Conditions publish. A Privacy Policy publish does not. The check reads the database and remembers that answer for the rest of the request. Accept, publish, unpublish, trash, restore, or a scheduled time reads the database again. That memory is `ActiveSupport::CurrentAttributes`. It is not `Rails.cache`. Defaults exempt `recording_studio_user/auth` and `recording_studio_user/omniauth`. Hosts append any other auth controllers to `config.gate_exempt_controllers`. Continue after Agree copies Devise's stored location onto the form and clears it from the session on that page. Continue follows that `return_to` when it is a same-host URL (relative path or absolute URL on the same host), including a second Continue with the same field. It falls back to home otherwise, or when the URL points back at the Agree page
- **Signup pieces** the host wires: partial `recording_studio_terms_and_conditions/signup_notice` and callable `SignupRegistration`. The partial renders `recording_studio_terms_continue_notice` only when live documents exist. `call(user:, method:)` `accept!`s each pending live version with `{ "source" => "signup", "method" => method }` for `:password`, `:oauth`, and `:otp`. The dummy appends the partial to `signup_notice_partials` and registers the callable with `after_registration`. On Users >= 0.37.0, Terms hooks `config.after_auth_path` so sign-in and sign-up land on Agree while Terms are pending. Set `config.users_after_auth_path = false` to wire that yourself
- **Who agreed** lists acceptance rows. `config.actor_name_search` is an optional callable the host uses to match names and email. The dummy searches the user and profile tables
- **Admin** create/edit Terms or Privacy Policy (Type select; New blocked when that kind already exists). A document opens on four PageNav views: Current, Edit, Unreleased changes, and Agreement history. Publishable `QuickActions` stay on Current when the document has no outline. SoleLive is per kind
- **Public Terms URL** at `/terms/:uuid/:slug` and **Privacy Policy** at `/privacy/:uuid/:slug` via Publishable. Those pages emit a canonical URL, meta description, robots, and Open Graph tags. Preview is `noindex,nofollow`.
- **FlatPack** UI component library for all views
- **Dummy app** (`test/dummy/`) with a FlatPack sign-in screen, a home page on Recording Studio's default layout, mounted Recording Studio routes, and FlatPack's built-in rounded theme

Authenticated dummy pages use Recording Studio's shared default layout (`recording_studio_layout` / `recording_studio/default_layout`) plus FlatPack CSS and JS. They do not add a host TopNav (no demo bar, workspace switcher, or Sign out). The Admin hub also omits Accessible **+ Access**. Sign-in uses Users Auth (`recording_studio_user/auth`). Dummy `/docs/*` pages stay in the dummy app as a host-app sandbox; they are not the product README.

## Quick start

### Cursor Cloud Agent (recommended)

A Cloud Agent boots this repo into a ready-to-use dev environment with no manual steps. The setup lives in `.cursor/`:

- `install.sh` provisions Ruby (pinned by `.ruby-version`), PostgreSQL 16, all gems, the seeded dummy database, and compiled CSS at build time, then fetches Recording Studio skills.
- `start.sh` starts PostgreSQL on every boot.
- `environment.json` runs the `rails-server` and `tailwind-watch` terminals and exposes port 3000.

Open port 3000 and sign in at `/users/sign_in`. No environment variables are required — the dummy app's `database.yml` defaults match the provisioned PostgreSQL cluster.

### GitHub Codespaces

1. Click **Code** → **Codespaces** → **Create codespace**
2. Wait for setup to complete
3. Run:
   ```bash
   cd test/dummy
   bin/rails db:setup
   bin/dev
   ```
4. Open port 3000 — you'll land on the dummy app home page and can sign in at `/users/sign_in`

The dummy app is a host-app validation surface for authentication, FlatPack rendering, Tailwind source scanning, and Recording Studio route wiring. It offers English and French through Recording Studio Internationalization. The language selector sits in PageNav. French keys live in `test/dummy/config/locales/fr.yml`. The engine does not ship French.

Dummy credentials (`test/dummy/config/credentials.yml.enc`) are encrypted with the shared RecordingStudio_* development master key. Set `RAILS_MASTER_KEY` or put that key in `test/dummy/config/master.key` (gitignored). Keep the encrypted file; do not generate a per-repo dummy key.

### Login credentials

| Field    | Value             |
|----------|-------------------|
| Email    | admin@admin.com   |
| Password | Password          |

Sign in at `/users/sign_in`: email first (**Continue with email**), then password.

### Useful routes

- `/` — dummy app home page
- `/users/sign_in` — Users Auth sign-in (email, then password)
- `/recording_studio_terms_and_conditions/acceptance` — Agree (clickwrap) screen. The engine root redirects here.
- `/admin` — Recording Studio Admin home
- `/admin/sections/terms` — Terms and Conditions hub (Edit Terms, Edit Privacy Policy, agree counts, and agrees over time)
- `/recording_studio_terms_and_conditions/admin/terms` — redirects to `/admin/screens/recording_studio_terms`. The document, its sections, and its clauses stay on the engine. Switch to the Admin root first.
- `/terms/:uuid/:slug` — public published Terms
- `/recording_studio` — redirect to `/` while the mounted Recording Studio engine remains data/API-focused
- `/agree_helper` — dummy demo of the embeddable Agree helper (code example + checkbox)
- `/docs/install`, `/docs/config`, `/docs/recordable_types`, `/docs/recordings_tree`, `/docs/gem_views`, `/docs/methods` — dummy-only starter pages

This gem registers `:terms_acceptances` metrics (`total`, `over_time`, `by_version`) with `RecordingStudioMetrics.register` and `api_authorize`. MCP 0.17 and the operations API list them from Metrics 0.3 `catalog_metadata`. This gem does not call `RecordingStudioMetrics::Api.register!`. When RecordingStudio API is present, the host exposes them once:

```ruby
RecordingStudioMetrics::Api.register!(api: :operations)
```

Staff with AdminRoot `:view` can read them. `by_version` groups receipts by `terms_recording_id` (the Terms recording), including trashed versions. It does not count immutable Terms snapshots as separate versions. Hosts that mount the operations API serve `/recording_studio_api/apis/operations/v1/metrics/terms_acceptances/total` (and the matching `over_time` / `by_version` paths).

Clickwrap on the JSON API is the same domain action as the Agree screen. Enable the mixin on the workspace/root type and list the actions:

```ruby
include RecordingStudio::Capabilities::TermsAndConditions.to

RecordingStudioApi.register_recordable_type_api(
  "Workspace",
  operations: %i[index show],
  capability_actions: %i[terms_pending_published_list terms_current_published_for terms_accepted]
)
```

```text
GET  /recording_studio_api/api/v1/workspaces/:id/actions/terms_pending_published_list
GET  /recording_studio_api/api/v1/workspaces/:id/actions/terms_current_published_for
GET  /recording_studio_api/api/v1/workspaces/:id/actions/terms_accepted
```

The actor is the access grant's actor (`access_grant.actor`). Do not send one in the body. Under a client-credentials token that actor is the ApiClient. `kind` on `terms_current_published_for` and `terms_accepted` is `terms_and_condition` or `privacy_policy`. `terms_pending_published_list` returns Terms and Conditions only. API clients may not accept Terms. MCP sees these through `capability_action`.

## Authoring

A Terms document is a tree. Sections belong to one Terms recording. Clauses belong to one section. Sections are not shared between documents. One lineage per kind lives on the shared library.

People edit a section or a clause. That writes a new snapshot of that child only. It does not publish, and it does not fire `published.recording_studio_terms_and_conditions`.

Release is the step that makes a version. It builds `title` and `body` from the current sections and clauses, writes the numbers into that assembled text (`1.`, `1.1`) only, saves a manifest of the child snapshots it used, and publishes through Publishable. The same Terms recording stays the lineage. Release revises that recording and keeps its sections. Numbers are not stored on headings or clauses. Seeding an outline from a published body strips those generated numbers. The release-path repair also strips author-typed heading text that exactly matches the generated numbering prefix for that position (for example `1. Scope` at position 1). That is by design. A release with no outline or title change is refused. Every release that changes the Terms and Conditions document is a new snapshot, and people have to agree again. A Privacy Policy release does not send people back to Agree.

Numbers come from order. The id used by the admin screens and the API is the section or clause recording id, and it stays put across releases.

Unreleased changes are the difference between the current outline and the last release manifest. The comparison uses wording, order, and which children exist. Putting the released wording back is not a change.

Admin opens a document. Flatpack's page nav registers four views: Current, Edit, Unreleased changes, and Agreement history. The layout heading is the document title. The kind name is the subtitle only when it is different from that title.

Current shows a Live or Draft badge, the version date when the document is live, a link to the public page when it is live, and the live wording. A draft says it is not published yet. A document with no outline still shows Publishable quick actions.

Edit is the sections and clauses outline. Unreleased changes lists what changed since the last release and puts Release on that page. The PageNav item shows a badge while changes are waiting. Release stays off, with a short explanation, when nothing changed or a section has no clauses. Agreement history lists released versions and how many people agreed to the current version. Opening a version lists who agreed and when.

Full text stays available and switches between the live wording and the next release. The section list shows each section's number, heading, and clause count in a bordered list. Section, with a plus, adds one. Each row's menu edits the heading, opens the clauses, or deletes the section. A section page shows that heading and lists each clause by number and its full wording, line breaks included, in a bordered list. Each row's menu edits or deletes that clause. Reorder still uses a short preview. Renaming and deleting that section stay on the sections list. A clause page shows the full wording, then Edit and Remove. Clauses have no titles. Reorder opens a drag-and-drop list. Nothing in that flow publishes. Release still builds the parent text.

Agreement history lists released versions, newest first. Each row is one terms snapshot (`terms_id` on the receipt), labelled Version N in release order, with the release date and time in the host time zone and the agreement count. The live row is marked Live. Opening a row lists who agreed to that snapshot and when. The count is receipts for that snapshot. The gem does not know how many people ought to agree, so it does not show a share of a population. Receipts stay append-only. The Agree screen and the public pages keep reading the parent title and body.

```ruby
RecordingStudioApi.register_recordable_type_api(
  "AdminRoot",
  api: :operations,
  operations: %i[index show],
  capability_actions: %i[
    terms_documents terms_create terms_update
    terms_outline terms_section terms_clause terms_changes terms_preview
    terms_add_section terms_edit_section terms_move_section terms_remove_section
    terms_add_clause terms_edit_clause terms_move_clause terms_remove_clause
    terms_release terms_update_publishing
  ],
  auto_capability_actions: false
)
```

Enable `RecordingStudio::Capabilities::TermsAndConditions.to` on AdminRoot as well as Workspace. Authoring is operations-only. It resolves documents through the shared library and `terms_id`, including when the member recording is AdminRoot. `terms_create` drafts on the library and seeds the outline. Pass title, kind, and body. `terms_update` goes through `TermsWrite`. A rename of an outlined document is refused for now. Body only saves when the document has no outline. `terms_documents` needs Accessible `:view` on the admin root and includes the current Publishable search and share fields. Create, update, outline reads of unreleased copy, section and clause writes, `terms_release`, and `terms_update_publishing` need `:admin`. `terms_update_publishing` writes `seo_title`, `seo_description`, `canonical_url`, `meta_robots`, `social_title`, `social_description`, and `social_image_attachment_recording_id`. Leave a field out to keep it. An empty value clears it. It does not release, publish, or change the public URL. A role refusal returns `You're not allowed to do this action`. A host that raises the role with `capability_action_roles` gets Recording Studio API's refusal wording instead. Release also refuses when a section has no clauses, and names those headings. MCP hosts include `RecordingStudioTermsAndConditions::McpCopy.tool_names(api: :operations)` on the operations server and the three clickwrap names on the public server. There is no accept action. A draft that already has an outline is released from the show page. Publishable's publish path for that document also releases, so the stored parent text is rebuilt and the hook fires once. `TermsWrite` still saves a document with no outline, and raises when an outline is already there.

The home page in `test/dummy/app/views/home/index.html.erb` is a starting point for a minimal demo of the gem's primary behavior. Keep deeper explanations on the dummy docs pages, not in this README.

## Host install

```bash
# Gemfile
gem "recording_studio_terms_and_conditions", github: "bowerbird-app/RecordingStudio_terms_and_conditions"
```

```bash
bundle install
bin/rails generate recording_studio_terms_and_conditions:install
bin/rails db:migrate
bin/rails tailwindcss:build
```

`recording_studio_terms_and_conditions:install` mounts the engine, copies this gem's migrations, and writes the initializer. Then register `RecordingStudioTermsAndConditions::Library`, `Terms`, `Section`, and `Clause` in `recordable_types`, mount Publishable at `/`, and enable Admin `section :terms` on an Admin root with Accessible access. This gem depends on `recording_studio_moveable` `>= 5.0`, `< 7.0`. Add GitHub sources for Moveable `v6.1.0` and Icons `v0.5.0` when those gems are not on RubyGems.

This is the kit gem for published Terms and clickwrap. Add it to the approved list in `recording-studio-gems`. Do not hand-roll acceptances.

## Translating customer screens

Customer Agree, signup continue-notice, checkbox, flashes, and `NotLive` copy live under `recording_studio.terms_and_conditions.*`. This gem ships English only, in `config/locales/en.yml`. The host lists languages and supplies the translations. Put a host file at `config/locales/fr.yml` (or Japanese, or whatever you offer) with the same nested keys. Host files load after the engine, so they override English too.

```erb
<%= t("recording_studio.terms_and_conditions.accept.continue") %>
```

```yaml
fr:
  recording_studio:
    terms_and_conditions:
      accept:
        continue: "Accepter et continuer"
        view_terms: "Voir les conditions générales"
      kinds:
        terms: "Conditions générales"
        privacy: "Politique de confidentialité"
```

Document kind names use `kinds.terms` and `kinds.privacy`. English defaults are "Terms and Conditions" and "Privacy Policy". `kind_label`, `kind_label_for`, and the kind options list read those keys when they run. A kind this gem does not know stays the raw kind string. Add the keys to each host locale.

Do not translate stored Terms bodies or version titles. Those are data. Buttons, page titles, continue-notice chrome, checkbox labels, flashes, and other interface copy follow I18n.

`recording_studio_terms_agree_button(text:)` still takes an override. A passed string (including `nil`) wins over the translation. Leave `text:` unset, or pass the English default `"Agree"`, to follow the locale.

Add [Recording Studio Internationalization](https://github.com/bowerbird-app/RecordingStudio_Internationalization) on the host when you want a language selector. This gem does not declare the host's languages.

Staff Admin screens (Terms hub, versions, who agreed, edit/new forms) stay English. The document kind name on those screens follows `kinds.terms` and `kinds.privacy`. Drafts, editing, release, per-document agreement history (who-agreed show), and the people page need Accessible `:admin` on the admin root. The Terms listing and the Admin hub Who agreed screen (`/admin/screens/recording_studio_terms_acceptances`) stay on `:view`: view users still see who agreed, with emails and dates. A role refusal is `You're not allowed to do this action` (`errors.not_allowed`).

## Upgrading from 0.35.0

Bump to **0.36.0**. No Terms schema change. Public Terms and Privacy pages emit canonical, description, robots, and Open Graph tags when Publishable `1.15` or newer is loaded. Preview stays `noindex,nofollow`. Hosts on older Publishable keep the previous layout tags. Hosts that load Publishable `1.15` need that gem's `first_published_at` column on publishables. Continue still falls back to home when `return_to` is missing, unsafe, or the Agree path, and drops that consumed `return_to` after Agree. Acceptance, Agree, and the gate are unchanged.

## Upgrading from 0.34.0

Bump to **0.35.0**. No Terms schema change. When Recording Studio Notifications is loaded, `terms_reacceptance` registers with that gem's key API and `audience: :user`. Hosts that load Notifications need `0.32.1` or newer and the Notifications translation-key migration. Hosts without Notifications need no change. Acceptance, Agree, and the gate are unchanged.

## Upgrading from 0.33.0

Bump to **0.34.0**. No Terms schema change. When Recording Studio Notifications is loaded, the gem registers `terms_reacceptance` and notifies people who need to agree again. The notice links to Agree. Hosts without Notifications need no change. Hosts that already wire this notice themselves can drop that glue. `Published.subscribe` and `reaccepting_actors_for` stay available. Acceptance, Agree, and the gate are unchanged.

## Upgrading from 0.32.0

Bump to **0.33.0**. No Terms schema change. Terms and Privacy Policy keep Publishable search fields on, so the published pages can render those tags. Operations API and MCP add `terms_update_publishing` for search and share fields. List it on AdminRoot and Terms for `api: :operations`. Do not list it on the public API. `terms_documents` on operations returns the current values. Public clickwrap payloads stay as they are. Terms Admin still hides Publishable quick actions on an outlined document.

## Upgrading from 0.31.0

Bump to **0.32.0**. No Terms schema change. The gate still sends a signed-in person to Agree only when live Terms and Conditions are pending. It reads that answer from the database once per request and remembers it until the request ends. Accept, publish, unpublish, trash, restore, or a scheduled publish or unpublish time makes the next check read the database again. Do not add `Rails.cache` for this. Public helpers keep their names and return values.

## Upgrading from 0.30.0

Bump to **0.31.0**. No Terms schema change. Forced acceptance is Terms and Conditions only. A Privacy Policy stays in Admin, keeps SoleLive per kind, and stays public at `/privacy/:uuid/:slug`. Publishing it does not open Agree and does not block the app.

`pending_published_list`, `requires_acceptance?`, signup, and `terms_pending_published_list` ignore `privacy_policy`. `terms_current_published_for(kind: "privacy_policy")` still returns the published policy. `terms_accepted` still reports a privacy receipt. `accept!` still accepts a live Privacy Policy, raises `NotLive` for a draft, and stays idempotent. There is no API accept action.

The publish hook still fires for a Privacy Policy. `reaccepting_actors_for` returns an empty list for that publish. `:terms_acceptances` still counts privacy receipts.

Render `recording_studio_terms_privacy_link` to link the published policy. The link does not write a receipt.

`RecordingStudio_onboarding` waits on `requires_acceptance?`, so it now waits only on Terms and Conditions. `featured_in` no longer blocks signed-in pages on a privacy publish. `RecordingStudio_pages` picks up the same gate when it pins `0.31.0`. Delete host translations of `accept.first.privacy`, `accept.first.both`, `accept.updated.privacy`, and `accept.updated.both`. Add `accept.view_terms` ("View terms and conditions") for the Agree document button. The modal still shows the document title, the version date, and the full wording. The title, the document button, and **Agree and continue** are centered in the column. The modal wording stays left-aligned.

## Upgrading from 0.29.0

Bump to **0.30.0**. No Terms schema change. The public Terms and Privacy page shows the document title once, as the layout heading, with the version date under it. Do not add a second title. Agree opens each pending document in a modal from a button. The modal body owns that title, with the version date and the full wording. The action is **Agree and continue** (`accept.continue`), on the right of a narrow column. The heading has no version date. A first visit names the pending kinds. An earlier accepted version uses the updated sentence, including when a new document is pending beside that update. The screen does not render `recording_studio_terms_continue_notice`. Host forms such as signup and create-password still use that helper. Update a host translation of the old "Continue" label. Routes, `accept!`, receipts, SoleLive, and the public URLs stay as they are. Agree is the document buttons and one action, with no checkbox. Agree POST still writes `{ "source" => "continue_notice" }`.

## Upgrading from 0.28.3

Bump to **0.29.0**. No Terms schema change. Admin document screens are Current, Edit, Unreleased changes, and Agreement history, registered with Flatpack `register_page_nav`. The page heading comes from the layout (`content_for :title`). Do not render a second title with the same words. The kind name is omitted when it matches the title. Existing routes, including preview, full text, and release, stay in place. Hosts that override the default layout should render `page_nav_button_group` in the page nav and the layout heading once.

## Upgrading from 0.28.1

Bump to **0.28.2**. No Terms schema change. Kind labels are `recording_studio.terms_and_conditions.kinds.terms` and `kinds.privacy`. Add those keys to each host locale. `Terms::KIND_LABELS` is removed. The rest of staff Admin stays English.

## Upgrading from 0.28.2

Bump to **0.28.3**. No Terms schema change. Install Recording Studio Admin `>= 2.25.0` and Flatpack `>= 0.2.4`. The Terms hub hides Accessible avatars with `access_avatars false` on that section. Count widgets use `view_variant: :card`. A copied admin section page still shows avatars until it checks `@section.access_avatars`. Delete `root_section:` from `recording_studio_admin_for`. The Terms hub is `/admin/sections/terms`.

## Upgrading from 0.28.0

Bump to **0.28.1**. No Terms schema change. MCP / OpenAPI action titles drop the `Terms - ` prefix so they match other gems (`List terms documents`, `Create terms document`). Tool names stay the same. No host wiring change.

## Upgrading from 0.27.0

Bump to **0.28.0**. No Terms schema change. Staff Admin HTML that reads unreleased copy, edits, releases, opens per-document agreement history (who-agreed show), or the people page needs an admin. Edit users lose those screens. The Terms listing and the Admin hub Who agreed screen still list agreers (emails, dates) for view users. Public Agree and released terms pages are unchanged. A role refusal is `You're not allowed to do this action`. Grant staff Accessible `:admin` on the admin root to keep authoring.

## Upgrading from 0.26.2

Bump to **0.27.0**. No Terms schema change. Ops authoring of unreleased copy, every Terms write (`terms_create`, `terms_update`, sections and clauses), and `terms_release` need an admin. Edit users lose those actions. `terms_documents` stays on view. A role refusal is `You're not allowed to do this action`. A host that raises the role with `capability_action_roles` gets Recording Studio API's refusal wording instead. Release refuses empty sections by heading. Grant ops clients Accessible `:admin` on the admin root to keep authoring. The token takes the lower of its role and its owner's role on that root.

## Upgrading from 0.26.1

Bump to **0.26.2**. No Terms schema change. Terms actions carry tags `["Terms"]` / tag group `Terms` metadata for MCP docs grouping, which takes effect once the MCP gem groups typeless capability-action tools by these tags. Continue after Agree still follows a same-host `return_to`, including a retry of a re-rendered failed Continue, not a fresh reload of the Agree page. Percent-decoded `//`, backslash, control characters, `/javascript:`, and a dotted path that is the Agree page fall back to home. No host wiring change.

## Upgrading from 0.26.0

Bump to **0.26.1**. No Terms schema change. Continue after Agree copies the stored return path onto the form and clears the session on the Agree page, then follows that field when it is a same-host URL (relative path or absolute URL on the same host), including a retry of a re-rendered failed Continue, not a fresh reload of the Agree page. It falls back to home otherwise, or when the URL points back at the Agree page. No host wiring change.

## Upgrading from 0.25.1

Bump to **0.26.0**. No Terms schema change. Release stays on the same Terms recording. A no-change `terms_release` is refused (422, `No changes to release`). Run `bin/rails recording_studio_terms_and_conditions:seed_outline` to strip stored `1. Scope` prefixes. Live copy updates on the next real release.

## Upgrading from 0.25.0

Bump to **0.25.1**. No Terms schema change. MCP tool descriptions now end the short summary with a full stop before the shared document blurb. No host wiring change.

## Upgrading from 0.24.0

Bump to **0.25.0**. No Terms schema change. This removes Terms authoring from the public API. Add `terms_create`, `terms_update`, and the rest of the authoring actions on the operations API (AdminRoot). Drop those names from public Workspace and Terms type registrations. Enable the Terms mixin on AdminRoot. Include `RecordingStudioTermsAndConditions::McpCopy.tool_names(api: :operations)` on the operations MCP server, and the three clickwrap reads on the public MCP server. Public MCP must not list authoring tools. Callers that used `/recording_studio_api/api/v1` for authoring must move to `/recording_studio_api/apis/operations/v1` on AdminRoot.

## Upgrading from 0.23.0

Bump to **0.24.0**. No Terms schema change. Hosts moving from 0.22.0 must also read the 0.23.0 notes. `recording_studio_user` stays off the gemspec. The dummy pins Users `v0.42.1`.

Hosts on Users >= 0.37.0 get the Agree redirect automatically after sign-in and sign-up. Delete any host copy of `UsersAuthRedirect` or a host prepend of `after_sign_in_path_for`. Set `config.users_after_auth_path = false` to opt out. Set a host `config.after_auth_path` callable in an initializer. A `to_prepare` assignment after boot replaces the wrap.

`recording_studio_user/auth` and `recording_studio_user/omniauth` are on the default exempt list. Signup consent stays the host partial and `after_registration` lines from 0.23.0.

flat_pack 0.2.0 is supported. Hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not. The dummy moves Attachable off `v0.31.0` and Cache off `v0.7.0`, and pins Broadcasts `v0.7.0`.

## Upgrading from 0.22.0

Bump to **0.23.0**. No Terms schema change. `recording_studio_user` is no longer a gemspec dependency. The dummy still pins tag `v0.36.0`.

The host wires signup. Append `recording_studio_terms_and_conditions/signup_notice` to `signup_notice_partials`, and register `RecordingStudioTermsAndConditions::SignupRegistration` with `after_registration`. The dummy puts those lines in its Users initializer. Password, OAuth, and OTP signup accept each pending live document with provenance `source` `signup` and `method` set to that signup method. Receipts still store `body_digest`.

`recording_studio_user/auth` and `recording_studio_user/omniauth` are default exempt prefixes. A host appends any other auth controllers to `config.gate_exempt_controllers`. Set `config.actor_name_search` to match who-agreed by name or email. The install generator comments both settings. The dummy search joins `users` and `recording_studio_user_profiles`.

Terms wraps Users' `config.after_auth_path` with `UsersAfterAuthPath::Callable`. The engine installs that wrap in `after_initialize`. Installing again does not nest the wrap. Set `config.users_after_auth_path = false` to opt out and wire the landing path yourself. A host callable set in an initializer is wrapped. A `to_prepare` assignment after boot replaces the wrap. A signed-in request on a controller that is not exempt still goes to Agree through `ForcesAcceptance` and `RecordingStudio.check_gate`.

Users 0.36 does not run `after_registration` for accounts created by staff, the operations API, `Directory.create_user!`, or seeds. There is no invite method on the hook. Those people never see the notice, so this callable does not write a signup receipt for them. A later published version still sends them to Agree.

Delete a host override of `recording_studio_user/auth/registrations/_extra_fields` that only rendered this notice. Agree for someone who already has an account is unchanged. Continue on that screen still writes `continue_notice`.

Copy the Users sign-in lockout and sign-in link migrations if this host is moving from Users `0.32` or `0.35` and those tables are missing.

## Upgrading from 0.21.0

Bump to **0.22.0**. No schema change. Gemspec caps now allow the next major: Accessible, Metrics, and Users `< 2.0` (was `< 1.0`), and Moveable `< 7.0` (was `< 6.0`). Floors are unchanged. Core stays `< 8.0`, Admin stays `< 3.0`, and Publishable stays `< 2.0`. Development and dummy pins stay on the current tags.

## Upgrading from 0.20.0

Bump to **0.21.0**. This is a breaking change. Acceptance is once per person, not once per workspace.

Register `RecordingStudioTermsAndConditions::Library` in `recordable_types`. Copy the libraries migration and run `bin/rails db:migrate`. There is no backfill. Old Terms rows parented on a workspace are not moved. Record new Terms under `RecordingStudioTermsAndConditions.library_root(actor:)`.

Drop the root argument from `current_published_for`, `current_published_by_kind`, `pending_published_list`, `pending_published_for`, `accepted?`, `requires_acceptance?`, and `reaccepting?`. Drop `root:` from `recording_studio_terms_agree` and `recording_studio_terms_continue_notice`.

The library is a shared root, the same shape as People. Accessible will not grant on that root. `authorize_write` has to allow staff writes there by some other check. The dummy allows a write on the library when the actor has Accessible `:edit` on `RecordingStudioAccessible.admin_root`.

Member API paths stay on the workspace. The workspace id is only the access check. The document is the library. A new published version still asks everyone once. Switching workspace does not.

Require Publishable `>= 1.0.0`, `< 2.0` (tag `v1.0.0`, up from `v0.18.1`). Publishable 1.0.0 removed its hook registry. This gem registers SoleLive, OutlinePublish, and the Published latch on `RecordingStudio.configuration.hooks`. Leave `RecordingStudioPublishable.subscribe(:published)` as it is. Featured In bumps Terms and Publishable together.

## Upgrading from 0.19.1

Bump to **0.20.0**. Terms tables are unchanged. Require Recording Studio `>= 7.0`, `< 8.0` (tag `v7.0.0`). Copy core migration `20261114090000_add_root_recording_id_to_recording_studio_events` if `recording_studio_events.root_recording_id` is missing. Create roots with `create_root_recording!(recordable, actor:)`. `root_recording_for` only finds an existing root. Keep `config.authorize_write`. A new root is authorized with `root_recording` nil. Gemspec floors are Accessible `>= 0.44.0`, Admin `>= 2.16.0`, Metrics `>= 0.9.0`, Moveable `>= 5.0`, Publishable `>= 0.18.1`, and Users `>= 0.30.0`, each capped at the next major. Drop `site_admin_recording_resolver`. Set Accessible `admin_root_resolver` to the kept admin root, and point Admin `access_recording_resolver` at `RecordingStudioAccessible.admin_root`. Use `Recording.kept` instead of `kept_sql`. The acceptance gate still uses `register_gate` and `check_gate`.

## Upgrading from 0.19.0

Bump to **0.19.1**. No schema change. Gemspec `recording_studio` stays `>= 6.7.0` and now allows `< 8.0`. Development and dummy stay on core 6.x.

## Upgrading from 0.18.0

Bump to **0.19.0**. No schema change. Require Recording Studio `>= 6.7.0`, `< 7`. The clickwrap registers the core gate `recording_studio_terms_and_conditions.acceptance` at boot. `ForcesAcceptance` and post-auth redirects follow `RecordingStudio.check_gate`. Pass `actor:` plus `root:` or `controller:`. A raised check denies and still sends a signed-in person to Agree. Agree stays exempt. `RecordingStudio::Capabilities::Example` is gone. Drop that `include` if a host copied it from the dummy Workspace.

## Upgrading from 0.17.0

Bump to **0.18.0**. This release changes how Terms are authored. Copy the new migrations and run `bin/rails db:migrate`. Register Section and Clause in `recordable_types`. Add `recording_studio_moveable` `v4.1.0` and `recording_studio_icons` `v0.2.0` from GitHub. Run `recording_studio_terms_and_conditions:seed_outline` with `ACTOR_TYPE` and `ACTOR_ID`. The task is safe to repeat. It does not publish and does not write receipts.

List `terms_documents` on the workspace and the outline actions on the Terms type. Set `auto_capability_actions: false`. Grant admin API clients Accessible on the admin root. Public read actions, Agree, public URLs, the gate, helpers, metrics, and the hook payload stay as they are. There is no accept action. Consumers that only read a published title and body need this version bump and the seed. They do not need a second receipt table.

## Upgrading from 0.16.0

Bump to **0.17.0**. No schema change. Recording Studio API is optional. Dummy mounts API `v0.21.3`. Enable `RecordingStudio::Capabilities::TermsAndConditions.to` on the workspace/root type and list `terms_pending_published_list`, `terms_current_published_for`, and `terms_accepted` on that type's API. API clients may not accept Terms. `terms_accept_pending` is not registered. The actor is the access grant's actor (`access_grant.actor`, the ApiClient under a client-credentials token). Required role is Accessible `:view`. Metrics registration is unchanged.

## Upgrading from 0.15.0

Bump to **0.16.0**. No schema change. Admin authorization fails closed without Accessible. Drafting Terms needs Accessible `:view` on a Workspace (the first matching root when you are on the Admin root). Clickwrap no longer falls back to live Terms on a root the person cannot view. Gemspec Accessible is `>= 0.24.2`, `< 1`. Development and dummy pin Recording Studio `v6.5.0`, Accessible `v0.24.2`, Metrics `v0.7.3`, Logs `v0.7.4`, Trashable `v0.12.3`, and Users `v0.27.1`. Admin stays `v2.9.1`. Dummy `config.authorize_write` allows AccessCreationContext only for `RecordingStudio::Access` rows. Access writes outside that context need Accessible `:admin` on the root. Every other write needs Accessible `:edit` on the root. Dummy does not allow Profile writes from persisted User identity. Users first-Profile on the shared People root still needs Accessible `:edit` there (Users bootstrap gap, not a host exception). Hosts must set their own authorizer (Accessible on the target recording).

## Upgrading from 0.14.2

Bump to **0.15.0**. No schema change. Gemspec `recording_studio` is `>= 6.3.0`, `< 7`. Development and dummy pin Recording Studio `v6.3.0` and FlatPack `v0.1.341`. Dummy and development pin Admin `v2.9.1`. Dummy pins Root Switchable `v0.11.5`, Accessible `v0.24.1`, Users `v0.27.0`, and Logs `v0.7.3` because Admin `v2.9.1` requires it. Sibling kit tags move only as far as Bundler needs. `view_component` stays `>= 4.14` (GHSA-8qw7-6phv-7q6p). Controllers use `recording_studio_layout`. `terms_page_nav` calls `flat_pack_page_nav`. `config.layout` defaults to `nil` (core default layout); set a layout name or callable when Agree screens should use a host layout. Terms public API is unchanged. Reload Flatpack CSS.

## Upgrading from 0.14.1

Bump to **0.14.2**. No schema change. Coverage reports under `coverage/` and `test/dummy/coverage/` are gitignored. Keep the 0.14.0 FlatPack `v0.1.311` pin.

## Upgrading from 0.14.0

Bump to **0.14.1**. No schema change. Link-style FlatPack Buttons take `href:`. This gem no longer maps `url:` onto `href:`. Admin section `link` and resource `action` still declare `url:` on the Admin DSL. The dummy Terms hub override now passes `href:` to Button (it used to pass `url:` through the shim). Links need FlatPack `>= 0.1.196`; Admin 2.4.0 already renders section links with `href:`. Needs `recording_studio_admin >= 2.0.6` for working section buttons (Admin v2.0.0 to v2.0.5 passed `url:` into FlatPack Button).

## Upgrading from 0.13.4

Bump to **0.14.0**. No schema change. Development and dummy pin FlatPack `v0.1.311` so `view_component` can resolve to `>= 4.14` (GHSA-8qw7-6phv-7q6p). Dummy default-layout PageNav uses `with_back`, `with_close`, and `with_item`. Dummy and development pin Admin `v2.4.0` (still `~> 2.0`; stay below Admin `v2.7.0`; `v2.7.0` is the first to require Recording Studio `>= 6.1` and `flat_pack >= 0.1.315`) so Admin widget cards do not pass removed Card `style:`. Dummy pins Root Switchable `v0.10.0` and does not override the switch page. Reload Flatpack CSS. Do not rerun `bin/rails generate flat_pack:install`.

## Upgrading from 0.13.2

Bump to **0.13.3**. No schema change. Agrees over time hides x-axis labels and uses Admin preset `last_30_days`. Who agreed still defaults to `last_4_weeks`.

## Upgrading from 0.13.1

Bump to **0.13.2**. No schema change. The Terms hub shows Terms and conditions and Privacy Policy in the compact row, with Agrees over time below. Who agreed honours the date range on `accepted_at`. Agrees over time maps timeseries `date`/`value` rows to chart `{ x:, y: }` points.

## Upgrading from 0.13.0

Bump to **0.13.1**. No schema change. Require `recording_studio_metrics` `>= 0.3.0, < 0.6` (tag `v0.5.0`). Agrees over time hands `{ x:, y: }` points from `chart_series` to Admin.

## Upgrading from 0.12.0

Bump to **0.13.0**. No schema change. The Terms Admin hub shows an Agrees over time chart from `terms_acceptances.over_time` with a `last_4_weeks` default, matching Who agreed. Who agreed filters by date, agreed Terms, and agreed Privacy. Metrics registration is unchanged.

## Upgrading from 0.11.0

Bump to **0.12.0**. No schema change. Require `recording_studio_metrics` `>= 0.3.0, < 0.4` (tag `v0.3.1`). `terms_acceptances.over_time` accepts `group_by=kind` (the accepted Terms snapshot's kind; groups under 5 receipts fold into `other`). Permission stays in `api_authorize`. The host still calls `RecordingStudioMetrics::Api.register!(api: :operations)` when the API gem is present.

## Upgrading from 0.10.1

Bump to **0.11.0**. No schema change. Subscribe to `published.recording_studio_terms_and_conditions` if the host should notify people who already agreed. Call `reaccepting_actors_for` with the payload `recording_id` and `terms_id`. The gate is unchanged.

## Upgrading from 0.9.0

Bump to **0.10.0**. No schema change. Add `recording_studio_metrics` at tag `v0.2.0`. This gem registers `:terms_acceptances` metrics. When RecordingStudio API is present, the host calls `RecordingStudioMetrics::Api.register!(api: :operations)`.

## Upgrading from 0.8.x

Bump to **0.9.0**. No schema change. English screens stay the same. To offer another language, copy `recording_studio.terms_and_conditions.*` from `config/locales/en.yml` into the host. Do not add `RecordingStudio_Internationalization` as a dependency of this engine.

## Upgrading from 0.3.x

Bump to **0.4.0**, copy migrations, migrate. Run `body_digest` and unique actor+snapshot. Do not backfill old receipts. Drop template knobs `api_key`, `enable_feature_x`, `timeout`. Host `accept!` must be a live version (`NotLive` otherwise). Full notes: `CHANGELOG.md` (0.4.0) and `MIGRATION_NOTES.md`.

## Upgrading from 0.4.0

Bump to **0.4.1**. No schema change. The Admin Terms hub no longer shows Accessible **+ Access**. Grant access from the Accessible mount.

## Upgrading from 0.4.x

Bump to **0.5.0** and pin Publishable `v0.3.1`. No Terms schema change. Term show uses the Publishable status dropdown instead of a **Publish** button to the old edit form. Preview is its own route. Saving live Terms forks a draft; the public copy stays until you publish. Full notes: `CHANGELOG.md` (0.5.0).

## Upgrading from 0.7.8

Bump to **0.8.0**. No schema change. The Admin hub no longer offers **New**, **All versions**, or **Agree stats**. Use **Edit Terms**, **Edit Privacy Policy**, and the live page links. Hub cards are **Terms and conditions** and **Privacy Policy**. The engine terms index redirects to the versions screen. Agree keeps Flatpack Collapse rows; Continue stays after a prior agreement.

## Upgrading from 0.7.7

Bump to **0.7.8**. No schema change. First-time Accept titles are “Terms and Conditions”, “Privacy Policy”, or “Terms and Conditions and Privacy Policy”. Re-accept after a new live version still says “We have updated our…”.

## Upgrading from 0.7.3

Bump to **0.7.7**. No schema change. Continue-notice “Terms & Conditions” and “privacy policy” are `<button type="button">` with `data-modal-id` (no `href`), so the Flatpack modal stays open. Signed-in gating uses the same `root_for_acceptance` fallback as signup. Rebuild host Tailwind for the unstyled button classes.

## Upgrading from 0.7.2

Bump to **0.7.3**. No schema change. `recording_studio_terms_agree` wraps in `mt-3 mb-6` (was `my-3`) for a comfortable gap before the host Agree / Accept button. Prefer `recording_studio_terms_agree_button` (or Flatpack Button `style: :primary`) for that CTA.

## Upgrading from 0.7.1

Bump to **0.7.2** and pin `recording_studio_user` `>= 0.12.2` (dummy GitHub tag `v0.12.2`). No schema change. Users auth layout loads `flat_pack/application`, so Sign in and Sign up primary buttons fill.

## Upgrading from 0.7.0

Bump to **0.7.1**. No schema change. Continue-notice wraps in `mt-3 mb-3` (was `mt-3 mb-6`). Accept and create-password share that helper, so the gap above **Continue** and **Sign up** tightens together. Do not override the spacing in a host Accept view.

## Upgrading from 0.6.6

Bump to **0.7.0**. Run the migrations generator and migrate. Existing Terms default to `terms_and_condition`. Admin New can add a Privacy Policy once; further versions are edit/fork only. SoleLive is per kind. Gate pending is 0..2. Accept and host helpers `accept!` every pending live version. Accept PageTitle and Collapse rows follow the pending kinds. Public privacy pages are `/privacy/:uuid/:slug`. Continue-notice wraps with spacing (`my-3`); pass `link: false` for plain text. Agree checkbox mentions privacy when a privacy document is pending; privacy links open in a new tab.

## Upgrading from 0.6.5

Bump to **0.6.6**. No schema change. A new live version still opens Accept. That redirect no longer flashes “We've updated our Terms and Conditions”. The page title still says “We have updated our terms and conditions.”

## Upgrading from 0.6.4

Bump to **0.6.5**. No schema change. Pin FlatPack `>= 0.1.196` (dummy tag `v0.1.196`) and rebuild Tailwind. Continue-notice still links “Terms & Conditions” and opens the modal. Pass `link: false` when the page already shows the terms. Accept does that. Signup keeps the link. Accept PageTitle is “We have updated our terms and conditions.” The Collapse title stays the Terms name.

## Upgrading from 0.6.3

Bump to **0.6.4**. No schema change. Accept **Continue** stays Flatpack primary. The engine appends `flat_pack/application` so primary buttons paint if the host only loaded `flat_pack/variables`. Prefer linking `flat_pack/application` from `_default_layout_head` with Tailwind last. Re-gate Accept PageTitle is “We have updated our terms and conditions.”

## Upgrading from 0.6.2

Bump to **0.6.3**. No schema change. Signup continue-notice uses `root_for_signup` fallback when the current workspace has no live Terms. Agree no longer shows an on-page “Terms updated” Alert; re-accept flashes “We've updated our Terms and Conditions”. Accept screen uses continue-notice + **Continue** (no checkbox). Pin FlatPack `>= 0.1.195` and rebuild Tailwind. Hosts that overrode `acceptances/show` only for the old Alert or checkbox can drop the override.

## Upgrading from 0.6.1

Bump to **0.6.2**. No schema change. The gem Agree screen no longer applies scroll-to-end. Dummy leaves `require_scroll_to_end` off. The checkbox is still required. Hosts that still want a scroll gate wrap their own copy with the helper. First-time gate no longer flashes “One more thing — agree to the terms.” Successful Agree no longer flashes “You're in. Thanks for reading.”

## Upgrading from 0.6.0

Bump to **0.6.1** and pin `recording_studio_user` `>= 0.12.1`. No schema change. Create-password shows the continue-notice in Users `extra_fields` when live Terms are pending. Submitting that form writes a `continue_notice` receipt. Leave `ForcesAcceptance` and `UsersAuthRedirect` in place.

## Upgrading from 0.5.0

Bump to **0.6.0**. Set `config.app_name` if you want a fixed product name. When it is blank, the gem uses `RecordingStudioSiteSettings.name_for` if that method exists. Site Settings is optional. No schema change. Continue-notice hosts render `recording_studio_terms_continue_notice` and call `accept!` with `continue_notice`. Agree no longer sets PageNav. Dummy default layout skips PageNav when `skip_page_nav` is set.

## Architecture

### Root recording pattern

The dummy host follows Recording Studio's root recording pattern:

- **Workspace** is the dummy content root. Users also registers shared **People**.
- **Library** is this gem's shared root. It holds the one live Terms document per kind. Nobody owns it. Do not grant Accessible on it.
- **Folder** and **Page** demonstrate nested host recordables under the workspace root
- **Terms** is nested under Library. Enable Publishable on the class with `RecordingStudio::Capabilities::Publishable.to`. Installing the gem does not publish anything by itself. Staff publish from term show with `QuickActions` (or the Publish settings hub)
- **Acceptance** rows are receipts, not tree nodes: actor, terms recording id, terms snapshot id, timestamps, SHA-256 `body_digest`, provenance. Old receipts stay untouched. `Acceptance#receipt_contract` is the readable shape
- Hosts ask the module for the live published version and whether an actor still needs to accept:
  ```ruby
  terms = RecordingStudioTermsAndConditions.current_published_for
  RecordingStudioTermsAndConditions.pending_published_list(user)
  RecordingStudioTermsAndConditions.requires_acceptance?(user)
  RecordingStudioTermsAndConditions.accept!(user, terms, { "source" => "clickwrap" })
  RecordingStudioTermsAndConditions.accepted?(user)
  terms_recording = RecordingStudio::Recording.find_by(
    recordable_type: RecordingStudioTermsAndConditions::Terms.name,
    recordable_id: terms.id
  )
  RecordingStudioTermsAndConditions.reaccepting_actors_for(
    recording_id: terms_recording.id,
    terms_id: terms.id
  )
  ```

When Recording Studio Notifications is loaded, the gem already sends `terms_reacceptance` to that list. The notice links to Agree. A host that wants a different channel or copy can still subscribe after commit:

```ruby
RecordingStudioTermsAndConditions::Published.subscribe do |event|
  payload = event.payload
  RecordingStudioTermsAndConditions.reaccepting_actors_for(
    recording_id: payload.fetch(:recording_id),
    terms_id: payload.fetch(:terms_id)
  ).each do |actor_type, actor_id|
    actor = actor_type.safe_constantize&.find_by(id: actor_id)
    next if actor.blank?
    # Drop staff with Accessible, send host mail.
  end
rescue StandardError => error
  Rails.error.report(error, handled: true)
end
```

That `find_by` loop is the host's N+1. The gem returns actor ids and does not load users. Batch the load in the host if the list is large.

The event name is `published.recording_studio_terms_and_conditions`. It fires when Publishable marks a Terms parent currently published, including a scheduled window. It does not fire for a `TermsWrite` draft, `accept!`, or SoleLive drafting the previous live copy. Use this event, not raw `published.recording_studio_publishable`. A subscriber exception is reported with `Rails.error` and does not fail the publish or skip SoleLive; a later `WindowTransitionJob` can notify again. A successful emit is claimed with `recording.log_event!` (`record!`), so `authorize_write` and record hooks run. A denying authorizer drops or fails that claim. A second successful job for the same window does not emit again.
- Live means Publishable `currently_published?` (scheduled-in-the-future is not current). `accept!` raises `RecordingStudioTermsAndConditions::NotLive` for drafts and unpublished versions and does not write a receipt. `indexable` is SEO and is not used for clickwrap. Retrying `accept!` for the same actor and snapshot returns the existing receipt. Saving live Terms forks a draft; people who already agreed stay agreed until that draft is published. A new published Terms and Conditions version still needs a new tick. A Privacy Policy publish does not. The “You already agreed” Alert shows when Agree lists live Terms the person has not accepted yet and they already have a receipt for an older Terms version in that workspace. First-time Agree never shows it. `reaccepting_actors_for` is scoped to that kind, and it returns an empty list for a Privacy Policy. A destroyed user can still appear: acceptances have no foreign key to users, so the host must tolerate a missing actor.
- The gem registers the core gate `recording_studio_terms_and_conditions.acceptance` at boot. `ForcesAcceptance` on the host `ApplicationController` asks `RecordingStudio.check_gate` and redirects to `decision.redirect_to`. Users Auth uses the same decision after sign-in and sign-up. Auth, Agree, Admin, public Terms, and root switch stay exempt so people can sign in, accept, publish, or switch workspace. A check that raises denies and still sends a signed-in person to Agree.
- With Users `>= 0.36.0`, the host appends `recording_studio_terms_and_conditions/signup_notice` to `signup_notice_partials` and registers `SignupRegistration` on `after_registration`. The notice shows only when live Terms exist. A finished password, OAuth, or OTP signup calls `accept!` with `{ "source" => "signup", "method" => method }`. `NotLive` and any other Terms error do not fail account creation. Agree still gates someone who already has an account when a new version is published. Set `config.actor_name_search` for who-agreed. On Users >= 0.37.0, Terms hooks `config.after_auth_path` so sign-in and sign-up land on Agree while live Terms are pending. Set `config.users_after_auth_path = false` to wire that callable yourself, in an initializer rather than `to_prepare`.
- Hosts can render `recording_studio_terms_agree` or `recording_studio_terms_agree(inside_form: true)` inside signup or similar. The helper is the `required` `agreed` checkbox only. On the host POST, call `accept!` for the pending live version — do not invent a second receipt.
- Agree has no on-page re-accept Alert. A new live version opens Accept with no flash. The page title is “We have updated our terms and conditions.” The Accept screen uses continue-notice and **Continue**.
- Hosts can also render `recording_studio_terms_continue_notice`. Default is xs and muted. Pass `size: :sm` for `text-sm`. The link opens a Flatpack Modal with the standalone terms view (same document as the public show). Pass `link: false` for plain text with no modal when the terms are already on the page. On that POST, call `accept!` with `{ "source" => "continue_notice" }`.
- The gem Agree screen does not apply scroll-to-end. Hosts that still want a scroll gate wrap their own copy with `recording_studio_terms_scroll_to_end(require_scroll_to_end: true)` and `recording_studio_terms_agree_button(require_scroll_to_end: true)`, and pin the engine Stimulus controller in the host importmap. The checkbox stays required either way. Missing IntersectionObserver leaves Agree enabled.
- Product configuration is `mount_path`, `app_name`, `require_scroll_to_end`, `capture_request_provenance` (IP/UA on gem UI accepts, default off), `users_after_auth_path` (default on), `gate_exempt_controllers`, and `actor_name_search`. There is no API key. `app_name` is optional. A blank value uses Site Settings `name_for` when that gem is loaded.
- Each configured recordable declares `recording_studio_recordable(...)`; strict declaration validation stays enabled
- A root `RecordingStudio::Recording` wraps the Workspace
- `Current.actor` is set from `current_user` (Devise) in `ApplicationController`

### Extending Recording Studio

To add new recordable types:

1. Create your model (e.g., `Page`, `Comment`)
2. Register it in `config/initializers/recording_studio.rb`:
   ```ruby
   RecordingStudio.configure do |config|
     config.recordable_types = ["Workspace", "YourNewType"]
   end
   ```
3. Declare whether the model can be a root and which parents may contain it:
   ```ruby
   class YourNewType < ApplicationRecord
     recording_studio_recordable label: "Your new type",
                                 root: false,
                                 allowed_parent_types: ["Workspace", "Folder"]
   end
   ```
4. Validate declarations and create recordings under the root:
   ```ruby
   RecordingStudio.validate_recordable_declarations!
   root_recording = RecordingStudio.create_root_recording!(workspace, actor: Current.actor)
   root_recording.record(YourNewType) do |record|
     record.title = "Example"
   end
   ```

### Recordable declarations

Every configured ActiveRecord recordable type must declare its hierarchy rules. Declarations are required; they are not version-specific.

- `Workspace` declares `root: true`
- `Folder` and `Page` declare `root: false, allowed_parent_types: ["Workspace", "Folder"]`
- `RecordingStudioTermsAndConditions::Library` declares `label: "Terms library"`, `root: true`, `shared: true`
- `RecordingStudioTermsAndConditions::Terms` declares `label: "Terms"`, `root: false`, `allowed_parent_types: ["RecordingStudioTermsAndConditions::Library"]`
- Dummy also registers Users (`People`, `Profile`), Publishable, and Attachable types so those kit gems can boot
- `config.require_recordable_declarations = true` remains enabled in the dummy app initializer

Useful console checks:

```ruby
RecordingStudio.validate_recordable_declarations!
RecordingStudio.root_recordable_types
RecordingStudio.allowed_parent_types_for("Page")
```

### Capabilities

Capability mixins are opt-in. Installing this gem does not enable mixins on host types.

The dummy Workspace enables Accessible and the Terms and Conditions mixin:

```ruby
RecordingStudio.enable_capability(:accessible, on: Workspace)
include RecordingStudio::Capabilities::TermsAndConditions.to
```

`.to` wraps `RecordingStudio::Capabilities.include_for`. It does not add a fourth verb and it does not call `enable_capability` / `set_capability_options` itself. Folder and Page stay without that mixin. `TermsAndConditions` is the mixin the API capability actions attach to.

Use core `RecordingStudio::Hooks` and `RecordingStudio::Services::BaseService`. Do not copy those classes into this addon.

### FlatPack UI components

All views use FlatPack ViewComponents. Available components include:

- `FlatPack::Button::Component` — Buttons (`:primary`, `:secondary`, `:ghost`)
- `FlatPack::Card::Component` — Cards (`:default`, `:elevated`, `:outlined`)
- `FlatPack::Alert::Component` — Alerts (`:success`, `:error`, `:warning`, `:info`)
- `FlatPack::Badge::Component` — Status badges
- `FlatPack::Table::Component` — Data tables
- `FlatPack::TextInput::Component`, `EmailInput`, `PasswordInput` — Form inputs
- `FlatPack::PageNav::Component` — Default-layout page navigation
- `FlatPack::PageTitle::Component` — Page titles

Use the live FlatPack demo app at [flatpack.bowerbird.io](https://flatpack.bowerbird.io/) as the approved UI reference for current shared patterns. Its component table is the fastest way to discover available FlatPack components before introducing new custom UI.

See the [FlatPack README](https://github.com/bowerbird-app/flatpack) for full documentation.

## Tech stack

| Component       | Version |
|-----------------|---------|
| Ruby            | 3.3+    |
| Rails           | 8.1+    |
| PostgreSQL      | 16      |
| TailwindCSS     | 4       |
| RecordingStudio | 7 (`>= 7.0`, `< 8.0` in the gemspec; dummy GitHub tag `v7.8.0`) |
| Accessible      | gemspec `>= 0.44.0`, `< 2.0`; dummy GitHub tag `v0.64.0` |
| Admin           | gemspec `>= 2.25.0`, `< 3.0`; dummy GitHub tag `v2.25.0` |
| Trashable       | dummy GitHub tag `v1.3.0` (`require: false`; `Recording.kept`) |
| Users           | dummy GitHub tag `v0.47.5` only. Not a gemspec dependency |
| Publishable     | gemspec `>= 1.0.0`, `< 2.0`; dummy GitHub tag `v1.15.1` |
| Attachable      | dummy GitHub tag `v0.34.0` (Users Profile needs it) |
| API             | not a gemspec dependency; GitHub tag `v1.21.2` (Publishable 1.15 and Attachable 0.34 require it) |
| Root Switchable | dummy GitHub tag `v0.17.0` |
| Cache           | dummy GitHub tag `v0.8.0` (Users / Root Switchable rate limits) |
| Logs            | dummy GitHub tag `v0.9.0` (API 1.21 requires it; not in this gemspec) |
| Metrics         | gemspec `>= 0.9.0`, `< 2.0`; dummy GitHub tag `v0.10.0` |
| Moveable        | gemspec `>= 5.0`, `< 7.0`; dummy GitHub tag `v6.1.0` |
| Icons           | dummy GitHub tag `v0.5.0` |
| FlatPack        | gemspec `>= 0.2.4`; dummy GitHub tag `v0.2.33` |
| Broadcasts      | dummy GitHub tag `v0.7.0` (`require: false`; outline order test) |
| Notifications   | dummy GitHub tag `v0.32.1` (Users lockout notices) |
| Internationalization | dummy GitHub tag `v0.3.0` (not in the gemspec) |
| Devise          | latest  |

The dummy Gemfile keeps `github:` sources so Bundler can fetch those gems. Hosts also need Publishable (and Users/Attachable) migrations from those gems — this addon only ships Terms and Acceptance migrations.

## Documentation

Engine internals from the original gem template stay in `docs/gem_template/` as architectural reference. This README, `CHANGELOG.md`, `MIGRATION_NOTES.md`, and the dummy app are the source of truth for the addon.
