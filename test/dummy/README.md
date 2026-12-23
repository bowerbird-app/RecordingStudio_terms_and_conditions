# Dummy App

This Rails app exists to validate the Recording Studio Terms and Conditions addon in a real host application.

## What It Covers

- Recording Studio Users Auth (email, then password) with a seeded admin user
- `Current.actor` wiring for Recording Studio events
- Root workspace plus seeded folder and page recordables
- Recording Studio default layout with PageNav and FlatPack assets. `tailwindcss:build` and `tailwindcss:watch` first link `flat_pack` and the loaded `recording_studio*` gems into `vendor/engines` (from `Gem.loaded_specs` `full_gem_path`) and write `app/assets/tailwind/bundled_sources.css`. `application.css` imports that file. Both the links and the generated file stay out of git. Tokens stay on the `flat_pack/variables` stylesheet.
- Dummy importmap imports `@hotwired/turbo-rails` so Admin turbo frames (hub widgets and tables) finish loading instead of staying on skeletons
- Mounted `RecordingStudio::Engine` route behavior inside a host app
- Dummy-only `/docs/*` pages for gem-specific onboarding
- Acceptance gate: a workspace with live published Terms sends signed-in people to Agree until they accept
- Signup shows the continue-notice beside the submit button when live Terms exist. The dummy Users initializer appends that partial and registers `SignupRegistration` on `after_registration`, which writes a `signup` receipt for password, OAuth, and OTP. Sign-in and sign-up, including a `?variant=trial` screen, land on Agree through Users' `config.after_auth_path` while live Terms are pending. Google sign-up uses a dummy placeholder client id and secret (`GOOGLE_OAUTH_CLIENT_ID` / `GOOGLE_OAUTH_CLIENT_SECRET`, default `dev_placeholder`) so `/users/auth/google_oauth2/callback` exists in test mode. Auth controllers are on the default exempt list. Who-agreed search uses `config.actor_name_search`. A new published version still sends an existing person to Agree
- Dummy does **not** turn on `require_scroll_to_end`. The gem Accept screen uses continue-notice with `link: false` (plain text, no modal; the Collapse already shows the terms) plus **Continue** (no checkbox).
- Dummy sets `config.app_name = "Terms Dummy"`
- Dummy offers English and French via Recording Studio Internationalization (`v0.1.2`, dummy Gemfile only). The language selector sits in PageNav. French keys live in `config/locales/fr.yml`. The engine does not ship French.
- Dummy `/agree_helper` posts the checkbox path (`clickwrap`) and the continue-notice path. Either one writes a receipt and clears the gate.
- Hosts install with `recording_studio_terms_and_conditions:install` (mount, migrations, initializer, importmap pin)

## Quick Start

```bash
cd test/dummy
bundle install
bin/rails db:setup
bin/dev
```

Run the commands above from the dummy app directory, not the repository root.

Then open `/users/sign_in`, continue with email, and sign in with:

- Email: `admin@admin.com`
- Password: `Password`

## Useful Routes

- `/` - dummy home: a row of links to Admin, the live Terms page, the live Privacy Policy page, and Helper
- `/recording_studio_terms_and_conditions/acceptance` - Agree screen (signed-in clickwrap, not the public page). The engine root redirects here.
- `/admin` - Recording Studio Admin home. The home Admin button switches to the Admin root first, then opens the Terms hub
- `/admin/sections/terms` - Terms hub. Actions are the live pages plus Edit Terms and Edit Privacy Policy
- `/recording_studio_terms_and_conditions/admin/terms` - redirects to `/admin/screens/recording_studio_terms`. Show, edit, and new stay on the engine. Switch to the Admin root first.
- `/terms/:uuid/:slug` - public published Terms, with canonical, description, robots, and Open Graph tags
- `/privacy/:uuid/:slug` - public published Privacy Policy, with the same tags on the `/privacy/` URL
- `/recordings/:id/publishable/preview` - signed-in Preview of draft or scheduled Terms
- `/recording_studio` - redirects to `/` while the mounted Recording Studio engine stays available under that prefix for non-root routes
- `/users/sign_in` - Users Auth sign-in (email, then password)
- `/agree_helper` - embeddable Agree helpers (checkbox plus continue notice)
- `/docs/install`, `/docs/config`, `/docs/recordable_types`, `/docs/recordings_tree`, `/docs/gem_views`, `/docs/methods` - dummy-only starter pages
- `/up` - Rails health check
- `/recording_studio_api` - Recording Studio API (dummy-only; capability actions on workspaces)

## Why This App Exists

Use this app to verify the addon experience before copying patterns into another host app. If a layout, route, asset source, or Recording Studio initializer change breaks here, the gem likely needs adjustment before reuse.

Authenticated pages use Recording Studio's shared default layout. Sign-in uses Users Auth. Replace dummy docs page content so it matches the gem's actual concepts.

The home page in `app/views/home/index.html.erb` should stay a minimal demo surface for the gem's core feature. Do not turn it into a wall of documentation; the dummy docs pages exist so deeper explanations can live in focused sections.
