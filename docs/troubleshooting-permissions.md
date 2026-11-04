# macOS Permission Troubleshooting (Echo)

Echo depends on four separate TCC permissions. They are granted independently,
they fail independently, and **re-signing the app bundle invalidates them**.

## The four permissions

| Diagnostics line | TCC service | What it gates | Where it is granted |
|---|---|---|---|
| `microphone status` | Microphone | Audio capture | Privacy & Security › Microphone |
| `accessibility trusted` | Accessibility | AX APIs (status text only) | Privacy & Security › Accessibility |
| `post-event access` | PostEvent | **Typing the transcript at the cursor** | App request (no dedicated pane) |
| `listen-event access` | ListenEvent | Event tap observation | Privacy & Security › Input Monitoring |

Only **Microphone** and **PostEvent** are required for the core flow.

`listen-event access` is optional: without it the hotkey falls back to the 35 ms
poll backend, which still works but confirms releases more slowly
(~840 ms instead of ~140 ms).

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

The transcript is kept in Echo's **History** tab; only cursor insertion is blocked.
No clipboard fallback is involved.

Cause: `AXIsProcessTrusted()` turns true as soon as *any* Accessibility record
exists for the bundle ID, but `CGPreflightPostEventAccess()` reads a **separate**
service that is bound to the binary's **cdhash**. After a rebuild the old
PostEvent record is orphaned, and because TCC treats it as *denied* rather than
*not determined*, `CGRequestPostEventAccess()` silently does nothing instead of
re-prompting.

Toggling Echo off and on in the Accessibility pane does **not** fix this.

## Recovery

Run these in order. Step 4 is the one that is easy to miss.

**1. Clear the orphaned records** (does not touch Microphone):

```bash
tccutil reset Accessibility com.echo.app
tccutil reset PostEvent     com.echo.app
tccutil reset ListenEvent   com.echo.app
```

**2. Quit and relaunch Echo.**

**3. Click `Request Accessibility` in the app and approve the prompts.** In
System Settings, enable **Echo** under **Accessibility** and under **Input
Monitoring** (`Request Input Monitoring` jumps straight to that pane). If a
stale Echo entry is listed, remove it with **−** and re-add
`~/Applications/Echo.app` with **+**.

**4. Quit and relaunch Echo again.** `CGPreflight*Access()` results are cached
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
# auto-detected; override with ECHO_SIGNING_IDENTITY
security find-identity -v -p codesigning
```

This matters because of how macOS identifies an app for TCC:

| Signature | Identity TCC matches on | Survives a rebuild? |
|---|---|---|
| Ad-hoc (`--sign -`) | binary **cdhash** | ❌ new hash every build |
| Certificate | bundle ID + certificate | ✅ stable |

With an ad-hoc signature, any rebuild that changes the binary orphans every
grant. With a certificate the designated requirement becomes
`identifier "com.echo.app" and certificate leaf[subject.CN] = ...`, so the
Microphone / Accessibility / PostEvent / Input Monitoring grants persist across
rebuilds.

Check which mode is in use:

```bash
codesign -dv ~/Applications/Echo.app 2>&1 | grep -E "Signature|TeamIdentifier"
codesign -dr - ~/Applications/Echo.app 2>&1 | tail -1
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

`Request Accessibility` requests every permission and then checks what is still
missing. If anything is, it opens the relevant System Settings pane and says so
in the status line:

- **Accessibility** (which covers PostEvent) is resolved first, because PostEvent
  is required for typing at the cursor.
- **Input Monitoring** is resolved second, since it only affects hotkey release
  latency.

`Request Input Monitoring` targets the ListenEvent grant directly: it calls
`CGRequestListenEventAccess()` and, when macOS ignores the request for a stale
record, opens the Input Monitoring pane and reports it in the status line.

This indirection exists because macOS gives no feedback when a request is ignored
for a stale record — no prompt, no error. A prompt-only implementation is
therefore a silent no-op in exactly the post-rebuild case the buttons exist for.
