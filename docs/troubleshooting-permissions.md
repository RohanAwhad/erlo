# macOS Permission Troubleshooting (Erlo)

Erlo depends on four separate TCC permissions. They are granted independently,
they fail independently, and **re-signing the app bundle invalidates them**.

<!-- legacy-identifiers:start -->
Upgrading from Echo keeps existing grants when the retained bundle id `com.echo.app` and the same signing
identity are kept: Erlo.app replaces the old app in place without resetting TCC. Do not run `tccutil reset` to
make an upgrade work. Installation/migration is documented in [INSTALL.md](../INSTALL.md) and
[SETUP.md](SETUP.md#52-upgrade-from-echo-migration-login-agent-and-rollback).
<!-- legacy-identifiers:end -->

## The four permissions

| Diagnostics line | TCC service | What it gates | Where it is granted |
|---|---|---|---|
| `microphone status` | Microphone | Audio capture | Privacy & Security › Microphone |
| `accessibility trusted` | Accessibility | AX APIs (status text only) | Privacy & Security › Accessibility |
| `post-event access` | PostEvent | **Typing the transcript at the cursor** | App request (no dedicated pane) |
| `listen-event access` | ListenEvent | The Input Monitoring setup step (listen-only keyboard event access) | Privacy & Security › Input Monitoring |

Microphone, Accessibility + PostEvent and Input Monitoring are all required setup
steps. Input Monitoring is required to complete setup, and its setup row states the
exact remaining action while it is missing. The polling fallback may still work, with
slower release detection.

## Symptom: everything looks granted, but text never reaches the cursor

Diagnostics reports:

```
INFO accessibility trusted=true
INFO post-event access=false
```

and a dictation ends with:

```
Status: saved to history — grant Accessibility/PostEvent access to insert at the cursor
```

The transcript is kept in Erlo's **History** tab; only cursor insertion is blocked.
No clipboard fallback is involved.

Cause: `AXIsProcessTrusted()` turns true as soon as *any* Accessibility record
exists for the bundle ID, but `CGPreflightPostEventAccess()` reads a **separate**
service that is bound to the binary's **cdhash**. After a rebuild the old
PostEvent record is orphaned, and because TCC treats it as *denied* rather than
*not determined*, `CGRequestPostEventAccess()` silently does nothing instead of
re-prompting.

Toggling Erlo off and on in the Accessibility pane does **not** fix this.

## Symptom: Input Monitoring stays on Needs action

Erlo never opens System Settings by itself for Input Monitoring. The row states the
remaining action for the observed state:

- **No decision yet (`unknown`)**: click **Grant** so macOS can ask for access. A
  never-asked Erlo gets the **Keystroke Receiving** prompt — choose
  **Open System Settings** on that prompt. Then open
  **System Settings → Privacy & Security → Input Monitoring** and turn **Erlo** on
  if it is listed. If Erlo is not listed, click **+** and choose Erlo from the
  Applications folder.
- **Listed with the switch off (`denied`)**: turn **Erlo** on in
  **System Settings → Privacy & Security → Input Monitoring**. If that does not take
  effect, toggle Erlo off and on, or remove Erlo with **−** and re-add
  `~/Applications/Erlo.app` with **+**.
- **Row still reads Needs action after a grant**: quit and reopen Erlo. Some
  permission reads are cached per process, so the app can lag the OS after a grant.

Automatic listing at launch is deferred: launch, activation and **Refresh Status**
only re-read the state, so no prompt or pane appears until you press **Grant** or add
Erlo in the pane yourself.

## Recovery

Run these in order. Step 4 is the one that is easy to miss.

**1. Clear the orphaned records** (does not touch Microphone):

<!-- legacy-identifiers:start -->
```bash
tccutil reset Accessibility com.echo.app
tccutil reset PostEvent     com.echo.app
tccutil reset ListenEvent   com.echo.app
```
<!-- legacy-identifiers:end -->

**2. Quit and relaunch Erlo.**

**3. Use the in-app Grant buttons and approve the prompts.** In System Settings,
enable **Erlo** under **Accessibility**. For Input Monitoring, click **Grant**
first so macOS can ask for access, then follow the row's remaining action: turn
**Erlo** on in **System Settings → Privacy & Security → Input Monitoring**, or click
**+** and choose Erlo from the Applications folder when it is not listed. If a
stale Erlo entry is listed, remove it with **−** and re-add
`~/Applications/Erlo.app` with **+**.

**4. Quit and relaunch Erlo again.** `CGPreflight*Access()` results are cached
per process at launch, so without this relaunch `post-event access` stays
`false` regardless of what was granted.

**5. Verify with `Run Diagnostics`:**

```
INFO accessibility trusted=true
INFO post-event access=true
INFO listen-event access=true
```

## Why rebuilding loses permissions (and usually no longer should)

`install_app.sh` signs the bundle with a real identity when one is available, and
falls back to ad-hoc only if there is none:

```bash
# auto-detected; override with ERLO_SIGNING_IDENTITY
security find-identity -v -p codesigning
```

This matters because of how macOS identifies an app for TCC:

| Signature | Identity TCC matches on | Survives a rebuild? |
|---|---|---|
| Ad-hoc (`--sign -`) | binary **cdhash** | ❌ new hash every build |
| Certificate | bundle ID + certificate | ✅ stable |

With an ad-hoc signature, any rebuild that changes the binary orphans every
grant. With a certificate the designated requirement becomes the retained bundle
id plus the certificate leaf, so the Microphone / Accessibility / PostEvent / Input
Monitoring grants persist across rebuilds.

<!-- legacy-identifiers:start -->
`identifier "com.echo.app" and certificate leaf[subject.CN] = ...`
<!-- legacy-identifiers:end -->

Check which mode is in use:

```bash
codesign -dv ~/Applications/Erlo.app 2>&1 | grep -E "Signature|TeamIdentifier"
codesign -dr - ~/Applications/Erlo.app 2>&1 | tail -1
```

An ad-hoc build reports `Signature=adhoc` and a designated requirement
containing `cdhash`. A certificate-signed build reports a `TeamIdentifier` and
names the certificate.

Two cases still cost a re-grant:

- **Switching between signing modes** (ad-hoc → certificate, or back). The
  identity itself changes, so the old records no longer match.
- **Renewing the certificate.** The renewed certificate is a *different*
  certificate, so grants must be re-issued once at that point.

An *identical* rebuild is harmless in either mode: if `swift build -c release`
has nothing to compile, the binary is unchanged and permissions survive.

## The permission request buttons

Each row has its own **Grant** button. Grant makes the macOS access request and
reports the observed state. The Input Monitoring action never opens System Settings,
so its row text is the route to the pane; the Accessibility action still opens the
Accessibility pane when that row is the one that is missing.

- **Microphone**: requests audio access while the decision is still undetermined.
- **Accessibility**: requests Accessibility, PostEvent and listen-event access,
  waits briefly, then opens the Accessibility pane if access is still missing and
  says so in the status line. Accessibility (which covers PostEvent) is resolved
  first because PostEvent is required for typing at the cursor.
- **Input Monitoring**: performs one ListenEvent access request — the
  **Keystroke Receiving** prompt for a never-asked Erlo — then re-reads the state
  and states the exact remaining action: turn **Erlo** on in
  **System Settings → Privacy & Security → Input Monitoring**, click **+** and
  choose Erlo from the Applications folder when it is not listed, toggle Erlo off
  and on or remove and re-add `~/Applications/Erlo.app` when the row is stale, and
  quit and reopen Erlo when the grant is not visible yet.

Erlo re-checks permissions when you return to it, and **Refresh Status** re-reads
them on demand, so a fresh grant usually appears without a relaunch. Automatic
listing at launch is deferred: only an explicit Grant request or the pane's **+**
control adds Erlo to the Input Monitoring list.

This copy-first behavior exists because macOS gives no feedback when a request is
ignored for a stale record — no prompt, no error. A prompt-only implementation would
therefore be a silent no-op in exactly the post-rebuild case these buttons exist for.
