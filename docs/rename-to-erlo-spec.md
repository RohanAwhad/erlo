# INT-024 — Rename Echo to Erlo

Version: **draft 2 (spec-loop writer round 2)**. Status: **DRAFT — AWAITING INDEPENDENT REVIEW**; this writer
claims no spec `PASS`, no approval, no commit and no push. This revision applies the new human-approved records
H72/DEC-088 and H73/DEC-089 and fixes only SPEC_BLOCKERs R1-SB-01 and R1-SB-02 from `spec-review-r1.md`;
stable IDs are preserved. This is the canonical contract for INT-024 in this worktree. It is not a second spec
and it does not modify `.hai/state.yaml` or any other tracked file.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-024-rename-to-erlo
  branch: hai/INT-024-rename-to-erlo
  base_commit: aa4aaa1fed9f2d24b5e6d655218c20145f34bb1b
session_id: session-f6b1acb5-b64a-4d77-8b43-0eb804b05a68
```

**Revision 2 change note (bounded).** Incorporated H72/DEC-088 (MIT License, copyright holder Rohan Awhad) into
R-024 and H73/DEC-089 (accept and record the preliminary RES-030 screen) into R-023, resolved E-001/E-002, and
fixed only the two SPEC_BLOCKERs: R1-SB-01 (installer-first legacy-login-agent ordering, backup, retarget and
post-install tests) and R1-SB-02 (one transactional required-file copy contract). All R/F/UC/T/MV/ASM/SD IDs are
preserved; new IDs T-017, UC-019 and G-15 cover the added cases.

**Authority at drafting (revision 2).** The authority is `<worktree_root>/.hai/state.yaml`, SHA-256
`e3109f8e563341c78fa9dc3eda9a97f94e47af69341d88069d026c0c279b7b01` (the checkpoint commit's content),
`snapshot.captured_through: seq-6875`, checkpoint/HEAD `abee07f7a709c773d4ac5ad2dfb2929e3a051c2e`, whose parent is
`a09257a1ffe5f44dcf1ee3baca356eaa75cd84bd` and whose baseline is
`aa4aaa1fed9f2d24b5e6d655218c20145f34bb1b`. In `<worktree_root>/.hai`:

```
npm run validate-state -- state.yaml
valid: 20 intents, 83 decisions, 10 instructions, 28 research, 15 assumptions, 17 observations, 4 unapproved actions, 75 evidence, 1 open questions
```

At this drafting turn `git status --porcelain` shows only `?? docs/rename-to-erlo-spec.md` (the untracked spec).
Every command in this document runs with the absolute `worktree_root` above as cwd. The source checkout is never
the write target.

**Normative-language rule.** A statement is normative only when it is labelled `MUST`, `MUST NOT` or `SHALL` and
carries a `Trace:` line to `INT-024`, `DEC-086`, `DEC-087`, `DEC-088`, `DEC-089`, `INS-011` or `INS-012`.
`ASM-*` are soft agent assumptions; `SD-*` are agent-owned reversible decisions; `RES-*`, `OBS-*`, `H*`,
`ACT-*`, the issue body and code references are context, not requirements. This spec does not upgrade any of
them into authority.

---

## 1. Purpose, MVP outcome and non-goals

### 1.1 Purpose

Rename the shipped macOS product from **Echo** to **Erlo** and remove the legacy **superwhisper** repository
identity, using GitHub issue #3 as the acceptance checklist (DEC-087), completing the work before the v1.0.0
release (INT-024). Existing users MUST keep their settings, API key, Vertex ADC credential, launch-at-login
preference, granted macOS permissions and History, and dictation behaviour MUST be unchanged. The migration MUST be
reversible (old data and a restorable old app remain).

### 1.2 MVP outcome (the release boundary used for review)

A current Echo user can install the Erlo release, launch it, and continue dictating with their existing settings,
History, login preference and permissions, with no re-entry of secrets; every current user-facing and release
surface says Erlo; the repository is renamed on GitHub with its description cleaned up and its old URLs redirecting;
the repository has an explicit license, an independence statement and a recorded name-conflict check before v1.0.0.
The change is a rename and migration only — no product behaviour changes.

### 1.3 Non-goals

- **No product behaviour change or new feature.** No change to hotkey semantics, HUD, live-transcription preview
  and its default, retries, History semantics, text insertion, clipboard convention, providers, models, credentials,
  Setup flow, permissions flow, or login behaviour beyond the name/migration mechanics named in this spec.
- **No data-schema change.** `config.json`, `transcription-history.json` and `connection-receipt.json` keep their
  keys, encodings and versions (R-012/R-013). No new settings key is introduced.
- **No rewriting of history.** `.hai/**`, git history, dated specs, evidence logs and old devlog entries keep old
  names as historical record (R-020). No `git filter-repo`, no history rewrite.
- **No claim of legal clearance.** The recorded name-conflict check is the preliminary screen accepted by
  DEC-089 and MUST stay labelled preliminary and not legal clearance; DEC-088 fixes the license as MIT with
  copyright holder Rohan Awhad.
- **No GitHub write from the local repository.** The actual GitHub repository rename, description change and
  redirect verification are owner-manual steps (R-022); local git cannot rename the GitHub repository. No push or
  commit is authorized by this spec.
- **No release or version bump is performed by this work.** Cutting a release, tagging, publishing a DMG and
  editing GitHub release notes are operator actions; they are gated by R-027.
- **No source-checkout or worktree-directory rename.** `/…/superwhisper` and the worktree path are the fixed
  workspace identity. Only tracked repository content is renamed. (Renaming a local checkout folder later is an
  optional operator action outside this contract.)
- **No cleanup of pre-Echo (SuperWhisper-era) data paths; no iOS data migration** — see ASM-002/ASM-003 and R-008.

---

## 2. Authority, traceability and normative requirements

### 2.1 Normative records (verbatim from this worktree's `.hai/state.yaml`)

> **INT-024** — Rename the product from Echo to Erlo, and complete the rename scope tracked in GitHub issue #3
> before the v1.0.0 release.
>
> **DEC-086** — Use Erlo as the new product name, replacing Echo.
>
> **DEC-087** — Use GitHub issue #3 as the rename scope and acceptance checklist: choose and record a name clear
> of third-party claims; rename both product and repository consistently across the app, installed
> .app/executable, release artifacts, Services, setup copy, permission prompts, diagnostics/config paths, README,
> docs and screenshots; preserve existing users settings, credentials, login preference, permissions and
> dictation behavior; keep old repository links redirecting; ship no Echo or superwhisper branding; add an
> explicit license; and complete the rename before v1.0.0.
>
> **DEC-088** — License the project under the MIT License, with copyright holder Rohan Awhad, and include an
> explicit LICENSE file.
>
> **DEC-089** — Accept the preliminary ERLO conflict screen in RES-030 as the recorded name-conflict check for
> issue #3. Record it in docs/name-conflict-check.md, explicitly labeled preliminary and not legal clearance.
>
> **INS-011** — Spin a new worktree and checkpoint this as a single intent to replace Echo with Erlo, including
> GitHub issue #3.
>
> **INS-012** — Commit and push the checkpoint, then use the hai-implement-intent loop to implement it. After
> implementation, run the babysitter and code reviewer as two separate subagents in parallel.

`OBS-017` records the issue #3 text and URL (`https://github.com/RohanAwhad/superwhisper-clone/issues/3`); the
issue body (read at drafting) confirms: "any deliberately retained legacy artifacts (e.g. Services entry, old
install path) are documented", "documented migration or clean-break path for the old config and installed app",
"old repository links keep redirecting, while all documentation points only at the new URL". That context
elaborates DEC-087; it is not a separate requirement source.

### 2.2 Trace map (sources → requirements)

| Source | Requirements that cite it |
| --- | --- |
| `INT-024` | R-001, R-002, R-017, R-018, R-027 (also context for all R) |
| `DEC-086` | R-001, R-002 |
| `DEC-087` | R-001–R-030 (every requirement's Trace includes DEC-087) |
| `DEC-088` | R-024 |
| `DEC-089` | R-023 |
| `INS-011` | No product requirement. Workflow only; the worktree exists (workspace above). |
| `INS-012` | No product requirement. Workflow only (checkpoint push; implementation loop; post-build subagents). |

Every `R-*` row below carries an explicit Trace. No `R-*` cites `H*`, `RES-*`, `OBS-*`, `ACT-*` or an `ASM-*`
as its normative source. `ASM-*` may be referenced only as a dependency (R-012→ASM-001, R-008→ASM-003, etc.),
never as the requirement's authority.

**Process-only instruction note (non-product).** INS-011 is satisfied by the existing isolated worktree; INS-012
records the human's workflow instruction (checkpoint committed/pushed; use `hai-implement-intent`; after
implementation run the babysitter and code reviewer as two separate parallel subagents). Those are run-level
obligations for the orchestrator, not observable product behaviour, and they impose no `R-*`.

### 2.3 Requirements — naming and identity

| ID | Normative requirement (`MUST`/`SHALL`) | Trace |
| --- | --- | --- |
| R-001 | **Product name.** In every new release the product is called **Erlo** in all user-facing naming: Dock/menu/About, window titles, Setup/History copy, permission guidance and prompts, HUD and speech panels, diagnostics, README/docs, release notes and artifact names. No current-product copy may call the app Echo or superwhisper/SuperWhisper. Deliberately retained legacy identifiers are allowed only as documented in R-030. | DEC-086, DEC-087 |
| R-002 | **Build/module/source identity.** `Package.swift` declares package `Erlo`, executable product and target `Erlo`, test target `ErloTests`; source path `Sources/erlo`, test path `Tests/ErloTests`; tests import `Erlo`; `swift run Erlo` and `swift test --filter 'ErloTests.<Suite>'` are the commands. Every Swift/type/file identifier that contains the old product name is renamed (for example `EchoLogger`→`ErloLogger`, `EchoApp`→`ErloApp`, `EchoAppDelegate`→`ErloAppDelegate`, `EchoWindowController`→`ErloWindowController`, `EchoMainMenu`→`ErloMainMenu`, `EchoApplicationIO`→`ErloApplicationIO`, `EchoLoginBundle`→`ErloLoginBundle`, and `UI/EchoWindowController.swift`/`UI/EchoMainMenu.swift`→`UI/ErloWindowController.swift`/`UI/ErloMainMenu.swift`). Old-name literals live only in the legacy-identity module (SD-005). | DEC-086, DEC-087, INT-024 |
| R-003 | **Installed app and executable.** The built app is `Erlo.app`; `CFBundleDisplayName`, `CFBundleName` and `CFBundleExecutable` are `Erlo`; the executable is `Contents/MacOS/Erlo`. The installer target is `~/Applications/Erlo.app`; the manual-install runbook uses `/Applications/Erlo.app`. | DEC-087 |
| R-004 | **Bundle identifier and signing identity continuity.** The `CFBundleIdentifier` MUST remain `com.echo.app` and the build MUST be signed with the same code-signing identity/team as the Echo installation (Apple Development, team `X4S29CEYYG` when present) so macOS treats Erlo as the same TCC/SMAppService client. This deliberately retained machine identifier is documented in R-030. Changing it would lose TCC grants and is not allowed without a new human decision. | DEC-087 |
| R-005 | **Services menu and speech naming.** In both packaging scripts' `Info.plist` and the runtime, the Services item default title is `Speak with Erlo`, `NSPortName` is `Erlo`, `NSMessage` stays `speakSelection` (the selector contract is unchanged), the Speech HUD title and media metadata say `Speak with Erlo`/`Erlo`, and the Speak backend's user-facing copy says Erlo. | DEC-087 |
| R-006 | **Setup copy and permission prompts.** All user-facing strings become Erlo: Setup title/labels, `Start Erlo at login`, window title, the accessibility/Accessibility-PostEvent/Input Monitoring/Microphone/Login Items guidance and status strings, History's unreadable-file banner, diagnostics labels, the provider check prompt (`Erlo connection check.`), About/Hide/Quit menu items (`About Erlo`, `Hide Erlo`, `Quit Erlo`), and the recording HUD panel title (`Erlo recording`). `NSMicrophoneUsageDescription` in both scripts' generated Info.plist reads "Erlo needs microphone access for hold-to-talk transcription." (or equivalent Erlo-only wording). | DEC-087 |
| R-007 | **Paths, env vars and internal Echo tokens.** New defaults are `~/Library/Application Support/Erlo/config.json`, `~/Library/Application Support/Erlo/transcription-history.json`, `~/Library/Application Support/Erlo/connection-receipt.json`, `~/Library/Application Support/Erlo/.config.json.lock`, and `~/logs/erlo_diagnostics.log`; the UI diagnostics label names the new log path. Every transient Echo-derived name is renamed (temp audio `erlo-<UUID>.m4a`, `erlo-preview-…`, `erlo-speak-…`, output-test token `erlo-output-test-…`, dispatch queue label `erlo.audio-capture.configuration`). Script/test env vars become `ERLO_VERSION`, `ERLO_BUILD`, `ERLO_SIGNING_IDENTITY`, `ERLO_TEST_ROOT`. Provider env names (`OPENAI_API_KEY`, `GOOGLE_CLOUD_PROJECT`, `GCLOUD_PROJECT`, `CLOUDSDK_CORE_PROJECT`, `GOOGLE_VERTEX_LOCATION`, `VERTEX_LOCATION`, `GOOGLE_CLOUD_LOCATION`) and `LOGGING_LEVEL` are unchanged. | DEC-087 |
| R-008 | **iOS project naming.** The separate iOS scaffold is renamed consistently: project/targets `Erlo`/`ErloKeyboard`, display names, bundle identifiers `com.rohanawhad.erlo` and `com.rohanawhad.erlo.keyboard`, app group `group.com.rohanawhad.erlo`, URL scheme `erlo` (`erlo://record`), directories `ios/Erlo`/`ios/ErloKeyboard`, Swift names such as `ErloApp`/`ErloShortcuts`, `make_secrets.sh` output and config path, Secrets template comments, and `.gitignore` entries. No iOS data migration is required (ASM-003). | DEC-087 |

### 2.4 Requirements — upgrade safety and migration

| ID | Normative requirement (`MUST`/`SHALL`) | Trace |
| --- | --- | --- |
| R-009 | **Copy-forward legacy data migration (the chosen reversible path).** On Erlo's first launch, when a destination is missing and a legacy source exists, the app MUST copy `config.json`, `transcription-history.json`, `connection-receipt.json` (and, best-effort, `echo_diagnostics.log`) from the Echo locations to the Erlo locations byte-for-byte. It MUST NOT move, rename, truncate or delete a legacy source; it MUST NOT merge; it MUST NOT overwrite an existing destination; it MUST NOT copy the `.config.json.lock` file. Old Echo.app/data remain individually recoverable (R-016, R-030). | DEC-087 |
| R-010 | **Ordering and idempotence.** Migration MUST complete before any read, write or seed of the new config/history/receipt/log, before `TranscriptionHistoryStore.load()`, before `ShellEnvSeed.seedIfConfigMissing()`, before login observation, and before the first log write. It MUST be idempotent: a second run with the same paths copies nothing and creates nothing. A fresh install with no legacy source creates no files. | DEC-087 |
| R-011 | **Transactional migration failure is safe and visible.** A required migration MUST be all-or-nothing over the required files: stage every needed copy of `config.json`, `transcription-history.json` and `connection-receipt.json` in same-directory temp files and publish (rename) them only after ALL required staged copies succeed. On any required copy failure Erlo MUST delete all staged temps, publish none of that attempt's copies, leave pre-existing destinations and every legacy source untouched, and MUST NOT continue to normal startup or write any other new-path state; it MUST surface a local error naming the failed path and legacy source (never file contents), exit, and retry the complete attempt on a later launch. The `echo_diagnostics.log` copy runs only after the required transaction publishes; a log-copy failure is logged and does not block startup. | DEC-087 |
| R-012 | **Settings, API key and ADC survive.** The migration MUST preserve every `config.json` field byte-for-byte, including `transcription_provider`, `openai_api_key`, `openai_transcription_model`, `openai_transcription_endpoint`, `gemini_project`, `gemini_location`, `gemini_model`, `launch_at_login` and `live_transcription_enabled`. The JSON keys MUST NOT be renamed. The Google ADC file at `~/.config/gcloud/application_default_credentials.json` is user-global: it MUST be read unchanged, not copied, moved, reset or rewritten. No secret (key/token/transcript) may be logged during migration. | DEC-087 |
| R-013 | **History survives and keeps its semantics.** A migrated `transcription-history.json` MUST remain the same version-1 document (entries `id`, `recorded_at`, `text`; newest-first; cap 1000; FIFO eviction; Clear writes an empty version-1 document; unreadable files are never overwritten, truncated or deleted). Copies are byte-exact and unparsed; after migration the sole writer is the new-path history store. Old history remains untouched. | DEC-087 |
| R-014 | **Launch-at-login preference and legacy login agent.** The migrated `launch_at_login` value is the saved login preference. Ordering is normative: before the old Echo.app is moved/renamed and before the installer writes any agent, a verified previous-name Echo legacy agent at `~/Library/LaunchAgents/com.echo.app.plist` (label `com.echo.app`; `/usr/bin/open <Echo.app>`; RunAtLoad true; KeepAlive false; target a verified app with `CFBundleIdentifier` `com.echo.app`, `CFBundleExecutable` `Echo`, executable present) MUST be captured: the old job unloaded and the original plist byte-copied to a timestamped backup `~/Library/Application Support/Erlo/Legacy/com.echo.app.plist.<timestamp>` (never deleted). In the installer path (R-016) the installer then writes, after installing `Erlo.app`, the same-path/label agent targeting `~/Applications/Erlo.app` and loads it when the previous agent was enabled (a disabled agent stays disabled); a verified enabled agent is thereby retargeted even without `--launch-at-login`. When no previous-name agent exists, `--launch-at-login` writes/loads a fresh Erlo agent only if the canonical plist path does not hold an unrecognized foreign file. A verified current-name Erlo agent or native `SMAppService.mainApp` registration is observed/adopted, not duplicated. A foreign/unrecognized plist MUST NOT be modified or deleted (the installer skips the write and prints the conflict; the app keeps its existing conflict report). For an upgrade path that did not run the installer, the app retires a verified previous-name agent (unload + backup) before login observation only when its Echo.app target still exists; if retired agent state or the migrated preference is on, the normal Erlo login item is registered. If retirement/registration cannot be verified, show the honest login failure rather than claim success. No `tccutil`. | DEC-087 |
| R-015 | **macOS permissions survive.** Existing Microphone, Accessibility, PostEvent and Input Monitoring grants made to Echo MUST continue to apply to Erlo without a reset or re-grant, via R-004's retained bundle identifier + signing continuity. No code path, installer step, test or doc instruction may call `tccutil reset` on these services automatically. Where macOS shows a prompt/system-settings row, the app name shown is Erlo (R-006). | DEC-087 |
| R-016 | **Installed-app migration and rollback.** `scripts/install_app.sh` MUST install `~/Applications/Erlo.app` and MUST NOT delete the prior app or any legacy data. Order: (1) capture/retire a verified previous-name login agent per R-014 (unload + backup original plist); (2) if a verified `~/Applications/Echo.app` exists (`CFBundleIdentifier` `com.echo.app`, `CFBundleExecutable` `Echo`), move it to `~/Applications/Echo.app.legacy-<timestamp>`; (3) install `Erlo.app`; (4) write/load the Erlo-targeting same-path/label agent per R-014 (a disabled old agent stays disabled). The installer MUST NOT move `Echo.app` before step 1 and MUST NOT overwrite an unbacked-up verified legacy plist or any foreign/unrecognized plist (if present, skip the `--launch-at-login` write and print the conflict). Without a verified prior app it touches no app. The manual `/Applications` flow is documented in the same order. Rollback: quit Erlo, restore the old app backup (or reinstall the old release), restore the login-agent backup if needed, launch Echo — old data/log are still at the legacy paths and unchanged. Changes made only in Erlo after migration are not reflected back. | DEC-087 |
| R-017 | **Dictation/product behaviour is unchanged.** The rename MUST NOT change: right-Option-only hold (immediate activation, 0.15 s minimum), combo cancellation in either order with its latch, the deferred provider/config rules, live-transcription toggle **default off** and its opt-in meaning (preview is HUD/History-draft only; final-only whole-file transcript is the only inserted text), HUD behaviour while recording/transcribing/retrying, retry/timeout policy, History (always on, cap 1000, clear/copy/unreadable), order and method of text insertion, clipboard-free dictation and the preserved Edit-menu responders, Quit/shutdown cleanup, and existing Setup/permission/login/notification semantics. This is a rename, not a behaviour change. | DEC-087, INT-024 |
| R-018 | **Rename-only scope.** No new product feature, setting, provider, permission, dependency, flow or workflow is introduced. Changes are limited to names, paths, identity strings, migration and the documentation/license artifacts required by DEC-087. Existing contracts keep their semantics; a change that needs new behaviour is out of scope and needs a human decision. | INT-024, DEC-087 |

### 2.5 Requirements — repository, documentation, license and release

| ID | Normative requirement (`MUST`/`SHALL`) | Trace |
| --- | --- | --- |
| R-019 | **Live documentation and links.** `README.md`, `INSTALL.md`, `UNINSTALL.md`, `docs/SETUP.md`, `docs/troubleshooting-permissions.md`, `docs/recording-reliability.md`, `docs/name-conflict-check.md` and `AGENTS.md` MUST use Erlo for the current product, the new paths/env-vars/commands/bundle-name explanations, and the new repository URL only. They MUST document the migration, retained legacy identifiers, rollback and the license/independence statements. Legacy names may appear only inside the marked legacy regions of SD-010. `devlogs.md` gains a new dated entry for this rename; old entries stay untouched (R-020). | DEC-087 |
| R-020 | **Historical records are frozen.** `.hai/**`, `spec.md`, the dated `docs/*-spec.md` documents, `docs/RESEARCH_superwhisper_echo.md`, `docs/evidence/**`, `docs/ui-drafts/**` and pre-rename `devlogs.md` entries MUST NOT be rewritten, renumbered, renamed or deleted; they record the product's history under its old name. A reader must be able to see they are historical; they are excluded from the branding audit (SD-009, SD-010). | DEC-087 |
| R-021 | **Screenshots.** Any screenshot embedded in a live doc or a new release MUST show Erlo branding (no Echo wordmark). The live docs at this commit embed no screenshots, so no new screenshot is mandatory; historical evidence/draft images (`docs/evidence/**`, `docs/ui-drafts/**`) stay as historical record. If a live doc or release page embeds an old-brand screenshot, it MUST be replaced or removed before release. | DEC-087 |
| R-022 | **GitHub repository rename (owner-manual, not local).** The GitHub repository `RohanAwhad/superwhisper-clone` is renamed by its owner to `RohanAwhad/erlo`, and its description becomes an Erlo description with no `superwhisper`/Echo wording (SD-002). All documentation points at the new URL; the local `origin` remote is repointed to the new URL by the operator. GitHub-managed old-URL redirects keep old links working while the old slug is not reused; this redirect is outside local repository control and MUST NOT be promised as a local action. | DEC-087 |
| R-023 | **Name-conflict check recorded before v1.0.0.** A dated record MUST exist at `docs/name-conflict-check.md` stating the chosen name (Erlo), the date, the sources checked (existing apps, trademarks, domains), the findings, the residual risk and the conclusion; it MUST be explicitly labelled **preliminary and not legal clearance**. It MUST record the owner's acceptance of the RES-030 preliminary screen as the issue #3 name-conflict check (DEC-089), incorporating the preliminary RES-030 facts (no exact live/dead ERLO USPTO word mark; closest live marks ERLOOM/ERLOVA/ARLO; Spanish ERLO classes 7/37; domain availability status). No further clearance or signature gate is imposed by this intent; the record MUST NOT overstate the screen as legal clearance. | DEC-087, DEC-089 |
| R-024 | **Explicit license.** The repository MUST contain a root `LICENSE` with the complete MIT License text (SPDX identifier `MIT`) and a copyright line naming **Rohan Awhad** (DEC-088), and `README.md` MUST have a License section naming MIT and linking `LICENSE`. | DEC-087, DEC-088 |
| R-025 | **No implied affiliation.** `README.md` MUST carry an explicit independence statement (for example: "Erlo is an independent project and is not affiliated with, endorsed by, or sponsored by Apple, OpenAI, Google, or any other company."), and the license/README MUST NOT imply affiliation with Superwhisper or any other product. | DEC-087 |
| R-026 | **Release artifacts.** `scripts/package_release.sh` and the installer MUST use Erlo naming: `APP_NAME=Erlo`, bundle `Erlo.app`, executable `Erlo`, `ERLO_VERSION`, `ERLO_BUILD`, `ERLO_SIGNING_IDENTITY`, output `dist/Erlo-<version>.dmg`, volume name `Erlo <version>`, and Erlo-only printed instructions. `dist/Echo-*` paths MUST NOT be written by the new script; existing old DMGs/releases stay historical. Packaging behaviour (arm64 release build, signing fallback, quarantine note) is unchanged apart from names. Release notes for the new release use Erlo. | DEC-087 |
| R-027 | **Complete before v1.0.0.** All mandatory gates in §12 MUST pass and be recorded before any `v1.0.0` tag or release is created. No v1.0.0 release may be cut while this rename, the license, the independence statement or the recorded conflict check is missing. | INT-024, DEC-087 |
| R-028 | **Installer must not destroy existing settings.** `scripts/install_app.sh` MUST NOT write/replace `~/Library/Application Support/Erlo/config.json` when a new-path OR legacy-path config exists, even if `OPENAI_API_KEY` is set; it prints that existing settings are preserved and leaves migration to the app. It writes its env-derived config only when neither config exists. It MUST NEVER write the legacy config path. | DEC-087 |
| R-029 | **Tests remain honest.** Every existing test/assertion stays (renamed where its name/path changed); no test is deleted, skipped, disabled, weakened or exempted to accommodate the rename. `PasteboardInvariantTests` and its source-text audit remain fully effective with updated paths. New tests cover the migration, naming and audit rules below. | DEC-087 |
| R-030 | **Retained legacy artifacts are documented.** Every intentionally retained Echo/superwhisper identifier MUST be listed in the "Retained legacy identifiers" table in README/SETUP (or linked from them): at minimum `com.echo.app` (R-004), `~/Library/LaunchAgents/com.echo.app.plist` (R-014), legacy data log/paths read by migration, old app backup path (R-016), historic docs and old repository URL redirects (R-022). The table states why each remains and that it is not current product naming. Unlisted Echo/superwhisper naming in current product text is a failure. | DEC-087 |

### 2.6 Trace coverage summary

- **DEC-086** is implemented by R-001/R-002 (product name, build identity).
- **DEC-087** spans all 30 requirements: naming (R-001–R-008), migration/upgrade safety (R-009–R-016), preserved
  behaviour (R-017–R-018), repository/docs/screenshots/license/affiliation (R-019–R-025) and release/pre-v1.0.0
  (R-026–R-030).
- **DEC-088** is implemented by R-024 (MIT License text with copyright holder Rohan Awhad).
- **DEC-089** is implemented by R-023 (record the preliminary ERLO conflict screen, labelled preliminary and
  not legal clearance).
- **INT-024** is cited by R-001, R-002, R-017, R-018, R-027 (product rename + pre-v1.0.0 ceiling).
- **INS-011** and **INS-012** are workflow instructions; they imply no product requirement (see §2.2 note).
- Every `R-*` has at least one normative `INT_*`/`DEC-*`/`INS-*` trace; no requirement cites an assumption,
  observation, research or evidence record as its authority.

---

## 3. Architecture and component boundaries

### 3.1 Current shape (base `a09257a`, verified by source read)

- One SwiftPM executable target **Echo** at `Sources/superwhisper/`, and test target **EchoTests** at
  `Tests/EchoTests/` (`Package.swift:7,12,18-24`). No third-party SwiftPM dependencies.
- Entry: `@main EchoApp` → `EchoAppDelegate` (`AppDelegate.swift`) → `MainPageRuntime` (`MainPageRuntime.swift`)
  → `AppState`/`AppStore` reducer and effect runner → AppKit controllers
  (`UI/EchoWindowController`, `UI/RecordingHudController`, `UI/SpeechHudController`) and the dictation actor.
- Persistent I/O is wired in `MainPageDependencies.live()` (`MainPageRuntime.swift:558-640`):
  `AppConfig` (config, `Transcriber.swift:49`), `TranscriptionHistoryStore` (history,
  `TranscriptionHistory.swift:173`), `ConnectionReceiptStore` (receipt alongside config,
  `ProviderConnection.swift:263`), `EchoLogger.logFileURL` (`Logging.swift:25`), `ShellEnvSeed` (first-run
  shell env seeding), and `LoginItemAdapter.live()` (`LaunchAtLogin.swift:494`).
- Login identity at base: bundle id `com.echo.app` and executable `Echo`/`Contents/MacOS/Echo` are verified by
  `EchoLoginBundle.isVerified` (`LaunchAtLogin.swift:254-256`); the legacy agent is
  `~/Library/LaunchAgents/com.echo.app.plist` with label `com.echo.app`; the runtime also uses
  `SMAppService.mainApp`. `LoginPolicy` keeps the saved preference (`launch_at_login`) distinct from the OS
  observation.
- ADC is the user-global file `~/.config/gcloud/application_default_credentials.json`
  (`VertexAuth.swift:33-34`), not Echo-specific.
- Installer `scripts/install_app.sh`: constants `APP_NAME=Echo`, `APP_BUNDLE_ID=com.echo.app`,
  `CONFIG_DIR=…/Application Support/Echo`, `APP_DIR=~/Applications/Echo.app` (lines 5–12); it writes an
  `Info.plist` with Echo display name, `NSMicrophoneUsageDescription`, `Speak with Echo` and `NSPortName=Echo`
  (51–96); signs with `ECHO_SIGNING_IDENTITY` (106); with `OPENAI_API_KEY` set it unconditionally replaces
  `config.json` (125–137); `--launch-at-login` writes the `com.echo.app.plist` agent (139–161).
- Packager `scripts/package_release.sh`: `APP_NAME=Echo`, `ECHO_VERSION`/`ECHO_BUILD`,
  `dist/Echo-<version>.dmg`, volume `Echo <version>`, `dist/Echo.app`, `ECHO_SIGNING_IDENTITY`
  (lines 4–22, 32, 46–92, 96, 120–136).
- Repository metadata at drafting (`gh repo view RohanAwhad/superwhisper-clone`): repo name
  `superwhisper-clone`, description "this is a open source rough implementation of superwhisper built with
  superwhisper", URL `https://github.com/RohanAwhad/superwhisper-clone`, private, default branch `main`.
  Latest tag `v0.6.0`. No `.github/` workflows and no in-repo releasing automation.
- iOS is a separate XcodeGen project (`ios/project.yml`) not built by SwiftPM: targets `Echo`/`EchoKeyboard`,
  bundle ids `com.rohanawhad.echo`/`.keyboard`, app group `group.com.rohanawhad.echo`, URL scheme `echo`.
  `ios/scripts/make_secrets.sh` reads `~/Library/Application Support/Echo/config.json` and writes
  `ios/Echo/Secrets.swift` (gitignored); `ios/Secrets.template.swift` is checked in. No public iOS release exists
  (devlog 2026: "personal sideloading"; see ASM-003).

### 3.2 Component boundaries after the rename

| Component | Owns | Must NOT own / must not change |
| --- | --- | --- |
| `LegacyIdentity` (new; SD-005) | Namespace of old brand strings/ids/paths (`com.echo.app`, legacy dirs/log/plist/app names, old repo slug) and the retained-legacy allowlist. | No behaviour. No old-name literal elsewhere in product sources (except migration tests). |
| `LegacyDataMigration` (new; SD-017) | The one-time copy from legacy→new paths, `MigrationReport`, failure classification, called before state initialisation. | Does not parse/edit JSON, does not delete/move sources, does not handle login or app bundles, no networking. |
| `AppConfig` / `PersistedConfig` | Config schema, locked read-modify-write, config path constant. | Keys unchanged; still refuses to replace unreadable config. |
| `TranscriptionHistoryStore` | The sole writer of the versioned history; new default path. | No schema change; unreadable-file protection unchanged. |
| `ConnectionReceiptStore` | Receipt filename and fingerprint validation alongside config. | Derives from config URL; no new state. |
| `ErloLogger` | Diagnostic log path (`~/logs/erlo_diagnostics.log`). | No secrets/transcript text; logging rules unchanged. |
| `LoginPolicy` / `LoginItemAdapter` / login identity migration | Preference persistence; login observation; verified legacy-agent retirement and Erlo login registration. | No TCC changes, no foreign-agent modification, no silent disable of a true preference. |
| `ShellEnvSeed` | First-run seeding only when the new config is missing. | Must run after migration; never overwrite a migrated config. |
| `ErloAppDelegate` / `MainPageRuntime.live()` / UI controllers | Wiring, state, effects and user-facing copy. | No behaviour change; only names/paths/copy change. |
| `scripts/install_app.sh` | Build/install bundle, signing, optional env config, optional legacy agent, legacy app backup. | Does not migrate data files; does not delete old app/data; does not overwrite an existing config. |
| `scripts/package_release.sh` | Release DMG/app/volume names and signing env. | Packaging algorithm unchanged; no new artifact feature. |
| GitHub repo (external) | Slug, description, redirects, release pages. | Not achievable from local repo; owner-manual (R-022). |
| iOS project (separate) | XcodeGen target names/ids/paths. | No SwiftPM gating; no iOS migration. |

### 3.3 Old→new boundary sketch (non-normative; exact requirement is §4)

```
ErloApp.main()
  └─ LegacyDataMigration.runIfNeeded(paths: .live)      // BEFORE any app state is read/created
        legacy ~/Library/Application Support/Echo/{config.json, transcription-history.json,
                                                    connection-receipt.json}
            ──(required set: stage all → publish all, byte-exact)──▶
        new   ~/Library/Application Support/Erlo/{same names}
        legacy ~/logs/echo_diagnostics.log ──copy-if-missing (after publish)──▶ ~/logs/erlo_diagnostics.log
  └─ ErloAppDelegate → MainPageRuntime.live()
        AppConfig(new config URL) · TranscriptionHistoryStore(new history URL)
        ConnectionReceiptStore(deriving from new config URL) · ErloLogger(new log URL)
        LoginIdentityMigration (before LoginItemAdapter observation; installer already captured/retargeted a
        verified previous-name agent before moving Echo.app) → LoginPolicy
```

The exact old/new names and paths are in §4.2; the migration semantics are R-009–R-011.

### 3.4 Retained legacy identifiers (the R-030 register; also goes in README/SETUP)

| Retained identifier | Why it remains (and status) |
| --- | --- |
| `com.echo.app` (CFBundleIdentifier) | The TCC/SMAppService client identity; changing it would drop existing permissions (R-004, ASM-001). Not user-facing product naming. |
| `~/Library/LaunchAgents/com.echo.app.plist` and label `com.echo.app` | The existing legacy login-agent path/label tied to the retained bundle id. New content targets Erlo; the verified old Echo-targeting file is moved to the migration backup (R-014). |
| Legacy data locations: `~/Library/Application Support/Echo/…`, `~/logs/echo_diagnostics.log` | Read-only migration sources; never written after this change. |
| `~/Applications/Echo.app` (and `/Applications/Echo.app`) | Old app; installer/manual runbook moves a verified copy to a timestamped backup; kept for rollback. |
| Old repository slug `RohanAwhad/superwhisper-clone` | GitHub redirects; docs use the new URL only. Redirect is GitHub-managed and ceases if the old slug is reused. |
| Historical records (`.hai/**`, `spec.md`, dated `docs/*-spec.md`, `docs/RESEARCH_superwhisper_echo.md`, `docs/evidence/**`, `docs/ui-drafts/**`, old `devlogs.md` entries) | Preserved verbatim (R-020). |
| `ECHO_*` env vars | **Not retained**; renamed to `ERLO_*` (SD-012). Legacy `ECHO_*` values are not honored. |

---

## 4. Data model, I/O contracts, validation and state ownership

### 4.1 Persisted data contracts (unchanged by this intent)

- **Config** (`<app support>/config.json`, mode 600 when written by the installer): `PersistedConfig` keys
  `transcription_provider`, `openai_api_key`, `openai_transcription_model`,
  `openai_transcription_endpoint`, `gemini_project`, `gemini_location`, `gemini_model`, `launch_at_login`,
  `live_transcription_enabled`. Types, defaults and readiness rules are unchanged. Defaults: OpenAI model
  `gpt-4o-mini-transcribe`, endpoint `https://api.openai.com/v1/audio/transcriptions`; Gemini model
  `gemini-3.5-flash`, location `global`; `defaultGeminiProject` empty; live off by default.
- **History** v1 document: `{"version":1,"entries":[{"id":<UUID>,"recorded_at":<date>,"text":<string>}]}`. Always on,
  newest-first, cap 1000 (oldest FIFO), Clear writes an empty v1 document, unreadable file is never overwritten.
- **Connection receipt** (`connection-receipt.json`): unchanged schema; fingerprint matches saved settings/ADC;
  copied byte-exact alongside config so its fingerprint references stay consistent.
- **ADC**: `~/.config/gcloud/application_default_credentials.json`; unchanged, never copied or rewritten.
- **Log**: line-oriented diagnostics; no transcript/selection/keys/tokens. Path only changes.
- **Config lock**: `.<config filename>.lock` next to config (`withConfigLock`, `Transcriber.swift` around :235);
  transient coordination file, not state, not migrated. New path is
  `~/Library/Application Support/Erlo/.config.json.lock`.

### 4.2 Exact path/name map (old → new)

| Surface | Old (base `a09257a`) | New |
| --- | --- | --- |
| SwiftPM package/product/target | `Echo` | `Erlo` |
| Test target/module | `EchoTests` | `ErloTests` |
| Source directory | `Sources/superwhisper/` | `Sources/erlo/` |
| Test directory | `Tests/EchoTests/` | `Tests/ErloTests/` |
| Source files with brand | `UI/EchoWindowController.swift`, `UI/EchoMainMenu.swift` | `UI/ErloWindowController.swift`, `UI/ErloMainMenu.swift` |
| Built app / executable | `Echo.app`, `Contents/MacOS/Echo` | `Erlo.app`, `Contents/MacOS/Erlo` |
| Installer app path | `~/Applications/Echo.app` | `~/Applications/Erlo.app` |
| Manual install path | `/Applications/Echo.app` | `/Applications/Erlo.app` |
| Bundle id / team | `com.echo.app`, Apple Development `X4S29CEYYG` | **unchanged** (retained, R-004) |
| Legacy agent | `~/Library/LaunchAgents/com.echo.app.plist`, label `com.echo.app` | same path/label (retained); content targets Erlo; verified old agent moved to backup |
| App support dir | `~/Library/Application Support/Echo/` | `~/Library/Application Support/Erlo/` |
| Config file | `~/Library/Application Support/Echo/config.json` | `~/Library/Application Support/Erlo/config.json` |
| History file | `~/Library/Application Support/Echo/transcription-history.json` | `~/Library/Application Support/Erlo/transcription-history.json` |
| Receipt file | `~/Library/Application Support/Echo/connection-receipt.json` | `~/Library/Application Support/Erlo/connection-receipt.json` |
| Lock file | `…/Echo/.config.json.lock` | `…/Erlo/.config.json.lock` (not migrated) |
| Diagnostics log | `~/logs/echo_diagnostics.log` | `~/logs/erlo_diagnostics.log` |
| Temp audio / queue / token | `echo-<UUID>.m4a`, `echo-preview-…`, `echo-speak-…`, `echo-output-test-…`, `echo.audio-capture.configuration` | `erlo-…` / `erlo.audio-capture.configuration` |
| Version/build/signing/test env | `ECHO_VERSION`, `ECHO_BUILD`, `ECHO_SIGNING_IDENTITY`, `ECHO_TEST_ROOT` | `ERLO_VERSION`, `ERLO_BUILD`, `ERLO_SIGNING_IDENTITY`, `ERLO_TEST_ROOT` |
| Services item / port | `Speak with Echo` / `Echo` | `Speak with Erlo` / `Erlo` (message selector stays `speakSelection`) |
| DMG / volume | `dist/Echo-<version>.dmg` / `Echo <version>` | `dist/Erlo-<version>.dmg` / `Erlo <version>` |
| Repo slug / URL | `RohanAwhad/superwhisper-clone` / `https://github.com/RohanAwhad/superwhisper-clone` | `RohanAwhad/erlo` / `https://github.com/RohanAwhad/erlo` |
| Repo description | "this is a open source rough implementation of superwhisper built with superwhisper" | `Erlo — a hold-to-talk macOS dictation app.` (SD-002; wording may vary, no old brand) |
| iOS bundle ids / group / scheme | `com.rohanawhad.echo`, `.keyboard`, `group.com.rohanawhad.echo`, `echo` | `com.rohanawhad.erlo`, `.keyboard`, `group.com.rohanawhad.erlo`, `erlo` |
| iOS targets/dirs | `Echo`, `EchoKeyboard`, `ios/Echo/…`, `ios/EchoKeyboard/…` | `Erlo`, `ErloKeyboard`, `ios/Erlo/…`, `ios/ErloKeyboard/…` |

### 4.3 Migration I/O contract

**Inputs (read-only):** the four legacy paths above (only when the destination is missing). **Outputs:** new-path
files. **No** network, no provider calls, no TCC/launchctl action (login migration is a separate component), no
mutation of legacy files.

**Required-file transaction.** The required files are `config.json`, `transcription-history.json` and
`connection-receipt.json`. Build the required set as those with a legacy source and no destination; a destination
that already exists is skipped and never touched.

1. For each required file needing copy, copy its legacy bytes into a same-directory staged temp file (not yet a
   destination); preserve the source's POSIX permissions and create the destination directory owner-only (0700).
2. Only when EVERY required staged copy succeeds, publish (rename) all staged files to their destinations.
3. If any required staged copy fails, delete all staged temp files for that attempt and publish none of that
   attempt's copies; pre-existing destinations and all legacy sources stay untouched. Report `failed`, halt
   normal startup (R-011), and the next launch retries the complete attempt.
4. If no required copy is needed → nothing (a fresh install creates no config/history/receipt).

A leftover temp file from an interrupted attempt is never treated as a destination. `echo_diagnostics.log` is
copied best-effort only after the required transaction publishes (copy-if-missing; failure logged, no block).
`.config.json.lock` is never copied. The transaction is idempotent and creates no files on a clean install.

**Preconditions/ordering.** Call before any new-path state is read/written/seeded, before `historyStore.load()`,
before `ShellEnvSeed.seedIfConfigMissing()`, before login observation, before the first log write (R-010). The
resulting report is typed (`copied`, `destinationExists`, `noLegacy`, `failed` per file plus the transaction
publish/fail outcome) and drives R-011.

**Validation boundaries.** Migration never parses or rewrites the JSON; validation happens later in the existing
readers and keeps their current behaviour: an unreadable config is not replaced by save paths
(`.invalidExistingConfig`), an unreadable history shows the existing unreadable banner and is never overwritten or
deleted, and a receipt that no longer matches is simply ignored. No file content, key, token or transcript is
logged; paths, names, byte counts and typed outcomes only.

**Failure table.**

| Case | Required behaviour |
| --- | --- |
| Destination exists (any bytes) | Skip; never overwrite/merge; new is authoritative. |
| No legacy source, no destination | No-op; no directory/file creation on a fresh install. |
| Legacy source exists, destination missing, copy succeeds | Byte-identical new file with source permissions; source untouched. |
| Copy fails for a required file (permission, disk, destination is a directory) | The whole required attempt is discarded: all staged temps deleted; no required destination from this attempt is published; pre-existing destinations and legacy untouched; halt normal startup with a visible error naming the paths; next launch retries the complete attempt; log typed failure without contents (R-011). |
| One required copy was staged, then another required copy fails | The already-staged files are discarded too (no destination published); see the previous row. |
| Existing destination for one required file, another missing copy fails | Existing destination untouched (never overwritten); no new required destination from the failed attempt; legacy untouched (R-011). |
| Copy fails for log only (attempted after the required transaction publishes) | Log it; do not block startup; legacy log intact. |
| Legacy JSON is unreadable | Still copied byte-exact; then existing readers show the existing unreadable/not-replaced behaviour (R-012/R-013). |
| Second launch after a successful migration | No-op (destination exists); legacy untouched. |
| Both legacy and new exist | New wins; legacy untouched; no merge. |

### 4.4 Login-agent migration contract (R-014)

**Ordering and ownership.** The step that moves the old app bundle owns the login ordering. `install_app.sh`
handles a verified previous-name Echo agent BEFORE it moves `~/Applications/Echo.app` and BEFORE any write to
`~/Library/LaunchAgents/com.echo.app.plist`; the documented manual `/Applications` flow follows the same order.
No step may move the target Echo.app first and then try to verify its agent (the target would no longer verify).
An upgrade path that does not run the installer may retire a previous-name agent on first Erlo launch only while
its target Echo.app still exists and verifies.

- **Current-name verification** after rename: `ErloLoginBundle.isVerified` accepts identifier `com.echo.app`,
  executable name `Erlo`, executable path `Contents/MacOS/Erlo` (bundle id unchanged per R-004).
- **Previous-name agent**: the legacy plist `~/Library/LaunchAgents/com.echo.app.plist` is parsed with the
  existing strict shape (`Label com.echo.app`; `ProgramArguments = ["/usr/bin/open", "<absolute path>"]`;
  `RunAtLoad true`; `KeepAlive false`; optional `Disabled`). It is a previous-name Echo agent only if the target
  bundle is a verified app with `CFBundleIdentifier com.echo.app`, `CFBundleExecutable Echo`, and the executable
  exists. A malformed/foreign plist is never touched or deleted; existing conflict reporting applies.
- **Installer ordering (primary path, R-016):**
  1. Before moving Echo.app or writing any agent: if the canonical plist is a verified previous-name Echo agent,
     unload/disable the old job and byte-copy the original plist to
     `~/Library/Application Support/Erlo/Legacy/com.echo.app.plist.<timestamp>` (never delete).
  2. Move the verified `~/Applications/Echo.app` to `~/Applications/Echo.app.legacy-<timestamp>` and install
     `~/Applications/Erlo.app`.
  3. Write the same-path/same-label `com.echo.app` agent whose `ProgramArguments` target is
     `~/Applications/Erlo.app`, and load it when step 1's agent was enabled. A launchctl-disabled old agent stays
     disabled; an enabled old agent is retargeted to Erlo even when `--launch-at-login` was not passed. Only when
     no previous-name agent exists may `--launch-at-login` write/load a fresh Erlo agent — and only if the
     canonical path does not hold an unrecognized file.
  4. The original plist bytes remain in the backup; nothing is deleted; loading the retargeted agent never starts
     the old Echo app. A verified current-name Erlo agent is not foreign: it may be reused, not replaced by a
     second mechanism.
- **Foreign/unrecognized agent**: never modified or deleted. If `--launch-at-login` is requested while such a file
  occupies the canonical path, the installer MUST NOT overwrite it: skip the write, print the conflict, and
  continue installing the app. The app keeps its existing conflict report.
- **App-side path (installer not run):** if the canonical plist is a verified previous-name agent whose Echo.app
  target still exists, unload it and move its plist to the same timestamped backup, then let the existing login
  policy observe/register the Erlo item per the migrated preference. (After `install_app.sh` there is no
  previous-name agent at the canonical path: it has been retargeted to Erlo or retired.)
- **Carry preference**: the migrated `launch_at_login` value is the saved preference; when absent, the verified
  agent state captured before retirement is the initial value. A verified current-name Erlo agent or native
  `SMAppService.mainApp` registration is observed/adopted and not duplicated. If desired is true and no Erlo item
  exists, register the normal Erlo login item; if desired is false, create none. On a verification failure show
  the existing login-unavailable/needs-approval copy — never silently claim On or flip the saved preference.
- This migration MUST run before the first login status is rendered (no brief "conflicting Echo agent" flash) and
  must not use `tccutil`.

### 4.5 Installer / packager contracts

- `install_app.sh` after rename: `APP_NAME=Erlo`; `APP_BUNDLE_ID=com.echo.app` (retained); `CONFIG_DIR`/
  `CONFIG_FILE` = Erlo new path; `APP_DIR=~/Applications/Erlo.app`; executable inside `…/MacOS/Erlo`; new
  Info.plist display/name/executable, microphone description, Services `Speak with Erlo`, `NSPortName=Erlo`;
  `ERLO_SIGNING_IDENTITY` override; build output `.build/release/Erlo`; messages mention Erlo; all paths use new
  names.
- **Mandatory installer order (R-014/R-016):** (1) before moving `Echo.app` or touching the plist, capture a
  verified previous-name Echo login agent: unload it and byte-copy the original plist to
  `~/Library/Application Support/Erlo/Legacy/com.echo.app.plist.<timestamp>`; (2) move verified
  `~/Applications/Echo.app` to `~/Applications/Echo.app.legacy-<timestamp>`; (3) install `Erlo.app`; (4) after
  install, write the same-path/label agent targeting `~/Applications/Erlo.app` and load it only when the previous
  agent was enabled (a disabled agent stays disabled). If no previous-name agent existed, `--launch-at-login`
  writes/loads a fresh Erlo agent; a verified current-name Erlo agent may be reused. If an unrecognized/foreign
  plist occupies the canonical path, never overwrite it: skip the `--launch-at-login` write and print the
  conflict.
- **Legacy app backup (step 2, before installing Erlo.app):** if `~/Applications/Echo.app` exists and its
  Info.plist has `CFBundleIdentifier com.echo.app` and `CFBundleExecutable Echo`, move it to
  `~/Applications/Echo.app.legacy-<timestamp>`; otherwise leave it and print a warning. Never delete.
- **Manual `/Applications` flow:** the runbook documents the same order — capture/backup a verified previous-name
  agent before moving `/Applications/Echo.app`; after installing `/Applications/Erlo.app`, write the
  same-path/label agent targeting it (only when a previous agent was enabled / `--launch-at-login`); a foreign
  plist is untouched. The script itself never touches `/Applications`.
- **Config guard:** when `OPENAI_API_KEY` is set, the script writes the new config only when neither
  `…/Erlo/config.json` nor `…/Echo/config.json` exists; if either exists it skips the write and says settings are
  preserved (legacy-only config is migrated by the app on first launch). It never writes the old path.
- **packager** after rename: `APP_NAME=Erlo`, `ERLO_VERSION` (default 0.6.0), numeric `ERLO_BUILD` (default 9),
  `ERLO_SIGNING_IDENTITY`, `dist/Erlo.app`, `dist/Erlo-<version>.dmg`, volume `Erlo <version>`; printed
  instructions use Erlo; signing fallback/verify/DMG steps unchanged. It must not write any `dist/Echo-*` path.

### 4.6 State ownership

| State | Owner | Durable location at base | After change |
| --- | --- | --- | --- |
| Settings incl. API key/provider/model etc. | `AppConfig` immutable value + `PersistedConfig` | `…/Application Support/Echo/config.json` | `…/Application Support/Erlo/config.json`; copied; schema unchanged |
| Config lock | `withConfigLock` | `…/Echo/.config.json.lock` | `…/Erlo/.config.json.lock`; recreated; not migrated |
| History | `TranscriptionHistoryStore` actor | `…/Echo/transcription-history.json` | `…/Erlo/transcription-history.json`; copied; schema unchanged |
| Connection receipt | `ConnectionReceiptStore` | `…/Echo/connection-receipt.json` | `…/Erlo/connection-receipt.json`; copied |
| Diagnostics log | `ErloLogger` | `~/logs/echo_diagnostics.log` | `~/logs/erlo_diagnostics.log`; copied if missing |
| Login preference | `AppConfig.launch_at_login` + `LoginPolicy` | config file | preserved via migrated config |
| Login registration | `SMAppService.mainApp` / legacy LaunchAgent | system + `…/LaunchAgents/com.echo.app.plist` | verified previous-name agent unloaded + original plist backed up and retargeted to Erlo by installer (or retired app-side when its target still verifies); current-name/native item observed/adopted, never duplicated |
| TCC grants | macOS (outside app) | system TCC DB | unchanged via retained bundle id + signing identity |
| ADC | `VertexTokenProvider` reading user-global file | `~/.config/gcloud/application_default_credentials.json` | unchanged |
| Installed app | operator/install script | `~/Applications/Echo.app` (or `/Applications/Echo.app`) | backup + `Erlo.app` |
| Shell env | `ShellEnvSeed` | user shell profiles + launch env | read-only; unchanged |
| History/preview transient state | `AppState`/`HistoryProjection` | memory | unchanged |

---

## 5. User/system flows

| ID | Flow | Required steps / outcome |
| --- | --- | --- |
| F-001 | **Upgrade first launch (legacy data → Erlo)** | Install Erlo (F-006; the post-install state already includes a retargeted Erlo login agent if one existed). On first launch, run the transactional required-file migration (R-009–R-011) before state load: stage and publish the needed config/history/receipt copies together, then copy the log best-effort; leave legacy intact. Then `TranscriptionHistoryStore.load()` shows the same entries; `prepareConfiguration` shows the same saved settings (no env seed, because the config exists); restore receipt; refresh; monitor starts. |
| F-002 | **Fresh install** | No legacy files. Migration no-ops and creates nothing. Existing Setup flow (empty config, shell seeding if present) is unchanged; History empty; live transcription off by default. |
| F-003 | **Both new and legacy state exist** | Migration sees destination exists for each file → skip it; new wins; legacy retained. No merge and no overwrite. |
| F-004 | **Migration failure (transactional)** | Any required staged copy fails: all staged temps are discarded, no required destination from that attempt is published, pre-existing destinations and legacy are untouched; visible error names the paths; startup is halted; next launch retries the complete attempt. A log copy (attempted only after successful publish) failure logs and continues. |
| F-005 | **Login preference after rename** | The installer first captures/unloads a verified previous-name Echo agent (original plist backed up under `…/Erlo/Legacy/`), then after install retargets the same-path/label agent to Erlo (or app-side retires it when its Echo.app target still verifies); an enabled agent stays enabled, disabled stays disabled. Config supplies `launch_at_login`; a current-name legacy/native SMAppService item is observed/adopted without duplicate; foreign agents conflict as before. |
| F-006 | **Installer / app-bundle upgrade** | `install_app.sh` builds release; in strict order (R-014/R-016) captures/unloads a verified previous-name login agent and backs up its original plist, backs up verified `~/Applications/Echo.app` to a timestamped sibling, installs `Erlo.app` and its Info.plist, signs with the same identity when available, optionally writes env config only if no config at either path, then writes/loads the retained-path/label agent targeting Erlo (enabled state preserved; foreign plist skipped with printed conflict). Old data untouched; rollback available. |
| F-007 | **Release packaging** | `package_release.sh` → `dist/Erlo-<version>.dmg` + `dist/Erlo.app` with Erlo Info.plist/Services/volume; verify; prints Erlo instructions. No Echo artifact written. |
| F-008 | **Services / speech** | Select text → Services ▸ `Speak with Erlo` → `speakSelection:` unchanged → existing Speech pipeline; HUD shows `Speak with Erlo`/`Erlo`; error copy says Erlo. |
| F-009 | **Repository rename (owner-manual)** | Owner renames GitHub repo to `erlo`, sets an Erlo description, confirms old URLs redirect and docs use the new URL; operator updates local `origin`. No local command can do the GitHub rename. |
| F-010 | **Rollback / roll-forward** | Quit Erlo; restore the backed-up `Echo.app` (or reinstall the old release), restore any LoginAgent backup if needed, launch Echo; old data/log are unchanged at legacy paths. Changes made only in Erlo after migration are not copied back. Roll forward again by installing Erlo and re-running migration (existing destinations win). |
| F-011 | **Pre-v1.0.0 acceptance lane** | Implement/test per §10; run manual checklist §11; create `LICENSE` (MIT, Rohan Awhad — DEC-088) and `docs/name-conflict-check.md` (RES-030 screen accepted by DEC-089, labelled preliminary and not legal clearance); only then tag/release v1.0.0 (R-027). |

---

## 6. API / interface sketch (non-normative)

```swift
/// SD-005: the only product-source home for legacy-name literals.
enum LegacyIdentity {
    static let bundleIdentifier = "com.echo.app"
    static let legacySupportDirectoryName = "Echo"
    static let supportDirectoryName = "Erlo"
    static let legacyLogFileName = "echo_diagnostics.log"
    static let logFileName = "erlo_diagnostics.log"
    static let legacyAppNames = ["Echo.app", "Echo"]
    static let legacyLaunchAgentLabel = "com.echo.app"
    static let oldRepositorySlug = "RohanAwhad/superwhisper-clone"
    static let repositorySlug = "RohanAwhad/erlo"
}

struct MigrationPaths: Equatable, Sendable {
    let legacySupportDirectory: URL   // ~/Library/Application Support/Echo
    let supportDirectory: URL         // ~/Library/Application Support/Erlo
    let legacyLogFile: URL            // ~/logs/echo_diagnostics.log
    let logFile: URL                  // ~/logs/erlo_diagnostics.log
    static var live: MigrationPaths { get }
}

enum MigrationFile: String, CaseIterable, Sendable {
    case config = "config.json"
    case history = "transcription-history.json"
    case receipt = "connection-receipt.json"
}

enum MigrationOutcome: Equatable, Sendable {
    case copied(file: String, byteCount: Int)
    case destinationExists(file: String)
    case noLegacy(file: String)
    case failed(file: String, reason: String)
}

struct MigrationReport: Equatable, Sendable {
    let outcomes: [MigrationOutcome]
    var hasBlockingFailure: Bool { /* any failed config/history/receipt */ }
}

enum LegacyDataMigration {
    /// Pure local file copy; idempotent; never throws across the UI boundary.
    @discardableResult
    static func runIfNeeded(paths: MigrationPaths = .live) -> MigrationReport
}
```

This sketch fixes the shape needed for deterministic tests (injected paths; typed outcomes). Exact symbol names
are SD-017; the observable contract is R-009–R-011.

---

## 7. Assumptions (`ASM-*`) and agent decision log (`SD-*`)

### 7.1 Assumptions (soft; not requirements)

| ID | Assumption | Consequence if false |
| --- | --- | --- |
| ASM-001 | macOS TCC keys an app's grants on its bundle identifier + code-signing requirement; keeping `com.echo.app` and the same signing identity/team preserves Microphone, Accessibility/PostEvent and Input Monitoring grants across the rename. | If grants do not survive, both "permissions survive" (DEC-087) and "no Echo branding" cannot be met together; escalate to the human. No TCC database manipulation is attempted. |
| ASM-002 | Only Echo-era paths are the current migration source in scope; the older pre-Echo `SuperWhisper`-era paths (the earlier rename had no migration) have no live user data to preserve. | Add a read-only copy path for those old paths as a separate approved change; current R-009 paths are insufficient. |
| ASM-003 | The iOS scaffold has no public release or current users (devlog: personal sideloading only), so its id/group/scheme rename needs no data migration. | If an iOS build/testflight exists, keep the old iOS ids or add an iOS migration; R-008 would need review. |
| ASM-004 | There is no auto-updater; users update by running the installer or the runbook (new `.app`). | If an updater later replaces the bundle in place, the app-backup/ordering contract (R-016) must be revisited. |
| ASM-005 | GitHub-managed old-repo redirect exists after a rename and continues while the old slug is not reused. | If the redirect is unavailable, no local action can restore it; record and ask the owner (R-022, MV-013). |
| ASM-006 | A signing identity in the same team (`X4S29CEYYG`, Apple Development) is available for the release/install; ad-hoc signing would change cdhash and could break TCC continuity. | If only ad-hoc is available, existing permissions cannot be guaranteed; escalate/record rather than claim R-015 passes. |
| ASM-007 | The local filesystem is the only migration boundary; TCC/system login state cannot be edited by the app (only observed/SMAppService/launchctl operations already used). | A platform change would need a new mechanism and spec change. |
| ASM-008 | `xcodegen` is installed (verified: `/opt/homebrew/bin/xcodegen`) so the iOS project can be regenerated for the static naming check; no iOS device/simulator build is required by a gate. | Run the static grep/manual check instead; do not claim an iOS build gate. |
| ASM-009 | The writer's reading of "metadata" at drafting (`gh repo view`, read-only) is current: repo name, description and visibility as quoted in §3.1; the owner is the only one who can change them. | Re-read before the manual rename; the manual step still applies. |
| ASM-010 | The `~/Library/Application Support/Echo/` directory in the real user home may contain private data (config/history). Tests MUST never read it; all migration tests use temp fixtures. | A test that reads real user data is invalid and must be fixed. |

### 7.2 Agent decisions (reversible; not human requirements)

| ID | Decision | Rationale / consequence | Affects |
| --- | --- | --- | --- |
| SD-001 | **Retain `com.echo.app` and the same signing identity** as a documented compatibility identifier rather than changing the bundle id to `com.erlo.app`. | Only this preserves TCC grants (DEC-087); the issue explicitly permits documented retained legacy artifacts. A bundle id change is a separate future migration needing re-consent. | R-004, R-014, R-015, R-030 |
| SD-002 | **Repo slug `erlo`; description `Erlo — a hold-to-talk macOS dictation app.`** (case-insensitive GitHub slug; owner performs the rename). | Direct consequence of the chosen name (DEC-086) and issue #3's "description no longer references superwhisper"; wording is replaceable. | R-022, R-019 |
| SD-003 | **Directory names `Sources/erlo/`, `Tests/ErloTests/`**; Swift identifier replacement is mechanical; `ErloLogger` etc. | Matches current lowercase source-dir convention and target `ErloTests`; keeps package target name = module name. | R-002 |
| SD-004 | **Copy-forward transactional required set (stage all → publish all), never move/delete; log copied best-effort after publish; lock not copied; migration done by the app (not the installer).** | Reversible; preserves old data; no partial required destination on copy failure. Installer only avoids clobbering (R-028). | R-009–R-012, R-016, R-028 |
| SD-005 | **`LegacyIdentity.swift` is the single product-source home for old-name literals**; migration code/tests reference constants, docs use marked legacy regions. | Makes the R-030/QA audits mechanical and prevents accidental old branding in new copy. | R-002, R-019, R-030 |
| SD-006 | **Doc/script legacy regions are delimited** with `<!-- legacy-identifiers:start -->`…`<!-- legacy-identifiers:end -->` (Markdown) or `# legacy-identifiers:start`…`# legacy-identifiers:end` (shell); `BrandingAuditTests` strips them before scanning. | Keeps upgrade documentation truthful without allowing old branding to leak into current prose. | R-019, R-020, R-030 |
| SD-007 | **Login-agent migration / installer ownership**: the installer captures a verified previous-name agent (unload, original plist backed up to `~/Library/Application Support/Erlo/Legacy/`) before moving Echo.app or writing any agent, then after install retargets the same-path/label agent to Erlo (enabled stays enabled, disabled stays disabled); app-side handles a still-verifiable target when the installer did not run; foreign plists untouched (the flag skips the overwrite with printed conflict). | Preserves login-at-start state across the install order; reversible (backup); leaves foreign agents alone. | R-014, R-016, F-005, F-006 |
| SD-008 | **Migration failure is fatal for that launch**: required config/history/receipt copies are one staged transaction; on any failure all staged temps are discarded, no required destination from the attempt is published (pre-existing destinations and legacy untouched), visible error, retry the whole attempt next launch; the log copy is attempted only after successful publish and is non-blocking. | Avoids silently replacing legacy data with empty state; no partial required state; simplest safe failure. | R-011, F-004 |
| SD-009 | **Historical records stay verbatim**; live docs only are rewritten. | Rewriting dated specs/evidence would falsify history and break provenance; issue allows documented legacy artifacts (R-030). | R-020, R-021 |
| SD-010 | **`docs/name-conflict-check.md`** is the record location (dated, with sources, RES-030 findings and the DEC-089 acceptance so marked preliminary/not legal clearance), and README/SETUP link to it. | Satisfies "recorded before v1.0.0" objectively without turning this spec into the record. | R-023 |
| SD-011 | **Env vars renamed to `ERLO_*`; no fallback for old `ECHO_*`** (except the legacy-literal file). | Old env names are contributor-visible branding; these are dev/release knobs, not user data. | R-007 |
| SD-012 | **Release version is operator-selected; this intent does not require a bump.** | No version decision exists in authority; the only requirement is "before v1.0.0" (R-027). | R-026, R-027 |
| SD-013 | **iOS renamed in place, no migration** (ASM-003). | No released iOS users; removes residual branding from contributor-visible files. | R-008 |
| SD-014 | **Installer moves a verified legacy `~/Applications/Echo.app` to `~/Applications/Echo.app.legacy-<timestamp>`** (and the runbook does the same for `/Applications`) before installing Erlo. | Avoids two active apps with the same retained bundle id while preserving a restorable old app; never destructive. | R-016, F-006 |
| SD-015 | **`install_app.sh` skips its env config write when either new or legacy config exists** and says settings are preserved. | Required for R-028/upgrade safety; overrides the old "installer replaces config" behaviour only in that case. | R-028, R-012 |
| SD-016 | **`docs/name-conflict-check.md` contains the RES-030 preliminary screen and records the owner's DEC-089 acceptance; the page is explicitly labelled preliminary and not legal clearance.** | Implements DEC-089; avoids overstating a preliminary screen as a legal conclusion. | R-023 |
| SD-017 | **Migration is a small new `LegacyDataMigration` module invoked before app state wiring** (exact type/function names may vary); report is typed and injectable for tests. | Keeps path I/O in one testable boundary and makes the ordering explicit (R-010). | R-009–R-011, T-002–T-005 |
| SD-018 | **No `ECHO_TEST_ROOT` compatibility; tests only use `ERLO_TEST_ROOT`.** | Test/CI convenience; no product data. | R-007, R-029 |

### 7.3 Assumption-dependency notes

- If ASM-001 or ASM-006 is false, R-015 cannot be satisfied as written; do not hide it — record the failed manual
  check and escalate.
- If ASM-002 is false, R-009 needs an additional legacy source; if ASM-003 is false, R-008 needs a migration
  decision. Neither changes the rename title/paths for current users.
- If ASM-005 is false (redirect absent/reused slug), old links cannot be guaranteed; manual checklist flags it.

---

## 8. Escalations

### Resolved in revision 2

- **E-001 — license identity and copyright holder — RESOLVED by H72/DEC-088.** The license is the MIT License
  with copyright holder **Rohan Awhad**, in an explicit root `LICENSE` file (R-024; G-12). No open question
  remains.
- **E-002 — name-conflict acceptance — RESOLVED by H73/DEC-089.** The owner accepted the preliminary ERLO
  conflict screen in RES-030 as the recorded issue #3 name-conflict check, to be recorded in
  `docs/name-conflict-check.md` explicitly labelled preliminary and not legal clearance (R-023; G-12). No
  further clearance or signature gate is imposed by this intent.

### E-003 — GitHub rename and redirects are outside the local repository (manual owner step; not a design question)

The actual GitHub repo rename, description update and redirect verification cannot be performed by local repo
changes. The spec records the exact owner-manual steps and the redirect caveat (ASM-005); no escalation answer is
needed beyond the owner doing them. Listed here so no local gate claims to have verified them.

No other conflicts or missing requirements were found. (The bundle-id vs. "no Echo branding" tension is resolved
by the documented retained-legacy allowance SD-001/R-030 and issue text; if the owner rejects SD-001, that is a
new human direction and permissions would need re-consent.)

---

## 9. Use cases (`UC-*`)

| ID | Use case | Expected outcome | Covers |
| --- | --- | --- | --- |
| UC-001 | Fresh Mac, no legacy data; install Erlo via installer or runbook. | Erlo installs; Setup/permission copy says Erlo; History empty; live toggle off; no old files created by migration; dictation works. | R-001–R-007, R-015, R-017, R-021; F-002/F-006 |
| UC-002 | Echo user with config+API key, history, receipt, log, saved login pref, granted permissions upgrades. | First Erlo launch copies all four state files byte-exact; same settings/providers show; same History; receipt restored if fingerprint matches; login pref preserved; TCC grants still on; dictation behaves identically. | R-009–R-017, R-030; F-001/F-005/F-006 |
| UC-003 | Echo user with only a config (no history/receipt/log). | Config copied; other files absent; no spurious files created; setup behaves normally. | R-009–R-012; F-001 |
| UC-004 | Both `…/Echo/config.json` and `…/Erlo/config.json` exist (e.g. after rollback + re-upgrade). | New config wins; legacy untouched; no merge/overwrite. | R-009–R-010; F-003 |
| UC-005 | Legacy history is unreadable JSON. | Byte copy still succeeds; Erlo shows the existing unreadable-history banner and never overwrites; Clear disabled; recovery guidance names the new path. | R-013, R-017; F-001 |
| UC-006 | Legacy config is unreadable. | Copied byte-exact; save cannot replace it (existing `.invalidExistingConfig` behaviour); setup shows the existing error; legacy retained. | R-012, R-017; F-001 |
| UC-007 | Copy fails for a required file (disk full/permission/destination directory), including after another required file was staged. | All staged temps are discarded; no required destination from that attempt is published; pre-existing destinations and legacy intact; visible error names paths; relaunch retries the complete attempt; log-copy failure (after successful publish) alone does not block. | R-011; F-004 |
| UC-008 | Echo user had a verified legacy `com.echo.app.plist` LaunchAgent enabled and runs `install_app.sh` (with or without `--launch-at-login`). | Installer unloads it and backs up the original plist under Erlo/Legacy before moving Echo.app; after installing Erlo, the same-path/label agent targets `~/Applications/Erlo.app` and loads; after first launch the login policy adopts the verified current-name agent; next login launches Erlo (not Echo); saved preference stays true; foreign plist untouched. | R-014, R-016; F-005/F-006 |
| UC-009 | Rebuild/upgrade after rename with existing TCC grants. | Microphone, Accessibility/PostEvent, Input Monitoring remain granted; no re-grant or `tccutil`; prompts list Erlo. | R-004, R-015; F-001 |
| UC-010 | User invokes Services ▸ Speak with Erlo on selected text. | Speech pipeline runs; HUD says Speak with Erlo; errors say Erlo; no Echo item in NSServices defaults. | R-005; F-008 |
| UC-011 | Dictation regression: long hold, short hold, combo cancel, missing config, empty transcript, insertion failure, live off/on, retries, History Clear/Copy, Quit. | All existing behaviours unchanged (live default off/final-only; HUD; retries; History; insertion; clipboard-free; cleanup). | R-017, R-018, R-029; F-001–F-002 |
| UC-012 | Release operator runs the packager and inspects artifacts. | `dist/Erlo-<v>.dmg` with volume `Erlo <v>`; `Erlo.app` Info.plist/Services say Erlo; executable Erlo; signature verifies; no Echo artifact created. | R-003, R-005, R-026; F-007 |
| UC-013 | Owner renames the GitHub repo and updates description. | New URL `…/erlo`; docs point only there; old URL redirects (while slug not reused); clone/gh access works; manual step recorded. | R-022; F-009 |
| UC-014 | User wants to go back after trying Erlo. | Old app backup restored/reinstalled; old config/history/log still intact; Echo launches; Erlo-only changes not reflected back; documented. | R-009, R-016; F-010 |
| UC-015 | Owner records MIT license and accepted preliminary conflict screen before v1.0.0. | `LICENSE` contains MIT text + Rohan Awhad; README License + not-affiliated text; `docs/name-conflict-check.md` records the RES-030 findings and DEC-089 acceptance, explicitly preliminary and not legal clearance; all before any v1.0.0 tag. | R-023–R-025, R-027; F-011 |
| UC-016 | iOS scaffold naming check. | `xcodegen generate` succeeds with Erlo ids; no legacy tokens remain under `ios/`; no behavior/migration change. | R-008; ASM-003 |
| UC-017 | Installer runs with `OPENAI_API_KEY` while a legacy config exists. | No new config is written; old config untouched; installer reports settings preserved; first Erlo launch migrates it. | R-028; F-006 |
| UC-018 | User installs from a DMG manually over `/Applications/Echo.app` following the runbook. | Runbook order: back up/unload a verified previous-name agent before moving the verified old app to timestamped backup; `Erlo.app` installed; same-path/label agent retargeted if a previous agent existed; old data intact; rollback possible. | R-016, R-019; F-006/F-010 |
| UC-019 | Post-install state from R-016: `Echo.app` is already at `Echo.app.legacy-<ts>` and the active plist already targets Erlo (or the old agent was retired). | First Erlo launch does not need the moved Echo.app; the verified current-name Erlo agent is adopted/adjusted to the migrated preference; app-side previous-name retirement is used only when its Echo target still exists; no duplicate login item. | R-014; F-005 |

---

## 10. Automated test plan

### 10.1 Harness rules

All tests are offline XCTest in the renamed `Tests/ErloTests` target (or a renamed file inside it). Follow the
existing `OfflineTestCase`, `TestPaths.makeDirectory()` and `Bundle.module` conventions; use temp directories
derived from the run-owned `logs/...` tree, never the real home. Never read the real
`~/Library/Application Support/Echo`, real ADC, shell profiles, TCC, microphone, clipboard, login items or provider
endpoints. Do not print secrets/transcript text. Tests must pass without any real permission or network.
`ERLO_TEST_ROOT`, when used, is an absolute run-owned descendant of this checkout's `logs/`.

The existing `PasteboardInvariantTests` source audit remains mandatory; update only its hard-coded
`Sources/superwhisper` / `Tests/EchoTests` path constants to the new names (and its expectations that the files
still exist) without weakening any allowed-site/count assertion.

### 10.2 Test matrix (`T-*`)

| ID | Test (file · expected cases) | What it asserts | Covers R / F / UC |
| --- | --- | --- | --- |
| T-001 | `RenameMigrationTests` · `testDefaultPathsUseErloNames` (new) | `AppConfig.configFileURL`, `TranscriptionHistoryStore.defaultFileURL`, `ErloLogger.logFileURL`, receipt-derived URL, and `.lock` are the exact new paths; no code default uses legacy paths. | R-007; F-001; UC-002 |
| T-002 | `RenameMigrationTests` · `testCopiesConfigHistoryReceiptAndLogWhenDestinationMissing` | Byte-exact copies of all four legacy sources; source permissions preserved (config 600); source files unchanged; new dir 0700; no lock copied. | R-009, R-012, R-013; F-001; UC-002/UC-003 |
| T-003 | `RenameMigrationTests` · `testExistingDestinationWinsWithoutMergeOrOverwrite`; `testSecondRunIsNoOp` | Existing new files are never overwritten/merged; repeated migration copies nothing and creates nothing. | R-009, R-010; F-003; UC-004 |
| T-004 | `RenameMigrationTests` · `testFreshInstallCreatesNothing` | With neither legacy nor destination, migration creates no files/dirs. | R-010; F-002; UC-001 |
| T-005 | `RenameMigrationTests` · `testRequiredCopyFailureRollsBackStagedTransaction`; `testFailureThenRetryPublishesAllRequired`; `testLogCopyFailureIsNonBlocking` | Stage config then fail history (and vice versa): all staged temps removed, no required destination published, pre-existing destinations and legacy intact, report failed/blocking; after fixing, next launch publishes all; log copy is attempted only after successful publish and its failure does not block. | R-011; F-004; UC-007 |
| T-006 | `RenameMigrationTests` · `testUnreadableLegacyHistoryIsCopiedAndReportedUnreadable`; `testUnreadableLegacyConfigIsNotReplaced` | Corrupt legacy JSON is copied byte-exact; reader shows unreadable; no overwrite/deletion; saves preserve `.invalidExistingConfig`. | R-012, R-013; F-001; UC-005/UC-006 |
| T-007 | `RenameMigrationTests` · `testAllConfigFieldsSurviveCopy` | A fixture containing all nine `PersistedConfig` keys (provider/key/models/endpoint/gemini/login/live) is byte-identical and decodes to the same `AppConfig`; keys unchanged; no secret logged. | R-012; F-001; UC-002 |
| T-008 | `TranscriptionHistoryStoreTests` (existing, renamed target) · existing clear/cap/unreadable/copy tests | History v1 semantics and unreadable protection remain unchanged after the path change. | R-013, R-017; UC-005/UC-011 |
| T-009 | `LoginIdentityMigrationTests` (new; extend existing LaunchAtLogin fakes) | App-side: verified previous-name agent unloaded + original plist byte-backed-up (not deleted) while its Echo target still verifies; enabled state carried; disabled stays off; foreign untouched; native-enabled not duplicated; failed observation reports error. Post-install variant starts with Echo.app already at `Echo.app.legacy-<ts>` and the plist retargeted to Erlo: the current-name Erlo agent is verified/adopted, and no previous-name verification of the moved bundle is attempted. | R-014; F-005; UC-008/UC-019 |
| T-010 | Updated copy tests: `MainPageViewTests`, `PermissionGuidanceTests`, `AppBehaviorTests`, `DictationFeedbackTests`, `LiveTranscriptionHudTests`, `SpeechPlaybackTests`, `SpeechServiceTests`, `History…` tests, plus `ErloMainMenuTests` | All user-facing strings/expectations now say Erlo; no `Echo` expectation remains; Services/menu/Speech/HUD copy is Erlo; missing `Speak with Echo` default. | R-001, R-005, R-006, R-017; UC-010/UC-011 |
| T-011 | `BrandingAuditTests` (new; source/doc audit like `PasteboardInvariantTests`) | After stripping explicitly marked legacy regions: product sources/`Package.swift`/scripts/ios/live docs/`.gitignore` contain no old brand token; all remaining old tokens are only in `LegacyIdentity.swift` (or the marked legacy regions/ignored historical set); scan excludes `.hai`, `docs/evidence`, dated specs, `docs/ui-drafts`, `docs/RESEARCH_*`, `devlogs.md` old entries. | R-001, R-002, R-019, R-020, R-030 |
| T-012 | `RenameIdentityTests` (new; static text reads) | `Package.swift` declares `Erlo`/`ErloTests` and the new source paths; both scripts contain `APP_NAME=Erlo`, the new Info.plist strings (`Speak with Erlo`, `NSPortName=Erlo`, Erlo microphone description), `ERLO_VERSION`/`ERLO_BUILD`/`ERLO_SIGNING_IDENTITY`, and no `Speak with Echo`; installer's config guard and legacy-app backup logic exist. | R-002, R-003, R-005, R-026, R-028; UC-012/UC-017 |
| T-013 | Full existing/renamed XCTest suite (`swift test`) | All pre-existing behavior contracts remain green (no test deleted/skipped/weakened): dictation, live preview default off, retries/timeouts, HUD, History, permissions copy, login, Store reducer, clipboard invariant audit. | R-017–R-019, R-029; UC-011 |
| T-014 | Release/installer static checks (or `RenameIdentityTests`) | `scripts/package_release.sh` and `install_app.sh` use Erlo names, both scripts' NSServices and `CFBundleShortVersionString`/`CFBundleVersion` stay aligned, `dist/Echo-*` is not written, volume/DMG naming is Erlo, and the version/build env names are `ERLO_*`. | R-003, R-005, R-026; F-007; UC-012 |
| T-015 | iOS static check / `xcodegen generate` | All `ios/` old tokens gone; `ios/project.yml` names/ids/group/scheme are Erlo; generation succeeds; no behavior change required. | R-008; UC-016 |
| T-016 | `RenameDocsTests` or `BrandingAuditTests` doc cases | Live docs link to `https://github.com/RohanAwhad/erlo` only (old URL only in a marked legacy region), mention the upgrade/rollback and retained legacy identifiers; README has License/independence; `docs/name-conflict-check.md` headings exist; `LICENSE` non-empty. | R-019, R-022–R-025, R-030; UC-013/UC-015 |
| T-017 | Installer login-agent staged test (`InstallerLoginAgentTests` or the staged-HOME command in G-15) | With a verified `~/Applications/Echo.app` and a verified previous-name `com.echo.app.plist`: `install_app.sh` (with and without `--launch-at-login`) first unloads + backs up the original plist to `…/Erlo/Legacy/com.echo.app.plist.<ts>`, then moves Echo.app to `…/Echo.app.legacy-<ts>`, installs `Erlo.app`, and writes/loads the same-path/label agent targeting `…/Erlo.app`; a foreign plist is never overwritten (flag prints the conflict, app remains installed); no unbacked-up overwrite occurs. | R-014, R-016; F-005/F-006; UC-008/UC-018 |

**How to run (all from `worktree_root`):**

```sh
swift test
swift test --filter 'ErloTests.RenameMigrationTests'
swift test --filter 'ErloTests.BrandingAuditTests'
swift test --filter 'ErloTests.LoginIdentityMigrationTests'
```

Filtered runs must actually execute ≥ 1 test (as AGENTS.md already requires). `swift test list` must list
`ErloTests.*` and no `EchoTests.*`.

### 10.3 Required new/updated test content (objective assertions)

- **T-002/T-003** construct an isolated tree with the exact legacy dirs/files and call the migration entry point
  with injected `MigrationPaths`; assert SHA-256/byte equality, file modes (`stat -f %Lp` equivalent), source
  inode/content unchanged and destination existence semantics. Use fixture strings, never real secrets.
- **T-005** makes the destination path un-writable or a directory (or injects a failing copy boundary) after one
  required file has already been staged; assert all staged temp files are gone, the staged earlier destination
  was not published (no required destination from the attempt remains), pre-existing destinations and legacy
  bytes are unchanged, report `failed`, and blocking classification applies to config/history/receipt. Fix the
  failure and rerun migration: the next launch publishes all required files. Assert log failure is non-blocking
  and is attempted only after a successful required publish.
- **T-009** uses the existing injected `LoginAdapterDependencies` fakes and temp plist path/data; asserts no real
  `launchctl`; verifies backup path contents and "unload called before backup", foreign-file untouched. It also
  starts from the R-016 post-install state (Echo.app already moved to `Echo.app.legacy-<ts>`, plist retargeted to
  Erlo) and verifies the current-name agent is adopted without needing the moved app to verify.
- **T-017** is the staged-HOME installer behavioural test for R1-SB-01: verify the verified previous-name plist
  is backed up before any move/write, Echo.app lands at its backup, the new active plist points at Erlo.app, and
  a foreign plist is left byte-identical with no overwrite. (G-15 gives the exact staged command.)
- **T-011** must implement the SD-006 marker strip and the documented exclusion list; it fails if a new old-name
  token appears in a scanned file outside allowed markers/`LegacyIdentity.swift`. It also asserts the excluded
  historical files still exist unchanged (so historical records are not silently edited).
- **T-016** checks all live-doc repository URLs are the new URL (except inside marked legacy regions) and that
  README contains the independence sentence and a License heading.

### 10.4 R → T coverage check

| R | Tests |
| --- | --- |
| R-001 | T-010, T-011, T-012 |
| R-002 | T-011, T-012, T-013 |
| R-003 | T-012, T-014, §12 G-10 |
| R-004 | T-001, T-009, §12 G-10 (bundle id); MV-004 |
| R-005 | T-010, T-012, T-014 |
| R-006 | T-010, T-011 |
| R-007 | T-001, T-011, T-012, T-014 |
| R-008 | T-015 |
| R-009 | T-002, T-003, T-006 |
| R-010 | T-003, T-004, T-001 |
| R-011 | T-005 |
| R-012 | T-002, T-006, T-007 |
| R-013 | T-002, T-006, T-008 |
| R-014 | T-009, T-017 |
| R-015 | T-010 (prompt copy), MV-004 (real TCC) |
| R-016 | T-012, T-017, MV-010, MV-011 |
| R-017 | T-008, T-010, T-013 |
| R-018 | T-013 (scope review) |
| R-019 | T-011, T-016 |
| R-020 | T-011 (unchanged historical set), T-016 |
| R-021 | T-011, T-016, MV-012 |
| R-022 | T-016, MV-013 (manual redirect) |
| R-023 | T-016, MV-015 |
| R-024 | T-016 (LICENSE), MV-015 |
| R-025 | T-016 |
| R-026 | T-012, T-014, §12 G-09 |
| R-027 | §12 G-13 (pre-v1.0.0) |
| R-028 | T-012, T-014, §12 G-11 |
| R-029 | T-013, T-011 |
| R-030 | T-011, T-016 |

---

## 11. Manual verification checklist (`MV-*`)

Run only with the required explicit human authorization for live installs, TCC/microphone/login changes and
provider calls (AGENTS.md). Do not print secrets or transcripts into evidence; record pass/fail and paths, not
contents. Each check states its objective result.

| ID | Check | Steps (summary) | Expected result |
| --- | --- | --- | --- |
| MV-001 | **Pre-upgrade snapshot** | On a test Mac with Echo 0.6.0 user data: quit Echo; record paths, file modes and SHA-256 of legacy config/history/receipt/log; record TCC switches for Echo; record login switch. Do not print the config contents. | Baseline captured (private file hashes/paths only). |
| MV-002 | **Install Erlo upgrade** | Run installer with the same signing identity (or follow the manual runbook); confirm any old app moved to its backup and legacy data unchanged; launch Erlo. | `~/Applications/Erlo.app` exists; old app backup exists; legacy data hashes/modes unchanged; Erlo launches. |
| MV-003 | **Settings & credentials survive** | In Erlo's Setup window compare provider/model/project/location and that the API key field is populated (do not reveal it); observe the prior receipt state; verify Vertex Test uses the same ADC file without re-entry. | Same saved settings; no re-entry; receipt restored when its fingerprint matches; ADC path unchanged. |
| MV-004 | **Permissions survive** | Without resetting anything, check System Settings → Privacy & Security for Microphone, Accessibility, Input Monitoring: Erlo appears and is on, existing grants apply; perform an output test and a dictation insertion. | Grants remain on; no re-grant; prompts/copy say Erlo. |
| MV-005 | **History survives** | Open History; compare count/newest entries to baseline; Clear on a copy (or use a scratch profile), verify unreadable banner if fixture; confirm new history path in banner. | Same entries; Clear/unreadable semantics unchanged. |
| MV-006 | **Login preference / legacy agent** | With a verified old `com.echo.app.plist` present, run `install_app.sh --launch-at-login` (and a second pass without the flag on a fresh copy); inspect Login Items/launchctl and the backup file; launch Erlo, test next login (or log out/in when authorized), then toggle Off/On in Erlo. | Original plist backed up under `…/Erlo/Legacy/` before any move; Echo.app at its backup; active agent targets Erlo; on next login Erlo (not Echo) launches; switch reflects the saved preference; a foreign plist was untouched. |
| MV-007 | **Dictation behavior spot checks** | Hold right Option and release (insert at cursor); short hold (<0.15 s) discards; combo cancels; switch live preview off and confirm no preview requests; turn it on and confirm HUD preview then final replaces; force an error if possible and confirm retry/HUD; check History and Quit cleanup. | All unchanged; default off; final-only insertion; no clipboard side effects. |
| MV-008 | **Fresh-install smoke** | In a clean macOS user account, install Erlo; check Setup copy/permission prompts; complete/look at empty states; confirm no legacy files are needed. | Erlo-only naming from first run; no old files; empty History; live off by default. |
| MV-009 | **Services / speech** | After installed, select text → Services → `Speak with Erlo`; verify the speech HUD and playback work via existing Gemini path. | `Speak with Erlo` item present; HUD says Erlo; no Echo menu item. |
| MV-010 | **Rollback** | Quit Erlo; restore `Echo.app` backup (and LoginAgent backup if desired); launch Echo; inspect data/settings. | Echo launches with the old data intact (pre-migration state). Document that Erlo-only changes are not copied back. |
| MV-011 | **Manual `/Applications` upgrade path** | Follow the updated INSTALL runbook from a previous `/Applications/Echo.app` install (including its agent ordering: back up/unload a verified previous-name agent before moving the old app); verify backup move and install; check Gatekeeper/quarantine steps. | Backup exists; original agent backed up; active agent targets Erlo if one existed; no active duplicate bundle; instructions name Erlo. |
| MV-012 | **Release artifact inspection** | After `package_release.sh` produces a gate DMG, mount it, inspect volume name, app name/Info.plist, Services menu if installed, signature; open README/release notes. | Volume/DMG/app/Info.plist/README all say Erlo; no Echo artifact or branding outside documented legacy artifacts. |
| MV-013 | **GitHub rename & old links** | Owner runs repository rename + description update; then verify `https://github.com/RohanAwhad/superwhisper-clone` redirects to `…/erlo`, issue links still work, docs URLs are new. Update local `git remote -v`. | Old links redirect (while old slug unused); new URL works; description is Erlo-only; docs links new. |
| MV-014 | **Cross-machine upgrade** | Repeat MV-001..MV-006 on a second user account/build signature path if available. | Same pass results (proves not a one-off). |
| MV-015 | **Pre-v1.0.0 records** | Confirm `LICENSE` is the MIT License text with copyright holder Rohan Awhad (DEC-088); README License + independence; `docs/name-conflict-check.md` has the RES-030 findings and DEC-089 acceptance labelled preliminary/not legal clearance; confirm no v1.0.0 tag/release exists before these. | All present as DEC-088/DEC-089 require before any v1.0.0 tag; no secrets in the record. |
| MV-016 | **iOS scaffold** | Run `cd ios && xcodegen generate`; inspect generated project/Info.plist names and grep for old ids (no device build required). | Generation succeeds; Erlo ids/names/scheme; no old branding. |

---

## 12. Done gates

All gates are run from `worktree_root` with the absolute path above. A gate is mandatory unless marked
`MANUAL`. A failed gate blocks handoff/release; do not suppress, skip or weaken a gate.

### 12.1 Ordered gates and exact commands

**G-01 — Scope/authority.** `git diff --quiet -- .hai/state.yaml` (exit 0) and the implementation does not edit
`.hai/**`. `git status --porcelain` contains only the implementation files/spec/devlogs changes expected by this
intent (no secrets, no new spec file, no `.build`/`logs`/`dist` tracked). Command:

```sh
test "$(git rev-parse --abbrev-ref HEAD)" = "hai/INT-024-rename-to-erlo"
git diff --quiet -- .hai/state.yaml
test -f docs/rename-to-erlo-spec.md
```

**G-02 — Build.** `swift build` exits 0; no new warnings that fail the build. Run:

```sh
swift build
```

**G-03 — Full test suite.** `swift test` exits 0; every test executes (no skipped/disabled tests); there is no
`EchoTests.*` in the list and there is at least one `ErloTests.*`. Capture the log in the run-owned logs tree.

```sh
swift test
swift test list | grep -q 'ErloTests\.'
! swift test list | grep -q 'EchoTests\.'
```

**G-04 — Diff hygiene.** `git diff --check` exits 0 (no whitespace errors); no test was deleted, skipped or
weakened; no unrelated source change (reviewed from `git diff --stat`).

```sh
git diff --check
```

**G-05 — Package identity.** `swift package dump-package` asserts package `Erlo`, product `Erlo`, targets
`Erlo`/`ErloTests` at `Sources/erlo`/`Tests/ErloTests`:

```sh
swift package dump-package | python3 -c '
import json, sys
p = json.load(sys.stdin)
assert p["name"] == "Erlo"
assert [x["name"] for x in p["products"]] == ["Erlo"]
assert [(t["name"], t["type"], t["path"]) for t in p["targets"]] == [
    ("Erlo", "executable", "Sources/erlo"),
    ("ErloTests", "test", "Tests/ErloTests"),
]
print("package identity OK")
'
```

**G-06 — Product-source branding grep.** Any old-brand token in `Sources/erlo` outside the single
`LegacyIdentity.swift` file is a failure. (`LegacyIdentity.swift` is the documented compatibility namespace;
migration tests may use old names as fixtures.)

```sh
PAT='Echo|ECHO_|superwhisper|Superwhisper|SuperWhisper|com\.echo\.app|Application Support/Echo|echo_diagnostics|echo[-.]'
if grep -RInE "$PAT" Sources/erlo --include='*.swift' --exclude='LegacyIdentity.swift'; then
  echo 'FAIL: old brand token outside LegacyIdentity.swift'; exit 1
fi
```

**G-07 — Comprehensive branding/doc/iOS audit test.** (Builds on T-011/T-015/T-016; it must cover the live docs
and scripts with the SD-006 marker strip, the iOS tree, `Package.swift` and `.gitignore`.)

```sh
swift test --filter 'ErloTests.BrandingAuditTests'
```

**G-08 — iOS static naming.** No old token remains under `ios/`, and XcodeGen regenerates the project:

```sh
if grep -RInE 'Echo|ECHO_|superwhisper|[Ee]cho[-_.]|com\.rohanawhad\.echo|group\.com\.rohanawhad\.echo' ios; then
  echo 'FAIL: legacy token in ios/'; exit 1
fi
(cd ios && xcodegen generate)
```

**G-09 — Release packaging.** Build the real release artifact once with gate-only version/build names; verify the
DMG path, app/executable, Info.plist and signature; verify no `dist/Echo-*` was written.

```sh
ERLO_VERSION=0.0.0-gate ERLO_BUILD=1 ./scripts/package_release.sh
test -f 'dist/Erlo-0.0.0-gate.dmg'
test -x 'dist/Erlo.app/Contents/MacOS/Erlo'
test "$(plutil -extract CFBundleDisplayName raw dist/Erlo.app/Contents/Info.plist)" = Erlo
test "$(plutil -extract CFBundleExecutable raw dist/Erlo.app/Contents/Info.plist)" = Erlo
test "$(plutil -extract CFBundleIdentifier raw dist/Erlo.app/Contents/Info.plist)" = com.echo.app
plutil -p dist/Erlo.app/Contents/Info.plist | grep -q 'Speak with Erlo'
! plutil -p dist/Erlo.app/Contents/Info.plist | grep -q 'Speak with Echo'
codesign --verify --deep --strict dist/Erlo.app
test ! -e 'dist/Echo-0.0.0-gate.dmg'
```

**G-10 — Staged installed-app check (no real user data).** Run the installer with a temporary HOME and no API key;
verify the installed bundle's names/executable/Info.plist/signature and that it did not create a config:

```sh
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/erlo-install-gate.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
HOME="$STAGE" env -u OPENAI_API_KEY -u ERLO_SIGNING_IDENTITY ./scripts/install_app.sh
B="$STAGE/Applications/Erlo.app"
test -x "$B/Contents/MacOS/Erlo"
test "$(plutil -extract CFBundleDisplayName raw "$B/Contents/Info.plist")" = Erlo
test "$(plutil -extract CFBundleExecutable raw "$B/Contents/Info.plist")" = Erlo
test "$(plutil -extract CFBundleIdentifier raw "$B/Contents/Info.plist")" = com.echo.app
test "$(plutil -extract CFBundleName raw "$B/Contents/Info.plist")" = Erlo
plutil -p "$B/Contents/Info.plist" | grep -q 'Speak with Erlo'
! plutil -p "$B/Contents/Info.plist" | grep -q 'Speak with Echo'
codesign --verify --deep --strict "$B"
test ! -e "$STAGE/Library/Application Support/Erlo/config.json"
```

**G-11 — Installer preserves an existing legacy config (staged HOME).** Seed a legacy config fixture, run the
installer with `OPENAI_API_KEY` set, and verify the legacy file is unchanged and no new config was written.

```sh
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/erlo-install-guard.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/Library/Application Support/Echo"
printf '{"openai_api_key":"gate-fixture"}\n' > "$STAGE/Library/Application Support/Echo/config.json"
BEFORE="$(shasum -a 256 "$STAGE/Library/Application Support/Echo/config.json" | cut -d' ' -f1)"
HOME="$STAGE" OPENAI_API_KEY=gate-fixture ./scripts/install_app.sh
test ! -e "$STAGE/Library/Application Support/Erlo/config.json"
AFTER="$(shasum -a 256 "$STAGE/Library/Application Support/Echo/config.json" | cut -d' ' -f1)"
test "$BEFORE" = "$AFTER"
```

**G-12 — Required records (machine-checkable; DEC-088/DEC-089).**

```sh
test -s LICENSE
grep -qi 'MIT License' LICENSE
grep -q 'Permission is hereby granted' LICENSE
grep -q 'Rohan Awhad' LICENSE
test -s docs/name-conflict-check.md
grep -qi 'preliminary' docs/name-conflict-check.md
grep -qiE 'not legal clearance|not a legal clearance' docs/name-conflict-check.md
grep -qi '^## License' README.md
grep -qi 'MIT' README.md
grep -qiE 'not affiliated|independent project' README.md
grep -q 'https://github.com/RohanAwhad/erlo' README.md
# Live docs must use only the new URL; the old slug may appear only inside SD-006 legacy
# regions (audited by T-016) — no blanket grep here.
```

**G-13 — Pre-v1.0.0 ordering.** Before tagging/publishing v1.0.0: all G-01–G-12 and G-15 pass; MV-015 recorded;
no `v1.0.0` tag exists yet. Record the commit, date, gate outcomes and links to MV evidence in `devlogs.md`
(without secrets). This gate is `MANUAL` for the release operator; do not tag or release as part of this intent.

**G-14 — Manual acceptance.** The `MV-*` checklist has recorded pass results (with the authorization note) for at
least MV-001..MV-010, MV-012, MV-013, MV-015; any unrun check is explicitly disclosed. This gate is `MANUAL`.

**G-15 — Staged installer legacy login-agent ordering (revision 2; R1-SB-01).** Build a verified old
`Echo.app` fixture and a verified previous-name `com.echo.app.plist` in a temporary HOME, run
`install_app.sh --launch-at-login` against it with a fake `launchctl` shim first on `PATH` (so no real login
job is changed), and assert: the original plist was backed up under `…/Erlo/Legacy/` before anything was
overwritten; Echo.app was moved to `Echo.app.legacy-<ts>`; the active same-path/label plist now targets
`$STAGE/Applications/Erlo.app`; the installed executable is Erlo.

```sh
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/erlo-login-gate.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/bin" "$STAGE/Applications/Echo.app/Contents/MacOS" "$STAGE/Library/LaunchAgents"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/launchctl.log"\nexit 0\n' "$STAGE" > "$STAGE/bin/launchctl"
chmod +x "$STAGE/bin/launchctl"
cat > "$STAGE/Applications/Echo.app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.echo.app</string>
<key>CFBundleExecutable</key><string>Echo</string>
<key>CFBundleName</key><string>Echo</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
printf '#!/bin/sh\nexit 0\n' > "$STAGE/Applications/Echo.app/Contents/MacOS/Echo"
chmod +x "$STAGE/Applications/Echo.app/Contents/MacOS/Echo"
cat > "$STAGE/Library/LaunchAgents/com.echo.app.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.echo.app</string>
<key>ProgramArguments</key><array><string>/usr/bin/open</string><string>${STAGE}/Applications/Echo.app</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><false/>
</dict></plist>
PLIST
env -u OPENAI_API_KEY -u ERLO_SIGNING_IDENTITY HOME="$STAGE" PATH="$STAGE/bin:$PATH" \
  ./scripts/install_app.sh --launch-at-login
BACKUP="$(ls "$STAGE/Library/Application Support/Erlo/Legacy/"com.echo.app.plist.* | head -1)"
grep -q 'Echo.app' "$BACKUP"
test ! -e "$STAGE/Applications/Echo.app"
ls "$STAGE/Applications/Echo.app.legacy-"* >/dev/null
test "$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:1' \
  "$STAGE/Library/LaunchAgents/com.echo.app.plist")" = "$STAGE/Applications/Erlo.app"
test -x "$STAGE/Applications/Erlo.app/Contents/MacOS/Erlo"
```

### 12.2 Gate ordering and failure rules

1. G-01, G-04, G-05, G-06, G-08 are fast static gates; run them before/with the build.
2. G-02 → G-03 → G-07 → G-09 → G-10 → G-11 → G-15 in that order. G-09/G-10/G-11/G-15 are heavier; all are
   local and offline (no network/provider/mic/TCC/user-home writes) and may be skipped only by an explicitly
   recorded human decision — not by the builder alone.
3. G-12/G-13/G-14 depend on stored records (now fixed by DEC-088/DEC-089) and authorized background evidence;
   do not declare a release-ready state while they are pending. The rename implementation can be reviewed and
   merged before these release gates pass only if they are explicitly carried as release blockers (R-027
   still forbids v1.0.0).
4. Any gate failure is a blocker; do not weaken a gate or mark it passed with `|| true`. Record exact failing
   command + output in the run log.

### 12.3 Reviewer-facing acceptance summary

- Build identity (G-02/G-05): `Erlo` everywhere in Package.swift/products/targets.
- Full tests (G-03/G-07): all existing behavior green + migration/branding tests added.
- Branding: G-06 source grep + G-07 doc/script/iOS audit with SD-006 markers; no unintended old branding.
- Upgrade safety: T-001–T-009, T-017 + MV-001..MV-007 prove settings/API key/ADC/login/permissions/History
  survive, migration is reversible, and old app/data are restorable.
- Delivery: G-09–G-11 and G-15 prove release/installer naming, legacy-login ordering and non-destructive config
  behaviour; G-12–G-14 prove the DEC-088/DEC-089 license/conflict/affiliation requirements.
