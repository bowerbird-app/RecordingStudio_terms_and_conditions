---
name: recording-studio-terms-and-conditions
description: Published Terms, clickwrap acceptance, and the host gate for Recording Studio apps. Use when a host needs people to accept the current published Terms before using a workspace, or when tempted to hand-roll acceptances.
---

# Recording Studio Terms and Conditions

This is the kit gem for **published Terms** and **clickwrap acceptance**. Do not invent a second acceptance table, accept screen, or post-auth redirect.

Repo: [RecordingStudio_terms_and_conditions](https://github.com/bowerbird-app/RecordingStudio_terms_and_conditions). Rubygems name: `recording_studio_terms_and_conditions`. Current version: **0.28.3**.

## Need

| Need | Gem |
|---|---|
| Current published Terms + clickwrap + re-gate on a new publish | [`recording_studio_terms_and_conditions`](https://github.com/bowerbird-app/RecordingStudio_terms_and_conditions) |

Add this row to the approved kit in `recording-studio-gems` (Platform). Do not hand-roll Terms.

## Install

```bash
# Gemfile
gem "recording_studio_terms_and_conditions", github: "bowerbird-app/RecordingStudio_terms_and_conditions"
```

```bash
bundle install
bin/rails generate recording_studio_terms_and_conditions:install
bin/rails db:migrate
```

The install generator mounts the engine, copies migrations, and writes the initializer. Then:

- Register `RecordingStudioTermsAndConditions::Terms` in `recordable_types`.
- Mount Publishable at `/` for `/terms/:uuid/:slug`.
- Mount Admin `>= 2.25.0`, add an `AdminRoot`, enable `section :terms`, grant Accessible on that root. The Terms section sets `access_avatars false`, so that hub does not show **+ Access**. Count widgets use `view_variant: :card`. Writes use the registered Admin `terms` resource; switch to the Admin root before opening engine write URLs. Staff Admin HTML draft reads, writes, release, per-document agreement history (who-agreed show), and the people page need an admin on that root. The listing and the Admin hub Who agreed screen stay on view. Ops MCP authoring (`terms_create`, `terms_update`, unreleased outline reads, section and clause writes, `terms_release`, `terms_update_publishing`) needs an admin on that root. `terms_documents` needs view.
- Publish with Publishable `QuickActions` on term show, or the Publish settings hub. Preview is `/recordings/:id/publishable/preview`.

## Domain

```ruby
terms = RecordingStudioTermsAndConditions.current_published_for(workspace)
privacy = RecordingStudioTermsAndConditions.current_published_for(workspace, kind: "privacy_policy")
RecordingStudioTermsAndConditions.pending_published_list(user, workspace)
RecordingStudioTermsAndConditions.requires_acceptance?(user, workspace)
RecordingStudioTermsAndConditions.accept!(user, terms, { "source" => "clickwrap" })
RecordingStudioTermsAndConditions.accepted?(user, workspace)
```

Live means Publishable `currently_published?`. `kind` is `terms_and_condition` or `privacy_policy`. Kind labels are `recording_studio.terms_and_conditions.kinds.terms` and `kinds.privacy`. The gem ships English. Hosts add other languages. An unknown kind stays the raw kind. One lineage per kind lives on the shared `Library` root (`root: true, shared: true`), the same shape as People. Admin New is blocked when that kind already exists. Outline release revises that same recording. SoleLive drafts other live rows of the same kind only. `accept!` raises `NotLive` for drafts and unpublished versions. Retrying the same actor and live snapshot returns the existing receipt. Saving live Terms without an outline forks a draft; the published copy stays live. Publishing that draft drafts the previous live version of that kind. A later published version still inserts a new receipt. Acceptance rows are receipts, not recordings. New receipts store `body_digest` (read via `receipt_contract`).

`pending_published_list` is the live Terms and Conditions the actor still needs (0 or 1). A Privacy Policy is not in that list. The gate reads that list from the database and remembers it for the rest of the request. Accept, publish, unpublish, trash, restore, or a scheduled time reads the database again. That memory is not `Rails.cache`. The gem registers that check as the Recording Studio gate `recording_studio_terms_and_conditions.acceptance`. `ForcesAcceptance` on the host `ApplicationController` follows `RecordingStudio.check_gate` until that set is empty. Agree stays exempt. Defaults also exempt `recording_studio_user/auth` and `recording_studio_user/omniauth`. Append any other auth controller paths to `config.gate_exempt_controllers`. A raised check still sends a signed-in person to Agree. On Users >= 0.37.0, `UsersAfterAuthPath` hooks `config.after_auth_path` so sign-in and sign-up land on Agree while live Terms are pending. Set `config.users_after_auth_path = false` to wire that yourself. Set a host callable in an initializer. A `to_prepare` assignment replaces the wrap.

Signup stays in the host. Append `recording_studio_terms_and_conditions/signup_notice` to `config.signup_notice_partials` and register `RecordingStudioTermsAndConditions::SignupRegistration` with `after_registration`. The partial renders `recording_studio_terms_continue_notice` only when live Terms exist. `SignupRegistration.call(user:, method:)` calls `accept!` with `{ "source" => "signup", "method" => method.to_s }`. `NotLive` skips that document. Any other error returns nil so account creation still succeeds. Users does not run the hook for staff-created, API-created, or seeded accounts, and there is no invite method, so those accounts are not accepted here.

`config.actor_name_search` is an optional callable `(relation, term)` for the who-agreed name filter. Leave it unset and the filter does not narrow the list.

Drop the host helper onto a form:

```erb
<%= recording_studio_terms_agree %>
<%= recording_studio_terms_agree(inside_form: true) %>
<%= recording_studio_terms_agree(link_terms: true) %>
<%= recording_studio_terms_continue_notice %>
<%= recording_studio_terms_continue_notice(size: :sm) %>
<%= recording_studio_terms_continue_notice(link: false) %>
<%= recording_studio_terms_privacy_link %>
```

The checkbox helper is HTML `required`, named `agreed`. It wraps in `mt-3 mb-6` so there is a comfortable gap before the host button. Put it in a form. Prefer `recording_studio_terms_agree_button` (Flatpack `style: :primary`) for Agree / Accept. On submit call `accept!` for the pending live version. Do not add a second receipt table.

`recording_studio_terms_continue_notice` is a second helper. Copy uses `config.app_name`. Default is `text-xs` plus muted Flatpack copy (`text-[var(--surface-muted-content-color)]`). `size:` is `:xs` (default) or `:sm`. Unknown sizes use `:xs`. The Terms & Conditions words are a `<button type="button">` (primary + underline, no chrome) with `data-modal-id`. They open a Flatpack Modal whose body is the standalone terms document (`published_terms/_document`: PageTitle, date, Flatpack Content). The sentence names Terms and Conditions. Render `recording_studio_terms_privacy_link` for a new-tab link to the published Privacy Policy. That link does not write a receipt. Passing a privacy document in `pending:` still adds “and privacy policy” and a second modal. `link:` defaults to `true`. Pass `link: false` for the same sentence as plain text, with no button and no modal. Accept passes `link: false` because the Collapse already shows the documents. Signup keeps the button trigger. Agree checkbox copy names the pending Terms and Conditions. `recording_studio_terms_privacy_link` opens the published Privacy Policy in a new tab. Terms links stay same-tab. On that host POST, call `accept!` for each pending live version with `{ "source" => "continue_notice" }` (or `clickwrap`). Do not remove the checkbox helper. Dummy `/agree_helper` posts both helpers and then lets home load.

The gem Agree screen does not apply scroll-to-end. Hosts that still want a scroll gate wrap their own copy:

```ruby
RecordingStudioTermsAndConditions.configure do |config|
  config.require_scroll_to_end = true
end
```

Or wrap a host clickwrap with `recording_studio_terms_scroll_to_end(require_scroll_to_end: true)` and `recording_studio_terms_agree_button(require_scroll_to_end: true)`. Pin `recording_studio_terms_and_conditions/controllers` in the host importmap. The checkbox is still required. Missing IntersectionObserver leaves Agree enabled.

Set `config.capture_request_provenance = true` only if the gem Agree screen should store IP and user agent (default off). Product config is `mount_path`, `app_name`, `require_scroll_to_end`, `capture_request_provenance`, `users_after_auth_path`, `gate_exempt_controllers`, and `actor_name_search`. There is no API key. `recording_studio_user` is not a gemspec dependency.

Agree is still the post-auth destination. It has no PageNav. The pending Terms and Conditions open from a button labeled “View terms and conditions” (`accept.view_terms`) into a modal. The modal still shows the document title, the version date, and the full wording. The title, that button, and **Agree and continue** are centered in the column. The modal wording stays left-aligned. The screen does not render the continue-notice. The first visit says “Terms and Conditions”. An earlier accepted version says “We have updated our terms and conditions.” A Privacy Policy is not on this screen. Agreeing again to the same live copy keeps the original receipt time. Signup continue-notice, the signed-in gate, and Accept all read the shared library. The current workspace is not part of the check. Switching workspace does not ask again. A new published Terms and Conditions version still asks once. A Privacy Policy publish does not.

## Upgrade (0.28.2 → 0.28.3)

No migrations. Install Recording Studio Admin `>= 2.25.0` and Flatpack `>= 0.2.4`. The Terms section sets `access_avatars false`. Count widgets use `view_variant: :card`. Delete `root_section:` from `recording_studio_admin_for`. The Terms hub is `/admin/sections/terms`.

## Upgrade (0.28.1 → 0.28.2)

No migrations. Kind labels are `recording_studio.terms_and_conditions.kinds.terms` and `kinds.privacy`. Hosts add those keys with their other languages. `Terms::KIND_LABELS` is removed. The rest of staff Admin stays English.

## Upgrade (0.23.0 → 0.24.0)

No Terms migrations. `recording_studio_user` is not a gemspec dependency. The dummy pins tag `v0.42.1`. Hosts on Users >= 0.37.0 get the Agree redirect after sign-in and sign-up. Delete any host copy of `UsersAuthRedirect` or a host prepend of `after_sign_in_path_for`. Set `config.users_after_auth_path = false` to opt out. Set a host callable in an initializer, not in `to_prepare`. Hosts moving from 0.22.0 must also read the 0.23.0 notes. flat_pack 0.2.0 is supported; remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.

## Upgrade (0.22.0 → 0.23.0)

No Terms migrations. `recording_studio_user` is not a gemspec dependency. The dummy pins tag `v0.36.0`. The engine does not install signup and does not prepend auth controllers. Add the notice partial to `signup_notice_partials` and register `SignupRegistration` with `after_registration` where you configure Users. Append auth paths to `config.gate_exempt_controllers` and set `config.actor_name_search` on the Terms initializer. Users 0.36 has no after-sign-in setting. The next request uses the gate. Delete a host override of `recording_studio_user/auth/registrations/_extra_fields` that only showed this notice. Signup receipts use `source` `signup`. Agree for an existing account still uses `continue_notice`. Copy the Users sign-in lockout and sign-in link migrations when those tables are missing.

## Upgrade (0.8.1 → 0.9.0)

No migrations. Customer-facing Agree, signup continue-notice, checkbox, flashes, and `NotLive` copy live under `recording_studio.terms_and_conditions.*`. The gem ships English only. Hosts add other languages. Do not add Internationalization to this gemspec. Helper `text:` overrides still win. Stored Terms bodies and version titles stay data. Staff Admin stays English.

## Upgrade (0.8.0 → 0.8.1)

No migrations. Dummy and development pin Admin `v2.0.6` and FlatPack `v0.1.207`.

## Upgrade (0.7.8 → 0.8.0)

No migrations. Admin hub actions are the live Terms page, the live Privacy Policy page, **Edit Terms**, and **Edit Privacy Policy**, all secondary. Hub cards are **Terms and conditions** and **Privacy Policy** (large count, smaller **users agreed**). The versions screen is the table only (live first). The engine terms index redirects there. Who agreed searches name or email. Agree is `/recording_studio_terms_and_conditions/acceptance`. The engine root redirects there. Public Terms stay on `/terms/:uuid/:slug`. Agree keeps Flatpack Collapse rows. Continue and the “By continuing…” line stay on the page after someone has already agreed. A second continue does not change the receipt time.

## Upgrade (0.7.7 → 0.7.8)

No migrations. First-time Accept titles name the pending kinds. Re-accept after a new live version still uses “We have updated our…”.

## Upgrade (0.7.3 → 0.7.7)

No migrations. Continue-notice “Terms & Conditions” and “privacy policy” are `<button type="button">` with `data-modal-id` (no `href`). Signed-in gating uses `root_for_acceptance`, so OAuth visitors whose current workspace has no live Terms still reach Agree. Rebuild host Tailwind for the trigger classes.

## Upgrade (0.7.2 → 0.7.3)

No migrations. Checkbox helper wraps in `mt-3 mb-6` (was `my-3`). Prefer `recording_studio_terms_agree_button` or Flatpack Button `style: :primary` for the CTA under the checkbox.

## Upgrade (0.7.1 → 0.7.2)

No migrations. Pin `recording_studio_user` `>= 0.12.2` (GitHub tag `v0.12.2`). Auth layout loads `flat_pack/application`, so Sign in and Sign up primary buttons fill.

## Upgrade (0.7.0 → 0.7.1)

No migrations. Continue-notice wraps in `mt-3 mb-3` (was `mt-3 mb-6`). Accept and create-password share that helper.

## Upgrade (0.6.6 → 0.7.0)

Run the migrations generator and migrate. Existing Terms default to `terms_and_condition`. Add a Privacy Policy from Admin New when that kind is still free. Public privacy pages are `/privacy/:uuid/:slug`. Gate pending and Accept cover both kinds. Continue-notice and Agree checkbox mention privacy when pending.

## Upgrade (0.6.5 → 0.6.6)

No migrations. The gate no longer flashes “We've updated our Terms and Conditions”. Accept still uses the page title “We have updated our terms and conditions.”

## Upgrade (0.6.4 → 0.6.5)

No migrations. Pin FlatPack `>= 0.1.196` (dummy tag `v0.1.196`) and rebuild Tailwind. Continue-notice still links “Terms & Conditions” and opens the modal. Pass `link: false` for plain text with no modal. Accept does that. Signup keeps the link. Accept PageTitle is “We have updated our terms and conditions.” The Collapse title stays the Terms name.

## Upgrade (0.6.3 → 0.6.4)

No migrations. Accept **Continue** stays Flatpack `style: :primary`. The engine appends `flat_pack/application` so primary paint works when a host only loaded `flat_pack/variables`. Prefer linking `flat_pack/application` from `_default_layout_head` with Tailwind last. Re-gate Accept PageTitle is “We have updated our terms and conditions.”

## Upgrade (0.6.2 → 0.6.3)

No migrations. `root_for_signup` falls back when the current root has no live Terms. Agree drops the on-page “Terms updated” Alert; re-accept flashes “We've updated our Terms and Conditions”. Accept screen uses continue-notice + **Continue** (no checkbox). Pin FlatPack `>= 0.1.195`. Hosts that overrode `acceptances/show` only for the old Alert or checkbox can delete the override.

## Upgrade (0.6.1 → 0.6.2)

No migrations. The gem Agree screen no longer applies scroll-to-end. Dummy leaves `require_scroll_to_end` off. Hosts that still want a scroll gate wrap their own copy with the helper. First-time gate no longer flashes “One more thing — agree to the terms.” Successful Agree no longer flashes “You're in. Thanks for reading.”

## Upgrade (0.6.0 → 0.6.1)

No migrations. Pin `recording_studio_user` `>= 0.12.1`. Signup extra_fields is the continue-notice helper, not the checkbox. Receipts from that POST use provenance `continue_notice`. Continue-notice is xs and muted by default; pass `size: :sm` for the larger size. The Terms link opens a modal with the standalone terms document.

## Upgrade (0.3.x → 0.4.0)

```bash
bin/rails generate recording_studio_terms_and_conditions:migrations
bin/rails db:migrate
```

Run `body_digest` and unique actor+snapshot. Do not backfill old receipts. Delete `config.api_key`, `config.enable_feature_x`, `config.timeout`, and `RECORDING_STUDIO_TERMS_AND_CONDITIONS_API_KEY`. Drop preview `category` / `kind` / `change_note` columns if they exist.

`accept!` must be a live version (`NotLive` otherwise). Details: repo `CHANGELOG.md` and `MIGRATION_NOTES.md`.

## Upgrade (0.4.0 → 0.4.1)

No migrations. The Admin Terms hub no longer shows Accessible **+ Access**. Use the Accessible mount to grant access. Pin FlatPack `>= 0.1.186`. Engine admin writes go through the Admin `terms` resource and need the Admin root.

## Upgrade (0.4.x → 0.5.0)

Pin `recording_studio_publishable` `v0.3.1`. No Terms migrations. Term show uses `QuickActions` instead of a **Publish** button to the old edit form. Preview is not a query param on the public URL. Edit of live Terms forks a draft; publish when the new copy should go live.

## Upgrade (0.5.0 → 0.6.0)

No migrations. Set `config.app_name` for a fixed product name. A blank value uses `RecordingStudioSiteSettings.name_for` when that method exists. Continue-notice hosts render `recording_studio_terms_continue_notice` and call `accept!` with `continue_notice`. Agree skips PageNav (`skip_page_nav`).
