# Changelog
## 24/12/2026 - https://github.com/quentinved/whisper/pull/26
- iOS: a friendlier, simpler look for people who don't work in tech. How long a secret lasts is a row of picture tiles (5 min, 1 hour, 1 day, 1 week, Custom); the wording is plainer ("Disappears after", "Opens only once", **Text / List** instead of "Free Form / Multiple Values", "Label / Value", no more "API key"); Send's header is the logo over "Whisper" and "Built to Disappear."; corners are a notch tighter
- iOS: **Create secret link** is pinned above the tab bar, so it never needs a scroll. It steps aside while the keyboard is up. "Your link is ready" leads with Copy link, Share and QR code, keeps the status and name in one small card, and ends with a **New secret** button. Naming a secret moved there from the Send screen
- iOS: a **Paste** button appears under the Send box and the Open tab's link field whenever the clipboard holds text. It is iOS's own `PasteButton`, so there is no "Allow Paste" prompt. It replaces "Paste from clipboard"
- iOS: opening a secret shows a spinning ring ("Opening your secret…"), and the secret no longer comes up blurred after Face ID. It still frosts when the app leaves the front
- iOS: **Tell me when it's opened**, on "Your link is ready" or in **Settings › Notifications**, posts a notification when a secret you sent is opened. It uses background app refresh to read the same status endpoint, so there is no push server or device token, and the alert can come a little late. While "Your link is ready" is on screen the status updates by itself
- iOS: two small AdMob banners keep the app free, one on the Send tab and one on "Your link is ready". **Never on Open or on a revealed secret.** Google's consent form comes first where the law requires it, Settings then offers **Ad privacy choices**, and the app never asks to track you across other apps
- iOS: Settings opens on Privacy, links to the privacy policy, and keeps the server address last under **Advanced · Server**. The app now ships a privacy manifest, and its version is 1.0
- Privacy policy: covers the iOS app's ads and its "opened" notifications
## 30/11/2026 - https://github.com/quentinved/whisper/pull/27
- New GitHub Action: `uses: quentinved/whisper@…` with the team passphrase loads a project's secrets into a workflow job, so a repository stores one `WHISPER_PASSPHRASE` instead of one secret per value. It installs `whisper-secrets` for the runner (Linux x64 and arm64, macOS arm64) and checks the release's checksum, decrypts on the runner, masks every value in the logs and hands each one to the job's next steps as an environment variable. `names:` loads only some of them, `working-directory:` points at the folder of the committed `.env.whisper`, `url:` at a self-hosted server
- The action writes a temporary `.whisperrc` and removes it whatever happens, writes no `.env`, refuses a name that isn't tracked in `.env.whisper`, and never overwrites a `.whisperrc` already in the folder
- README: a "Use in GitHub Actions" section, with how to store the passphrase without it passing through the terminal (`jq -r .passphrase .whisperrc | gh secret set WHISPER_PASSPHRASE`)
## 23/11/2026 - https://github.com/quentinved/whisper/pull/26
- iOS: the first-launch tutorial is shorter and friendlier. Four pages instead of five, each with a small preview of the screen it talks about (the composer, a link carrying its key, the Sent list with real "Opened & deleted" / "Waiting" rows) instead of a lone icon, plainer two-line sentences, and a gradient page indicator in place of the grey system dots. The previews stay still when Reduce Motion is on
- Name a secret after you shared it: on the website, every Sent row has "+ Add a name" (or click the name to rename it; Enter saves, Escape cancels), so the "Link Created" page lets you name the secret you just shared. In the iOS app, tap a row in the Sent tab (or swipe right) or use "Add a name" on the "Link ready" screen. Names stay local-only, never sent to the server
- iOS: fix taps on system alert buttons being swallowed by the app-wide "tap outside to dismiss the keyboard" gesture
- Server v1.5.2 (website assets only)
## 23/11/2026 - https://github.com/quentinved/whisper/pull/25
- iOS: a short tutorial on first launch explains the app to newcomers: what Whisper is, then Send, why only the link can open a secret, Sent and Open. Skip it any time, replay it from **Settings › About › Show the tutorial**; opening the app from a Whisper link skips it so you land on your secret
- iOS: opening a link whose secret was already opened or has expired now shows a calm **Already gone** screen, instead of the paste form with the link still in it and a red error
- iOS: a revealed secret no longer stays in the app until you open the next link. It clears itself after 2 minutes (a countdown shows the time left), and the reveal screen is blurred whenever the app leaves the foreground, so the app switcher never shows it
- Name your sent secrets: an optional "Name" field (website and iOS app, up to 60 characters) labels each secret in the Sent list and on the "Link Created" / "Link ready" screen. The name is saved on your device only, next to the status key, and is never sent to the server
- Clearer delivery status: a self-destruct secret that was opened now reads "Opened & deleted"; a reusable one reads "Opened · … · readable until …" (or "· expired" once its lifetime ran out). Same wording on the website and in the app, which replaces the separate "self-destruct" tag
- Website: the "opened" dot in the Sent list is now green (new `--delivered` token, the same mint as the iOS app) instead of black/white, and each row shows the name above its status
- Privacy policy: localStorage now also holds the optional names you give sent secrets; names never leave your device
- Server v1.5.1 (website assets only)
## 19/11/2026 - https://github.com/quentinved/whisper/pull/24
- Delivery status: the website now shows a "Sent secrets" list on the home and "Link Created" pages, with each secret you sent from this browser marked Waiting, Opened (with the time) or Expired (never opened). No account and no email: the list lives in the browser's localStorage and holds only a status key, never the secret, its link or its key
- New `GET /v1/status/:token` endpoint (`{ state, expires_at, opened_at }`, `Cache-Control: no-store`). The status token can only read the status: it cannot open, decrypt or burn the secret, and the share link cannot read the status
- `POST /v1/ephemeral` accepts an opt-in `track_delivery: true` and then also returns a `status_token`. Clients that don't send it (CLI, Discord, Raycast) get exactly the same response as before; Slack is unchanged
- New `secret_receipts` table (migration `0004`) stores only the first time a tracked secret is revealed. It outlives a self-destruct secret and is deleted 7 days after the secret expires by the existing cleanup job. Peeking with `/secret/:id/meta` or opening the reveal page does not count as opened; a reveal never fails because the receipt could not be stamped
- Privacy policy: discloses the first-opened timestamp, its 7-day retention, and what the browser's localStorage now holds
- iOS app (`applications/ios/`, now in the repo): zero-knowledge send and open, with a hexagonal `WhisperKit` Swift package mirroring the Rust crates (`WhisperCore` ≙ services-core, `WhisperCrypto` ≙ aes-gcm-crypto, `WhisperHTTP` as the server adapter). **Free Form** and **Multiple Values** like the web form, custom expiry, QR code, secrets blurred until tapped, and multi-value secrets shown field by field
- iOS: new **Sent** tab (pull to refresh, swipe to remove) and a live **Delivery** card on the "Link ready" screen, refreshed when the app comes back to the foreground (`GetDeliveryStatus` in WhisperCore). The list lives in `UserDefaults`, holds status tokens only, and keeps each entry's server, so changing servers in Settings doesn't break older entries. UI tests cover Waiting → Opened. Comes with Xcode entries in `.gitignore` and the `interop_vector` Rust example its test scripts use; analytics now count iOS as `ios` instead of `unknown`
- Universal Links: the server answers `GET /.well-known/apple-app-site-association`, so share links carrying a `#k=` key open in the iOS app; Slack's server-encrypted links keep opening on the web
- Website footer: the "AES-256-GCM · End-to-End" badge now opens the encryption crate on GitHub (`adapters/aes-gcm-crypto`) instead of the CLI docs, and a new **GitHub** link points to the repo
- Fix the Windows CLI clippy job: newer clippy flags `large_enum_variant` on the CLI's `Outcome` enum (`std::process::Command` is 200+ bytes on Windows), so the command is now boxed
- Server v1.5.0
## 25/09/2026 - https://github.com/quentinved/whisper/pull/23
- Fix the CLI release: npm 12 dropped Node 20, so `npm install -g npm@latest` failed on the release runners and v1.1.0 never reached npm. The release now runs on Node 24 LTS and pins `npm@11` (Trusted Publishing needs npm >= 11.5.1)
- Fix an `unused_mut` warning in `run` that only shows up on Windows. CI now runs clippy on the CLI on Windows too, so code that only compiles off Unix is checked
- `RELEASING.md`: how to recover from a failed release (delete the draft release and tag, then tag the fixed `main` again) and how to tag `origin/main` without a clean checkout
## 24/09/2026 - https://github.com/quentinved/whisper/pull/22
- New `whisper-secrets` agent skill: AI coding agents (Claude Code, Cursor, Codex, Copilot, …) offer to manage a project's `.env` with Whisper and never see a secret value. They work from names only (`status`, `.env.whisper`), run the app and tests through `whisper-secrets run`, and hand any command that prompts for a hidden value or prints the team passphrase link back to the user
- When setup is done, the agent offers to commit `.env.whisper` (only if the user wants), add an "Environment setup" section to the project README, generate `.env.example` from the tracked names, and add a note to `CLAUDE.md` / `AGENTS.md`
- Claude Code: `/plugin marketplace add quentinved/Whisper`, then `/plugin install whisper-secrets@whisper` (repo-root `.claude-plugin/marketplace.json`, plugin in `plugins/whisper-secrets/`). The plugin ships a `PreToolUse` hook that blocks the agent's Read/Grep tools on `.env`, `.env.local`, `.whisperrc` and similar files, even before the skill loads (`.env.whisper`, `.env.example` and git-tracked `.env` files stay readable; `.whisperrc` never is). In Cursor, the skill offers the same protection through `.cursorignore`
- Other agents: `npx skills add quentinved/Whisper`
- CLI v1.1.0: new `whisper-secrets run -- <cmd>` runs a command with every tracked secret injected as an environment variable. Nothing is written to disk and multi-line values work. On macOS/Linux the command replaces the whisper-secrets process (`exec`), so Ctrl+C and SIGTERM from Docker/CI reach it directly and its exit code is passed through; Windows waits for the child and forwards its exit code
- CLI v1.1.0: `pull` updates `.env` in place: tracked values are refreshed, missing ones are appended, and local-only entries and comments are kept (they used to be dropped). It only asks when a local value would change, listing the names; `--yes` skips that question (CI, scripts, AI agents), and without a terminal it fails with a clear "re-run with --yes" error instead of "IO error: not a terminal"
- Website: new "AI coding agents" card on `/integrations`, and `/docs/secrets` documents `run`, the new `pull` behavior, agent setup and a `run`-based CI example
- README and npm README gain a "Use with AI coding agents" section
- Server v1.4.1 (website content only)
- New `RELEASING.md` runbook (CLI tag, website deploy, agent skill), linked from `CONTRIBUTING.md`; CI gains an "Agent skill checks" job (`sh plugins/test-whisper-secrets.sh`: manifests, SKILL.md frontmatter, secret-file hook with and without `jq`)

## 18/09/2026 - https://github.com/quentinved/whisper/pull/21
- New non-consuming `GET /secret/:id/meta` endpoint (`{ exists, client_encrypted, self_destruct }`): the reveal page now checks a link before fetching it, so a zero-knowledge self-destruct secret is no longer destroyed when the link arrives without its `#` fragment key
- Reveal page guards the response parsing, can't double-fire, and offers a retry instead of a dead end on a transient failure
- Create page computes the expiration at submit time (not page load) and uses the local timezone for custom dates
- CSS and JS are served with a `?v=` version and an immutable `Cache-Control`, so a CDN can no longer serve stale styles after a deploy
- Server v1.4.0: hosting moved from Scaleway (Paris) to Oracle Cloud (Stockholm) — still in the EU, so data residency is unchanged
- Release binary is built inside an `oraclelinux:9` container and verified to execute there: Oracle Linux 9 ships glibc 2.34 while the CI runner has 2.39, so a runner-built binary will not start on the deploy target
- Deploy runs as `opc` via `sudo` into `/opt/whisper` (not `root` into `/root`), relabels binaries `bin_t` for SELinux, and health-checks after restart so a failed deploy fails the job
- Services run as a dedicated unprivileged `whisper` user with systemd hardening, replacing the drifted run-as-root setup
- Privacy policy now discloses the hosting provider and the EU hosting location

## 23/06/2026 - https://github.com/quentinved/whisper/pull/19
- Zero-knowledge one-time secrets: web and CLI now encrypt in the browser/terminal (AES-256-GCM), the key rides only in the link's `#` fragment, and the server stores ciphertext it can't read — new `POST /v1/ephemeral` endpoint and `client_encrypted` column
- Click-to-reveal page: secrets are fetched and decrypted only on user action, so link previews and crawlers can't burn a self-destruct secret (drops the user-agent bot sniffing)
- Slack and Discord encrypt before storing; Raycast extension goes fully zero-knowledge with a legacy fallback and a new Multiple Values form
- SEO: per-page canonical/OpenGraph/Twitter tags built from the configured base URL, `SoftwareApplication` JSON-LD, a 1200×630 share banner with large card, and zero-knowledge copy
- Wider secret card on desktop, inline page JS moved into asset files, dead assets/CSS removed, `aes_key.bin` gitignored
- Fix the `--url-postgresql` flag typo across README/CONTRIBUTING/CLAUDE docs

## 02/05/2026 - https://github.com/quentinved/whisper/pull/13
- CLI v0.5.0: smoother first-run and CI experience
- Every command now fails fast with a clear "run `whisper-secrets init` or `join`" message when `.whisperrc` is missing (no more cryptic config-parse errors)
- `init` prints which server it is targeting (default vs `--url`), auto-appends `.whisperrc` to `.gitignore`, warns that the share link carries the passphrase, and tips the `ws` shortcut + import/push/share workflows
- `push` and `rotate` detect non-interactive shells and surface a clean `NotATerminal` error instead of a generic dialoguer "IO error: not a terminal" — no more confusing CI failures
- `status` shares the same missing-config error and shows next-step hints when zero secrets are tracked
- Centralize the test CWD lock in `config` so unit tests across command modules don't race on `set_current_dir`

## 25/04/2026 - https://github.com/quentinved/whisper/pull/9
- Add OSS contributor essentials: `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, issue/PR templates
- Restructure README around two products (one-time sharing + team `.env`), add CI/npm/release/license badges, move deep architecture to `docs/architecture.md`
- Gate the CLI npm release on tests (fmt, clippy, unit + CLI integration); scope the Scaleway deploy tests to server-only
- `docker-compose.yml` auto-creates the `whisper` database on first start, add platform README for `@whisper-secrets/*` npm packages

## 21/04/2026 - https://github.com/quentinved/whisper/pull/8
- Add anonymous CLI telemetry via Mixpanel (command, success, version, os, arch); opt out with `DO_NOT_TRACK=1`
- Switch npm publish to OIDC Trusted Publishing with `--provenance` (no more `NPM_TOKEN`)
- Add Slack community link to footer, integrations page, and README

## 12/04/2026 - https://github.com/quentinved/whisper/pull/5
- Add `join`, `invite`, `status`, `completions` commands and `ws` alias
- Smart `push` (interactive picker), smarter `pull` (warns about local-only entries), clipboard prompt on share links
- Fix CI: macOS runner, Linux arm64 strip, add checkout to finalize job, drop macOS Intel target
- Add install script (`curl | sh`) and npm distribution with platform-specific binaries
- Update README, npm README, web docs, and integrations page with all new commands and install methods


## 11/04/2026 - https://github.com/quentinved/whisper/pull/4
- Implement CLI distribution via npm and GitHub Releases (Linux x64/arm64, macOS x64/arm64, Windows x64)
- GitHub Actions workflow to build and publish platform-specific npm packages on new release tags

## 11/04/2026 - https://github.com/quentinved/whisper/pull/2
- Implement CLI and api test 
- Implement Cucumber BDD tests for CLI and API

## 05/04/2026 - https://github.com/quentinved/whisper/pull/1
- Add BDD tests for managed secrets upsert and shared secrets creation.