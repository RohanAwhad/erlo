# INT-020 — independent spec review, round 2

Reviewer role: SPEC_REVIEWER (round 2, independent). Artifact: `docs/dictation-shortcut-spec.md`, draft 2,
687 lines, sha256 `a280f7f4726341eccb87e1ca234eb488bd3d9f2ef747a03620d52ae7388479fd` (verified). Worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`, branch
`hai/INT-020-dictation-shortcut`, base commit `9a268e5442a35285aad2f26ac46689427d019633`. I did not write this
draft; every claim below was re-derived from `.hai/state.yaml`, the sources and the tests at that commit.

Precondition (process note, not re-opened): `worktree.py verify --worktree-root …` exits 0 with
`source_root`/`worktree_root`/`branch`/`base_commit` matching the workspace record and `"source_changes": []`.
`.hai/state.yaml` sha256 `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`, 1343 lines,
validator `valid: 16 intents, 69 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations,
4 unapproved actions, 58 evidence, 1 open questions` — all exactly as the spec states.

```
VERDICT: FAIL
```

Two human-owned conflicts (SR2-001, SR2-002) and seven body defects that would let an accepted implementation
contradict a normative requirement, or make a mandated gate/test unachievable. Round 1 never reached the body;
this review is the body audit.

---

## HUMAN_ESCALATION

### SR2-001 — ESC-001: the draft silently narrows DEC-071's "keeps today's behaviour" for the default binding

**Spec section/IDs:** §10 `ESC-001` (lines 515-523), `R-003` (187), `R-011` (195), `UC-001` (349), `UC-004` (352),
`T-001` (`testExtraModifierNegativeControlForDefaultAndCustomBinding`, 544), `MV-003` (574), `SD-003` (501).

**`.hai` evidence.** `DEC-071` (state.yaml:977-981): *"Right Option stays the default hold-to-talk shortcut; a
configuration without a saved shortcut keeps today's behaviour."* `DEC-073` (state.yaml:987-991): *"Matching is
exact: the bound combination triggers only when exactly its modifiers and key are held, so holding an extra
modifier does not fire the shortcut."* `H46` item 4 (state.yaml:452), `H55` (state.yaml:517). Both DEC texts are
quoted verbatim by the draft — the quotation fidelity is not the problem.

**Code evidence — the claimed delta is real.** Base commit `HotkeyMonitor.swift:166-172` computes
`nowPressed = event.flags.contains(modifierFlag)` for `keyCode == 61`; an extra `.maskShift` does not block it. The
poll at `:181` / `:229-231` tests only `CGEventSource.keyState` for key 61 and ignores modifier flags entirely.
`optionFallbackKeyCode` participates only in the *release* guard (`:217`, `:233-235`). So Shift+right Option
does dictate at the base commit, and exact matching ends that.

**Why this is human-owned, not a spec decision.** The draft's premise — "The two records cannot both hold
literally for the default binding" (line 518) — is not established. DEC-073 speaks of *"the bound combination"*;
a configuration with no saved shortcut binds none, so DEC-071's today's-behaviour clause can govern the
unconfigured install while DEC-073 governs explicit bindings. Under that reading both records hold literally and
the default keeps the tolerance. The draft picks the opposite reading and changes user-visible behaviour for
every existing install, then calls that "resolved by precedence". That is the human's call, not the writer's.

**Second defect inside the escalation: the cost is understated.** Line 523 says "if the human prefers the
grandfathered tolerance, only `SD-003` and R-003/UC-004 change." A grandfathered default requires a second,
tolerant begin-predicate for the implicit default (exact matching for explicit bindings), which also changes
R-001, R-011's carve-out, `SD-004`'s removal of the sibling-Option guard, `T-001`'s default negative control,
`T-008`'s release tests, `MV-003`, and UC-001's "every visible string matches the base commit" only if copy is
untouched. This is a multi-file design fork, not a one-line override.

**Bounded question for the human.** For a `config.json` with **no** saved `dictation_shortcut`, must holding
Shift+right Option keep dictating (DEC-071 "keeps today's behaviour"), **or** does DEC-073's exact match apply to
the default too, so Shift+right Option stops firing?

### SR2-002 — §10's "capability boundary": excluding `fn` from bindable keys narrows DEC-072 on a false technical premise

**Spec section/IDs:** `R-002` (186), §10 "Disclosed capability boundary" (525-529), `SD-002` (500), `§5.2`
"unknown/negative modifier token" and "not representable" (272-275), `§4.1` `DictationModifierKey` (216, 367-375).

**`.hai` evidence.** `DEC-072` (state.yaml:982-986): *"Any key combination may be bound, including modifier-only
combinations. Echo pre-blocks nothing, the user decides what combination they want."* `H54` (state.yaml:508):
"arbitrary combo. anything is allowed."

**Code evidence.** `fn` is a real modifier key: it carries its own hardware key code (63) and its own flag
(`CGEventFlags.maskSecondaryFn` / `NSEvent.ModifierFlags.function`), and its press/release arrives through the
very `.flagsChanged` stream the monitor already taps (`HotkeyMonitor.swift:60`, `:92-98`, `:141-172`). It is not
an "aggregate" of other flags and it is not unobservable the way the draft asserts. The shipped poll is also
key-code driven (`:237-240`), so a held `fn` is in principle visible there as well. `Caps Lock` is different: it
latches (toggles on press), so "no hold gesture" is defensible and I accept that exclusion.

**Impact.** DEC-072 is a human "anything is allowed" record. The draft excludes a representable modifier on a
premise that does not hold, and §5.2 then forces such a value to `.unreadable`, making it a capability
regression rather than a documented limit. If the human accepts the exclusion, one sentence fixes it; if not,
`DictationModifierKey` needs a `function` case and the matcher/capture paths need `.maskSecondaryFn`.

**Bounded question for the human.** May `fn` (hardware keyCode 63, `.maskSecondaryFn`) be excluded from bindable
keys — or must `fn`-alone be bindable like the eight physical modifier keys? (Caps Lock's exclusion is accepted.)

---

## SPEC_BLOCKER

### SR2-003 — R-003's release rule contradicts F-003/SD-003/SD-004, and the tracker design cannot satisfy it

**Spec section/IDs:** `R-003` second sentence (187), `F-003` (319-323), `SD-003` (501), `SD-004` (502),
`§8` `ShortcutPressTracker.ingest(nowPressed:source:)` (413-418), `UC-004` (352), `T-008` (551).

**Evidence.**
- R-003: *"A binding ends when its bound key(s) are no longer held, whatever the modifier state does at that
  moment."*
- F-003: *"Release: `keyUp` for the bound key **(or the modifier set no longer satisfied)** → tracker's release
  streak reaches the threshold → `.up`."*
- SD-004: *"R-003's exact match, **which already ends the session when another modifier joins**."*
- Base behaviour it claims to replace (`HotkeyMonitor.swift:189-227`): a modifier change on a *different* key
  code is filtered out (`:166-169`, `:145-148`), and the poll tests only key state, so today holding Shift or
  Command mid-hold does **not** end the recording.

With one boolean `nowPressed` computed from the exact-match predicate, pressing Shift while right Option is held
flips the predicate false and the tracker emits `.up` after the 4-poll (140 ms) / 24-poll (840 ms) threshold while
the bound key is still down — which R-003 forbids. The same applies to ⌘⇧D when ⌘ is released before D.

**Impact.** The implementation will contradict a normative requirement or F-003, depending on which the builder
follows; the release-timing tests in T-008 do not cover the mid-hold extra-modifier case, so it would pass
silently. User-visible: pressing a modifier mid-dictation either truncates the recording or does not.

**Correction.** Choose one: (a) restate R-003 as "ends when the exact-match predicate is no longer satisfied for
the debounce threshold", add a mid-hold case to T-008/UC-004 and delete F-003's parenthetical inconsistency; or
(b) keep R-003, give the tracker separate start (exact) and end (bound key/key set released) predicates, and
update F-003/SD-004 accordingly.

### SR2-004 — R-001/R-011 "byte-identical / as at the base commit" is contradicted by SD-011/SD-012 propagation and by the HUD/History copy change

**Spec section/IDs:** `R-001` (185), `R-007` (191), `R-011` (195), `SD-011` (509), `SD-012` (510), `§4.1`
`EchoWindowController` (223), `RecordingHudController` (225), `HistoryPageView` (226), `§11.1` (557-563),
`UC-001` (349).

**Evidence.**
- R-001: *"the setup-page, readiness and status copy for that binding shall be byte-identical to the base
  commit's copy."* R-011: *"An install that never opens the capture control shall behave as at the base commit,
  except for R-003's exactness rule."*
- SD-011 appends the binding to the hotkey status line "after the existing `backend: …` fragment". Base
  `EchoWindowController.swift:217`: `"Hotkey active · backend: \(state.hotkeyBackendDescription). Setup checks
  and runtime fallback availability are separate."` → e.g. `"Hotkey active · backend: poll · right Option. …"`.
- SD-012 gives the hotkey blocker "for <binding>". Base `EchoWindowController.swift:215`: `"Hotkey unavailable —
  save valid settings, grant Microphone, then refresh. Check Input Monitoring and reopen Echo if needed."`
- SD-011 also makes the HUD hint (`RecordingHudController.swift:91`) and the History empty state
  (`HistoryPageView.swift:12`) binding-neutral, so every install — including one that never opens the capture
  control — sees different copy than the base commit. R-011's carve-out names only R-003.

**Impact.** A builder following SD-011/SD-012 violates R-001/R-011 as written; a builder following R-001 cannot
propagate into the hotkey status line or the blocker. The byte-identical claim is the draft's whole non-regression
argument (UC-001, the surviving-assertion argument in SD-011), so this must be resolved before the build.

**Correction.** Scope the byte-identical claim to the hold-key strings enumerated in R-007 (subtitle, ready
guidance, recording/short-hold status) and add the accepted deltas to R-011's carve-out: HUD hint, History empty
state, hotkey status append, hotkey blocker text. Or drop the append/"for <binding>" propagation and keep those
two lines byte-identical.

### SR2-005 — R-007's "every user-facing string that names the hold key" is not covered: the idle status line and the diagnostics tip stay stale, and the case mismatch makes byte-identity unsatisfiable

**Spec section/IDs:** `R-007` (191), `§4.1` `AppState` row (221), `SD-011` (509), `T-007` (550), `§11.1`
(557-563).

**Evidence.**
- `AppState.swift:199`: `return "Status: ready - hold right option"`. This is the setup page's normal idle status
  line: `EchoWindowController.swift:219` renders `state.dictationStatus ?? state.runtimeText` into
  `runtimeLabel`. It names the hold key and is user-facing.
- `MainPageRuntime.swift:605`: `lines.append("TIP hold right option for 1s and click Refresh Status")`, rendered
  into `diagnosticsLabel` (`EchoWindowController.swift:220`).
- Neither is in §4.1's change list, SD-011's propagation list, or §11.1. §4.1's AppState row says "Stays
  untouched: Projections, dictation status vocabulary, permission text" and does not mention `AppBehavior`.
- Case mismatch: the base string is lowercase `right option`, while `displayName` for the default is
  `right Option` (`SetupState.swift:156`, `EchoWindowController.swift:185/337`). One `displayName` cannot keep
  `runtimeText` byte-identical **and** binding-aware.

**Impact.** After binding ⌘⇧D, the most prominent status line still says "Status: ready - hold right option",
contradicting R-007 and DEC-075's "shown on the setup page". Fixing it breaks two existing assertions that the
draft does not list: `AppStoreFlowTests.swift:65` (`XCTAssertEqual(store.state.runtimeText, "Status: ready - hold
right option")`) and `AppBehaviorTests.swift:37-56` (`AppBehavior.runtimeText` call sites).

**Correction.** Decide explicitly either way: (a) narrow R-007 to an enumerated list and record the idle status
line + diagnostics tip as accepted stale copy with a one-line rationale; or (b) include `AppBehavior.runtimeText`
and the diagnostics tip in `§4.1`/SD-011, add `AppStoreFlowTests.swift:65` and `AppBehaviorTests` to §11.1, and
state that this one string changes case for the default (R-001 byte-identity relaxed for it).

### SR2-006 — R-005/§5.2 "left untouched in the file / never rewritten" is false for every sibling save; the encode shape is unspecified

**Spec section/IDs:** `R-005` (189), `§5.2` (270-280), `§5.1` (248-266), `§4.1` `Transcriber.swift` (218),
`T-004` `testUnusableShortcutFieldIsReportedAndLeftUntouched` (547).

**Evidence.** Every config write is a whole-document read-modify-write that re-encodes `PersistedConfig`:
`Transcriber.swift:240-247` (`readPersisted`), `:249-260` (`write`), and the sibling savers `:131-149`
(apiKey), `:151-158` (provider), `:164-182` (gemini), `:167-197` (`save(draft:)`), `:209-217` (launchAtLogin).
Once `dictation_shortcut` is a field of `PersistedConfig`, any of those saves re-serializes it. So:
- a non-object value (`"dictation_shortcut": "right_option"`) leniently decodes to an all-nil
  `PersistedDictationShortcut` (`isValid == false`) and re-encodes as `{}` — the file value changed;
- unknown keys inside the object are dropped;
- `§8` (397-404) declares `var isValid: Bool` in a `Codable` struct with no custom encode, so a synthesized
  `encode(to:)` would emit `"isValid": true` on every rewrite, which §5.1's shape does not contain.

**Impact.** R-005's "left untouched in the file" and §5.2's "The field is never rewritten" are unsatisfiable
under the existing write path without an encode/preservation design the spec does not contain. A user who saves
their API key after a bad/unknown shortcut silently rewrites it, and no test exercises that path (T-004's case
only reads).

**Correction.** Specify the round-trip contract: custom `CodingKeys`/`encode(to:)` omitting `isValid` and
preserving the decoded raw fields, and restate the guarantee as "preserved across sibling rewrites through the
lenient model; unknown keys are dropped like every other unknown key". Add a T-004 assertion: unusable value +
`save(apiKey:)` → value still unusable/reported, no crash, no effective-binding change.

### SR2-007 — G0a's `git status --porcelain` expectation is unsatisfiable at review time and contradicts G5

**Spec section/IDs:** `G0a` (585-600), `G8` (684-687), `G5` path tripwire (647-663).

**Evidence.** G0a expects `git status --porcelain` to list "only the expected run files — … at this draft exactly
`?? docs/dictation-shortcut-spec.md` plus `?? docs/evidence/INT-020/`". Observed at draft: exactly those two
(match). But G8 says "The independent build reviewer runs **G0a** and G1…G7" — i.e. after the implementation
exists, when `git status` necessarily lists the source/test/doc edits that G5 explicitly allowlists. There is no
post-build expectation for G0a's status term, and G0a is labelled a hard gate, so the reviewer must either fail a
correct build or ignore a mandated gate.

**Impact.** One of the two "hard pre-build" invariants is green only before the build; it is red for every
accepted implementation, and it contradicts the sibling gate.

**Correction.** Make the status expectation phase-explicit: pre-build = spec + evidence only; post-build = the G5
allowlist. Or move the status check entirely into G5 and leave G0a as validator + sha256.

### SR2-008 — G5's tripwires are mis-scoped: the new file is never scanned for C-002, and the pasteboard guard may be edited

**Spec section/IDs:** `G5` (647-663), `C-001` (205), `C-002` (206), `§4.1` Tests row (227), `T-009` (552).

**Evidence.**
- `git diff -U0 -- Sources Tests` reports only tracked modifications. Until someone commits (G7 forbids commits),
  `Sources/superwhisper/DictationShortcut.swift` and `Tests/EchoTests/DictationShortcutTests.swift` are untracked
  and therefore not in the diff. The largest new source file — where most of the new logic lives — is never
  checked against C-002. The pattern also misses `} catch let error {` / `catch let e {` forms.
- The path allowlist regex `Tests/EchoTests/[A-Za-z]+\.swift` admits `Tests/EchoTests/PasteboardInvariantTests.swift`,
  so C-001's "must pass **unmodified**" and §4.1's "byte-identical" are enforced by no gate. Editing the guard's
  own token tables would still pass its self-referential audit and G5.

**Impact.** Both are the only automated enforcement of hard policy constraints; both are vacuous for exactly the
paths they must protect.

**Correction.** Scan the working tree for the do/catch rule (e.g. `git diff --no-index /dev/null <newfile>` per
untracked file, or a `grep -rn` baseline diff), and add to G5:
`test -z "$(git status --porcelain -- Tests/EchoTests/PasteboardInvariantTests.swift)"` plus a content check
against `HEAD` (or a pinned sha256).

### SR2-009 — T-012 is impossible or tautological: `liveDiagnostics` has no offline seam

**Spec section/IDs:** `T-012` (555), `§11` (537-540), `§4.1` MainPageRuntime row (219), `C-003` (207), `G3`
(632-634), `G4` (644).

**Evidence.** `liveDiagnostics` is `private static` (`MainPageRuntime.swift:584`) and performs live work:
`AppConfig.load()` against the real home path (`:585`), a real `GlobalModifierMonitor` start/stop (`:590-594`), a
real `AudioRecorder` 180 ms capture (`:595-600`). It cannot be called from an offline test (C-003). The only
injectable seam is `MainPageDependencies.diagnostics` (`MainPageRuntime.swift:57`), and every fixture supplies a
fixed string (`MainPageRuntimeTests.swift:749`, `MainPageIntegrationTests.swift:973`), so a T-012 built on it
asserts the fixture, not the product. §4.1 adds no pure diagnostics builder.

**Impact.** The planned method cannot exist as specified; whichever way the builder papers over it, G3's
`≥ 25`/G4's `≥ 380` arithmetic silently loses a real assertion (and would drop to 24 / 379 if T-012 is removed).

**Correction.** Add a pure builder to the change list (e.g.
`enum HotkeyDiagnostics { static func text(binding:backend:hasEventBackend:) -> String }`), have
`liveDiagnostics` call it, and let T-012 test the builder. Or delete T-012 and adjust G3/G4 to 24 / 379.

---

## WARN

**SR2-W01 — display vs monitor binding is ambiguous (`activeDictationShortcut`).** §8 (472) exposes
`activeDictationShortcut`, while §5.4 (298) assigns "Effective binding used by the monitor" to "`AppState.config`
/ runtime rebuild — per monitor instance (R-006)". With SD-007's deferral, `state.config` holds the new binding
immediately (`AppStore.swift:143/153`) while the installed monitor still runs the old one
(`MainPageRuntime.swift:260`), so the card and R-007 copy would advertise a binding that is not live. Define the
projection (suggest `state.setup.saved?.dictationShortcut.effective ?? .rightOption`, described as "the binding
the next session uses") and put it in SD-013.

**SR2-W02 — INT-009 citation range is mis-attributed and misses the relevant record.** §2.1 (165) and R-011 (195)
cite "INT-009 DEC-029..DEC-036". DEC-033 and DEC-034 belong to INT-010 (state.yaml INT-010 block), DEC-031/032 are
image-render records irrelevant to preservation, and the directly relevant INT-009 `DEC-043` — "Replace the
rendered Start dictating button with a non-actionable ready/hotkey hint instead; … retain hold-right-Option
dictation" — is cited nowhere even though R-007 rewrites that hint. Cite DEC-029/030/035/036 and DEC-043
explicitly, and mark DEC-043 as the record INT-020 modifies.

**SR2-W03 — R-012 cites a non-existent AGENTS.md line and puts repo policy under a human record.** "`AGENTS.md`'s
hotkey line" (196) does not exist: `grep -n 'right Option' AGENTS.md` returns nothing; AGENTS.md's only hotkey
line is the repo-map entry at `AGENTS.md:20` (`HotkeyMonitor.swift — event tap + global monitor + poll backends`),
which stays accurate after the change. The `devlogs.md` clause is repository policy (AGENTS.md "Update
`devlogs.md`"), not `INT-005 DEC-020/DEC-022`. Restate R-012 or move the devlogs clause to `C-*`.

**SR2-W04 — G6 cannot see the README copy it is meant to check.** `grep -rn 'right Option' README.md docs/SETUP.md
AGENTS.md devlogs.md` is case-sensitive. README's actual instructions are lowercase: ``Hold `right option` to
record audio`` (`README.md:13-14`) and "ready/right-Option hint" (`:62`). Observed: G6b exits 0 matching only
`docs/SETUP.md:22` and `:451`; README/AGENTS/devlogs match nothing. Use `grep -rin 'right[ -]option'` and state
per-file expectations.

**SR2-W05 — G7's commit check is not mechanical.** `git log --oneline -1` always exits 0; "no commits added" is
left to the reader. Observed HEAD = `9a268e5` (correct). Pin it:
`test "$(git rev-parse HEAD)" = 9a268e5442a35285aad2f26ac46689427d019633` (or
`test -z "$(git log --oneline 9a268e5..HEAD)"`).

**SR2-W06 — ASM-003's premise is contradicted by the shipped code.** "no API enumerates held keys" (490) is false:
the poll reads held keys per key code (`HotkeyMonitor.swift:237-240`), and the base monitor fires for right Option
already held when it starts (`:181` → `:190-195`). SD-005's poll design depends on exactly this. Restate ASM-003
as "the event stream has no replay; the poll reconstructs current key state for the sampled codes", and note the
pre-held consequence accurately.

**SR2-W07 — change list misses concrete call sites.** (a) `LocalKeyCaptureSource` has no home: §4.1 declares
`DictationShortcut.swift` "No I/O, no AppKit beyond `CGKeyCode` mapping" (216) while §8 puts an `NSEvent` local
monitor next to it (448); name the file (HotkeyMonitor.swift already imports AppKit) or add a row. (b)
`MainPageDependencies` gains `saveDictationShortcut` (460) → four memberwise constructions:
`MainPageRuntime.swift:467`, `MainPageRuntimeTests.swift:704`, `MainPageIntegrationTests.swift:938` and `:1376`
(§11.1 lists only the `makeMonitor` closures). (c) `MainPageMonitorFixture.init` changes → constructions at
`MainPageRuntimeTests.swift:728`, `MainPageIntegrationTests.swift:960` and `:1392`. (d) `PersistedConfig` gains a
field → 11 construction sites need a defaulted property/parameter (`Transcriber.swift:241`, `ShellEnvSeed.swift:65`,
`WindowLifecycleTests.swift:257/308/341`, `MainPageStateTests.swift:91/130`, `MainPageRuntimeTests.swift:687`,
`MainPageIntegrationTests.swift:263/297`). (e) `§4.1` has no row for `README.md`/`docs/SETUP.md`/`AGENTS.md`/
`devlogs.md` although R-012 requires them and G5 allowlists them.

**SR2-W08 — unreadable-shortcut log site unspecified.** R-009(c)/F-004 require one log line, but
`observeSavedSettings` calls `readSaved()` twice (`MainPageRuntime.swift:181/183/186`) and `prepareConfiguration`
reads once (`:471`); logging inside a load function emits duplicates per launch. Pin the site (once in
`MainPageRuntime.start`) and the message form.

**SR2-W09 — capture lifecycle on teardown unspecified.** §5.4 (299) says the capture flag "clears on …
window teardown", but nothing requires `captureSource.stop()` on close/deinit; an unremoved `NSEvent` local
monitor would keep consuming keystrokes. State that `stop()` runs on capture completion, cancel, reset, window
close and `deinit`.

**SR2-W10 — SD-006's reference inventory is wrong.** "update the six references (`HotkeyMonitor.swift`,
`MainPageRuntime.swift` ×3, `MainPageRuntimeTests:765`, fixtures conforming)" (504): actual `ModifierMonitoring`
sites are `HotkeyMonitor.swift:9` (declaration), `:15` (extension) and `MainPageRuntime.swift:52`, `:73` plus
`MainPageRuntimeTests.swift:765` — two in MainPageRuntime, not three; `GlobalModifierMonitor` appears at
`HotkeyMonitor.swift:17/73` and `MainPageRuntime.swift:497/590`. Correct the list (it is otherwise mechanical).

**SR2-W11 — R-009(a)/(c) UI surfaces have no test.** T-006 covers only (d) (`testShortcutSaveFailureRenders-
BesideControl`) plus R-008. No method asserts the hotkey blocker naming the binding (a) or the unreadable
advisory beside the control (c), although R-009 says "None of these may be reported only in a log". Fold two
assertions into T-006's existing methods (counts unchanged) or add them and update G3/G4.

**SR2-W12 — several normative clauses are agent-owned but presented as entailed.** R-004's recording-state text /
Escape / keystroke-consumption mechanics, R-005's flock+RMW detail, R-007's "every user-facing string", R-009's
four surfaces, R-010's reset action (not in DEC-071; `SD-009` owns the rationale), and R-012's devlogs clause are
not entailed by the cited records. The Authority column implies they are. Add a "derived from intent; agent-owned
detail (SD-…)" marker so the build loop knows what is revisable and the human is not told the DEC set authorizes
a reset button.

---

## NIT

- **SR2-N01** — `keyLabel` is optional in the factory (§8 385) but non-optional in the enum payload (380), while
  §5.1 says a config without `key_label` renders from the table. Make the payload optional or state the factory
  substitutes a table label.
- **SR2-N02** — `flagsState` is `() -> [DictationShortcutModifier]` in §4.2 (241) and `() -> Set<…>` in §8 (453).
  Pick one.
- **SR2-N03** — §5.2 rejects "out-of-range `key_code`" without a range; the §8 default closure `CGKeyCode($0)`
  (452) traps outside `UInt16`. Pin the accepted range (e.g. 0…127) so `isValid` and the closure agree.
- **SR2-N04** — `rightOptionKeyCode` is "kept" (`§4.1` 217) while `DictationModifierKey.optionRight` would
  hardcode 61 again (372). Reuse the global or delete it (nothing else references it after the refactor).
- **SR2-N05** — `AppConfig.loadDictationShortcut(from:)` (218, 467) is redundant once `AppConfig.dictationShortcut`
  is populated by `loadForDisplay(from:)` (`Transcriber.swift:118-126`); justify or drop it (minimal-diff policy).
- **SR2-N06** — diagnostics pin `[:592-595]` (91) is off by two: the probe is constructed at `:590` and stopped at
  `:594`.
- **SR2-N07** — the H56 quote (163) silently drops the leading "lets talk about"; mark it as a fragment like H55.
  (H54's `<br>` rendering of newlines is acceptable but is not the YAML byte form.)
- **SR2-N08** — T-003's `testClassifierDoesNotBlockOrMutate` (546) asserts non-mutation of a value-type pure
  function — near-tautological. Assert stable output across two calls and that `warningText` contains the name.
- **SR2-N09** — §5.2's forward-compat claim (279) is one-sided: an older build ignores the key on read but *drops*
  it on its next write (its `PersistedConfig` has no such field). Say so.
- **SR2-N10** — `ShortcutCaptureDraft` (434) is referenced but never sketched; SD-008's modifier-only rule needs
  the held-key history, so state at least "held modifier keys + last non-modifier key + active flags".
- **SR2-N11** — §11's `336 + 44` and G4's `≥ 380` assume T-012 survives; if SR2-009's fix drops it, update both.

---

## Verified trace coverage

Every `R-*` re-checked against the record text I read in `.hai/state.yaml` at the base commit (not from the
draft's summary). Quotes in the spec's §2.1 are verbatim; the failures are entitlement, not quotation.

| Req | Record I confirmed | Independent judgment |
|---|---|---|
| R-001 | DEC-071 (state.yaml:977-981) + INT-020 statement | Supports "right Option default" and "no saved shortcut". The *byte-identical/no-write* extension is the draft's reading of "keeps today's behaviour" and is narrowed by R-003 (SR2-001) and contradicted by SD-011/012 (SR2-004). "Loading writes nothing" is true of the base load path (`Transcriber.swift:236-244`, `:104-126`). |
| R-002 | DEC-072 (982-986), H54 (508), INT-020 statement | Supports selectability and "pre-blocks nothing". The `fn` exclusion is a narrowing (SR2-002). The "representable" scoping is agent-owned but disclosed. |
| R-003 | DEC-073 (987-991) | First sentence (exact begin) is supported verbatim. Second sentence (end condition) is **not** in DEC-073 and contradicts F-003/SD-003/SD-004 (SR2-003). |
| R-004 | INT-020 statement, DEC-075 (997-1001), H46 item 4 (452) | Supports "user-selectable" and "shown on the setup page". The capture-control mechanics (recording state, Escape, consumption) are agent-owned detail (SR2-W12). |
| R-005 | DEC-075 (997-1001) + `launch_at_login` precedent (`Transcriber.swift:205-238`, `:263-303`) | Persistence is supported; the flock/RMW detail is engineering. The "left untouched" clause is unsatisfiable as written (SR2-006). Sibling list is complete against `PersistedConfig.CodingKeys` (8 keys). |
| R-006 | DEC-075 "applies from the next dictation session" | Supported. SD-007 reuses the `sessionInFlight`/`isBusy` guard (`MainPageRuntime.swift:260`) — verified. |
| R-007 | DEC-075 "shown on the setup page", DEC-071 | "Shown on the setup page" supports display. "Every user-facing string" is broader than the record and is contradicted by its own change list (SR2-004/005). |
| R-008 | DEC-074 (992-996), H54 "warn user for OS combos" | Supported verbatim ("warn … may keep the combination anyway"). |
| R-009 | DEC-075 "conflicts are reported instead of failing silently" | Supported as a principle; the four surfaces (a)-(d) are engineering detail. (a)/(c) have no verifying test (SR2-W11). |
| R-010 | DEC-071 only | **Stretched.** DEC-071 makes right Option the default; it does not ask for a reset action. `SD-009` owns the rationale, so this is agent-owned presented as normative (SR2-W12). Not a contradiction — scope-adjacent. |
| R-011 | INT-009 DEC-029..036 (mis-scoped) + DEC-071 | Preservation is supported in substance; the citation range includes INT-010's DEC-033/034 and omits DEC-043 (SR2-W02). The "as at the base commit" carve-out is incomplete (SR2-004). |
| R-012 | INT-005 DEC-020, DEC-022 (verbatim) | DEC-022 supports README/AGENTS sync. "AGENTS.md's hotkey line" does not exist and the devlogs clause is repo policy (SR2-W03). |

**Applicable-record count (my own).** I enumerated 24 human-approved normative records that bear on this intent:
6 direct (INT-020 statement + DEC-071…075), 2 documentation (INT-005 DEC-020/DEC-022), 10 preservation
(INT-009 DEC-029/030/035/036/037/038/039/040/041/043), 3 clipboard (INT-014 DEC-055/066/067), 2 history
(INT-018 DEC-061/068), 1 main-page gating (INT-010 DEC-034). Of those, 8 are cited directly with matching text;
6 more are nominally covered by the single "INT-009 DEC-029..DEC-036" range (two of which belong to INT-010 and
two are irrelevant render records); 10 are covered only in substance by R-011's prose and C-001, with no
record-level trace. All 24 are realized in substance; citation coverage is 14/24 nominal / 12/24 meaningful.
`INT-020` has no `INS-*` (correctly not cited); the `INS-*` records that exist belong to INT-007/008/018 and are
irrelevant. `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` are not upgraded anywhere — verified.

---

## Code/test-impact verification

Concrete change list required by the accepted behaviour, compared with §4.1 (212-230) and §11.1 (557-563).

**Production — matches §4.1**

| File | Required change | §4.1 status |
|---|---|---|
| `Sources/superwhisper/DictationShortcut.swift` (new) | binding model, matcher, capture reducer, reserved table, press tracker | listed ✓ (but SR2-W07a: cannot also host `LocalKeyCaptureSource` under its stated "no AppKit" rule) |
| `HotkeyMonitor.swift` | protocol rename (`:9`, `:15`), class rename (`:17`, `:73`), tap mask (`:60`), NSEvent matching (`:92`), poll (`:175-187`, `:229-240`), tracker (`:189-227`), drop `optionFallbackKeyCode` (`:6`, `:217`, `:233-235`) | listed ✓; SD-006's count wrong (SR2-W10) |
| `Transcriber.swift` | `PersistedConfig` field/CodingKeys/lenient decode (`:263-303`), `AppConfig` field + `init` (48-70) + `init(persisted:)` (72-85), `loadDictationShortcut`, `save(dictationShortcut:to:)` (model on `:209-217`) | listed ✓; init propagation and encode shape unspecified (SR2-006, SR2-W07d) |
| `MainPageRuntime.swift` | `makeMonitor` (`:52`), stored type (`:73`), production closure (`:496-500`), diagnostics probe (`:590-594` + TIP `:605`), `saveDictationShortcut` dependency + `.live()` wiring (`:467`), `set/resetDictationShortcut`, monitor binding from config | listed ✓; diagnostics TIP missing (SR2-005) |
| `AppStore.swift` | new event + reducer arm (`:24-80`, `:136-154` pattern) | listed ✓ |
| `AppState.swift` | `dictationShortcutFailure`, `active/savedDictationShortcut`, shortcut-aware `dictationStatus` (`:120-134`), `setupReadiness` (`:136-141`), `SetupReadiness` param | listed ✓; `AppBehavior.runtimeText` (`:184-210`) missing (SR2-005) |
| `SetupState.swift` | `guidance` (`:154-158`) + defaulted init param (`:160-170`) | listed ✓ |
| `UI/EchoWindowController.swift` | new card, capture state machine, `makeCaptureSource`, copy at `:41`, `:185`, `:337`, hotkey lines `:215`/`:217`, identify ids (`:390` area) | listed ✓; append/blocker text conflicts with R-001 (SR2-004) |
| `AppDelegate.swift` | two wires (`:51-67` pattern) | listed ✓ |
| `UI/RecordingHudController.swift` | hint `:91` | listed ✓ |
| `UI/HistoryPageView.swift` | empty copy `:12` | listed ✓ |
| `README.md`, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md` | R-012 / G6 | **missing row** in §4.1 (SR2-W07e) |

Verified as *not* needing changes: `DictationController.swift`, `TranscriptionHistory*`, `TextPaster*`,
`ProviderConnection.swift`, `LaunchAtLogin.swift`, `UI/EchoMainMenu.swift`, `Speech*`, `ShellEnvSeed.swift`,
`scripts/`, `Package.swift` (single `Echo` target, `EchoTests` test target — no new target needed).

**Tests — matches**

- New `Tests/EchoTests/DictationShortcutTests.swift` with `ShortcutMatcherTests` (8), `ShortcutCaptureReducerTests`
  (7), `ShortcutReservedClassifierTests` (6), `ShortcutPressTrackerTests` (5) — listed ✓.
- `AppConfigTests` +6: suite is `XCTestCase` + `TestPaths.makeDirectory()` (`AppConfigTests.swift:8-20`) — new
  methods fit that convention ✓. 13 → 19.
- `MainPageRuntimeTests` +5 (4 + T-012): `makeMonitor` literal `:727`, fixture `:765-774`, dependency block `:704`
  — mostly listed; T-012 has no seam (SR2-009).
- `MainPageIntegrationTests` literal `:959` and `:1391`, fixture constructions `:960`/`:1392`, dependency blocks
  `:938`/`:1376` — only the two closures listed (SR2-W07b/c).
- `MainPageViewTests` +4; HUD assertion `:566` change listed ✓; `hotkey-status` `contains("backend: poll")` at
  `:209` survives the append ✓; `:214` exact "Checking hotkey availability…" unaffected ✓; `:16/355/397/637` id
  lists unaffected by a new card ✓.
- `MainPageStateTests` +3; `SetupReadiness(...)` at `:10/26/29/32/35` compile with the default argument ✓.
- `PasteboardInvariantTests`: 8 methods, floors product 22 / test 27 (`:154-155`); new file raises them to 23/28
  (minimums, no change needed). No gate proves it unmodified (SR2-008).
- `AppStoreFlowTests.swift:65` and `AppBehaviorTests.swift:37-56` break **iff** `runtimeText` is fixed per
  SR2-005 — not listed anywhere.

**Would break / cannot compile if §4.1 is followed literally**

- `MainPageDependencies` memberwise init: 4 sites (compile error, caught by G1).
- `MainPageMonitorFixture.init` / `ModifierMonitoring` conformance: 3 + 1 sites.
- `PersistedConfig(...)` at 11 sites if the new property lacks a default.
- Nothing else: `AppConfig`'s defaulted parameter and `SetupReadiness`'s defaulted parameter keep all 45/6
  existing call sites compiling; `AppConfig` equality tests (`MainPageStateTests:107/141`) stay equal because both
  sides default.

---

## Gate execution evidence

All commands run from the worktree root at `9a268e5`. Base facts: spec sha256 `a280f7f4…`, 687 lines,
`.hai/state.yaml` `ee7d271c…`, 1343 lines.

| Gate | Command (verbatim) | Observed | Expected | Match |
|---|---|---|---|---|
| G0b (orchestrator) | `worktree.py verify --worktree-root …` | exit 0; four identity fields; `"source_changes": []` | same | yes |
| G0a | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | exit 0; `valid: 16 intents, 69 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 58 evidence, 1 open questions` | identical | yes |
| G0a | `shasum -a 256 .hai/state.yaml` | `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`; 1343 lines | identical | yes |
| G0a | `git status --porcelain` | `?? docs/dictation-shortcut-spec.md`, `?? docs/evidence/INT-020/` | those two at draft | yes (draft only — SR2-007) |
| G1 | `swift build` | exit 0, `Build complete!` | exit 0 | yes |
| G4 (discovery) | `swift test list \| grep -c 'EchoTests\.'` | `336` | `336` baseline; `≥ 380` post-build | yes for baseline |
| G4 (full) | `swift test` | `Executed 336 tests, with 0 failures (0 unexpected)`; exit 0 | zero failures | yes (validates ASM-006) |
| G5.1 | `test -z "$(git status --porcelain -- .hai)"` | exit 0 | exit 0 | yes |
| G5.2 | do/catch diff tripwire | exit 0 (nothing tracked changed) | exit 0 | yes, vacuously (SR2-008) |
| G5.3 | path tripwire | exit 0 | exit 0 | yes |
| G5.4 | `! grep -rn 'NSPasteboard' <6 files>` | exit 0 — because `DictationShortcut.swift` is missing (`grep` exit 2 inverted) | exit 0 | per the spec's own note, informative only |
| G6a | `grep -rn 'dictation_shortcut' docs/SETUP.md README.md` | exit 1, no output | exit 0 post-build | expected red at draft |
| G6b | `grep -rn 'right Option' README.md docs/SETUP.md AGENTS.md devlogs.md` | exit 0; only `docs/SETUP.md:22`, `:451` | "every surviving mention describes the default" | **passes for the wrong reason** (SR2-W04) |
| G7 | `git log --oneline -1` | `9a268e5 docs: checkpoint user-selectable dictation shortcut intent` | no new commit | yes (trivially — SR2-W05) |
| G7 | `test ! -e dist` | exit 0 | exit 0 | yes |

Not runnable at draft stage: **G2** and **G3** (the new suites/methods do not exist); **G4's post-build count**
(same); **G8** (reviewer-owned build-loop integration evidence, not this spec review). `MV-001…MV-006` are
correctly marked **NOT RUN** and no automated test claims live behaviour.

Count arithmetic re-checked against the base suites: AppConfig 13, MainPageRuntime 20, MainPageView 20,
MainPageState 20, MainPageIntegration 21, PasteboardInvariant 8; new methods 8+7+6+6+4+4+3+5+1 = 44; G3's
19/25/24/23 and G4's 336+44=380 are internally consistent (subject to SR2-009/011).

---

## Evidence supporting the verdict

**What is build-ready.** The authority quotations are faithful (DEC-071…075, H46 item 4, H54, H55, H56,
INT-005 DEC-020/DEC-022 all verbatim); the baseline code claims are unusually accurate — `rightOptionKeyCode`
61 / `optionFallbackKeyCode` 58 (`HotkeyMonitor.swift:5-6`), protocol members (`:9-13`), tap mask and
`tapCreate` (`:60-90`), NSEvent monitor (`:92-98`), 35 ms poll (`:175-187`, `:237-240`), press/release machine
and sibling guard (`:189-227`), `makeMonitor` (`MainPageRuntime.swift:52`), `reconcileController` and its
`sessionInFlight` guard (`:255-308`, `:260`), live monitor (`:496-500`), `PersistedConfig` (`Transcriber.swift:
263-303`), `withConfigLock`/RMW (`:224-247`), every "right Option" string pin in `EchoWindowController`
(`:41/185/212-218/337/390`), `AppState:120-134`, `SetupState:156`, `RecordingHudController:91`,
`HistoryPageView:12`. The persistence precedent, the take-effect boundary, the offline test seams and the
"no live behaviour" discipline are sound; the I/O table is mostly complete; `MV-*` is honest; the gate set is
nearly runnable. Nothing here is unbuildable in principle.

**Why it still fails.** (1) SR2-001 and SR2-002 are human-owned conflicts: the draft overrides DEC-071's plain
"keeps today's behaviour" for the default (with the alternative literal reading available and the override cost
understated) and narrows DEC-072's "anything is allowed" for `fn` on a premise the code contradicts. (2) The body
carries seven defects that would let a faithful builder violate a normative requirement: R-003's release rule
vs F-003/SD-004 (SR2-003); R-001/R-011 byte-identity vs SD-011/SD-012 and the HUD/History copy (SR2-004); R-007's
"every string" leaving the idle status line and diagnostics tip stale while silently breaking two existing
assertions (SR2-005); R-005/§5.2's "never rewritten" vs the whole-document re-encode (SR2-006); G0a
unsatisfiable at review time (SR2-007); G5 unable to enforce C-002 on the new file or C-001 on the guard suite
(SR2-008); T-012 impossible or tautological (SR2-009). Each has a bounded correction; none requires redesigning
the feature. Fix these and the authority/architecture core is ready for a round-3 pass.
