PASS

# INT-009 independent specification review — r1

## Reviewed identity and scope

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
  branch: hai/INT-009-main-page
  base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
reviewed_HEAD: 6383933dd67055179ee30df315dbdf65ddbb3b18
spec_sha256: f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff
hai_state_sha256: bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb
hai_captured_through: 14949c9f-d950-4978-972f-23aab682bf3a
spec_mode: "0600"
state_mode: "0644"
```

- Reviewed actual [canonical spec](<spec.md#L1-L429>) draft 2 and [authority state](<.hai/state.yaml#L1-L905>) directly, without writer-summary evidence. This is **specification PASS**, not implementation, live-provider or real-OS acceptance. Lead records acceptance; reviewed artifact status is unchanged.
- Workspace verified before review and again at completion: all four identity fields match; `source_changes: []`. The verifier's source-input fingerprint is a source-baseline check, not the execution authority hash above.
- Validator independently passed twice: `valid: 10 intents, 43 decisions, 6 instructions, 13 research, 6 assumptions, 5 observations, 3 unapproved actions, 44 evidence, 1 open questions`.
- Staged diff empty; tracked implementation/tests/scripts/docs/package unchanged from reviewed HEAD. Run-local authority/projection changes and untracked spec/operational artifacts exist: this approval relies on the exact working-tree hashes above, not a clean accepted commit.
- Read repository rules and history, actual delegate/store/state/controller/config/provider/auth/UI/monitor/seeding/menu boundaries, relevant regression tests, installer/packager and validator scripts. Opened all three design images independently. No Swift build/test execution was needed for this spec audit; no claimed baseline test result substitutes for acceptance evidence.

## Findings

**HUMAN_ESCALATION: none. SPEC_BLOCKER: none.** No reversible engineering question needs human approval. No missing product decision was invented.

### SR1-W001 — WARN — Residual live/OS evidence is not established

- Affects R-003/004/005/007/008/012, SD-002/008/010 and MV-001..006. Authority: DEC-032/035/037/039..041, DEC-018/019 ([state:607–644](<.hai/state.yaml#L607-L644>), [state:490–498](<.hai/state.yaml#L490-L498>)).
- Evidence: exact non-generating probe scope and live-call disclaimer in [spec:91–97](<spec.md#L91-L97>); installed/legacy login distinction in [spec:128–136](<spec.md#L128-L136>); residual checklist and acceptance distinction in [spec:349–360](<spec.md#L349-L360>) and [spec:423–429](<spec.md#L423-L429>).
- Impact: fixture HTTP success cannot establish real endpoint/model permissions, AppKit structural tests cannot establish OS-wide focus preservation, and fake login/TCC adapters cannot establish actual registration, consent or next-login behavior.
- Correction/disposition: **no spec change required**. Preserve the existing distinction in implementation/handoff: mark unexecuted real OS/provider checks NOT RUN with reason; obtain separate authorization before performing them. Do not rename offline branch acceptance to live acceptance. No such live or OS check was performed here.

### SR1-W002 — WARN — Full-suite safety prerequisite remains implementation work

- Affects T-009/010 and M1/M3; preservation sources INT-001/003/004, DEC-010/016/018/019.
- Evidence: [TextPasterTests:9–18,27–38](<Tests/EchoTests/TextPasterTests.swift#L9-L38>) currently reads/writes the real clipboard; [TextPaster:65–75,92–95](<Sources/superwhisper/DictationController.swift#L65-L95>) also reads OS state; [Logging:4–8,18–29](<Sources/superwhisper/Logging.swift#L4-L29>) writes to the real home log. [Spec:345–347](<spec.md#L345-L347>) explicitly requires isolation before milestone/full-suite runs; [spec:378–395](<spec.md#L378-L395>) orders this into M1.
- Impact: running today's unmodified full suite is not a side-effect-free substitute for the proposed offline gates.
- Correction/disposition: **no spec change required**. Builder must implement the narrow injected clipboard/log/temp-fixture boundaries first; reviewer must verify the side-effect ledger before unfiltered regression execution. Preserve behavior assertions rather than skip tests. This reviewer did not run the unsafe baseline suite or read the clipboard/user credentials.

## Independently verified normative trace coverage

Each source below was read in the actual authority file, not inferred from the spec's trace table. All 15 R statements have supporting normative sources; applicable preservation requirements remain covered.

| Spec requirement | Verified authority and exact support | Implementable realization / planned verification |
|---|---|---|
| [R-001:144](<spec.md#L144>) | INT-009, DEC-029/030: main page, two setup/recording views ([state:584–601](<.hai/state.yaml#L584-L601>)) | F-001/003, UC-001/004, T-001/006/009; recording is a separate HUD, not main content replacement. |
| [R-002:145](<spec.md#L145>) | DEC-036: keep setup after completion, no idle/ready page ([state:617–621](<.hai/state.yaml#L617-L621>)) | [Readiness:109–113](<spec.md#L109-L113>), F-001/004, T-001/006. |
| [R-003:146](<spec.md#L146>) | DEC-032/035/042: approved visuals, HUD selection, committed references ([state:607–616](<.hai/state.yaml#L607-L616>), [645–649](<.hai/state.yaml#L645-L649>)) | [Visual rubric:188–195](<spec.md#L188-L195>), T-006, MV-001/002; DEC-043 correctly supersedes only the rendered CTA behavior. |
| [R-004:147](<spec.md#L147>) | DEC-037: genuine per-provider Test/Connected ([state:622–626](<.hai/state.yaml#L622-L626>)) | [Probe/freshness contracts:82–97](<spec.md#L82-L97>), F-002, UC-002/003, T-002/003/009. No credentials-as-proof or token-only Gemini success. |
| [R-005:148](<spec.md#L148>) | DEC-030/035: actual recording, non-activating HUD preserving focus/paste target ([state:597–601](<.hai/state.yaml#L597-L601>), [612–616](<.hai/state.yaml#L612-L616>)) | [Feedback/ordering:115–124](<spec.md#L115-L124>), F-003/004, T-004/005/006/009; MV-002 retains physical-focus residual. |
| [R-006:149](<spec.md#L149>) | DEC-038: window closes, dictation app/hotkey continues ([state:627–631](<.hai/state.yaml#L627-L631>)) | [Lifecycle:128](<spec.md#L128>), F-005, UC-005, T-008/009, MV-003. Quit is explicitly different. |
| [R-007:150](<spec.md#L150>) | DEC-039/040: start at login and show main window ([state:632–639](<.hai/state.yaml#L632-L639>)) | F-006, T-007/008/009, MV-005; production adapter rather than a checkbox-only success. |
| [R-008:151](<spec.md#L151>) | DEC-041: default on after setup, switchable in setup ([state:640–644](<.hai/state.yaml#L640-L644>)) | [Persistence:56–60](<spec.md#L56-L60>), [reconciliation:130–136](<spec.md#L130-L136>), F-006/007, UC-006/007, T-007/009. Explicit Off survives; failed disable never falsely displays actual Off. |
| [R-009:152](<spec.md#L152>) | INT-001, DEC-001..004: both interchangeable providers, persisted explicit selection, in-process ADC, verbatim dictation preservation ([state:391–414](<.hai/state.yaml#L391-L414>)) | Existing transcribe signature retained; pinned busy-session config and shutdown guards [spec:122–124](<spec.md#L122-L124>); T-003/004/010. DEC-004's current prompt/body remains under preservation regression coverage. |
| [R-010:153](<spec.md#L153>) | INT-003, DEC-010..015/017: paste, seed/prefill order, Vertex fields/default, selected visibility, bounded key width ([state:445–474](<.hai/state.yaml#L445-L474>), [479–482](<.hai/state.yaml#L479-L482>)) | [Editor:84–85](<spec.md#L84-L85>), F-001/002, T-001/006/010, MV-001; responder-chain/Edit/Undo compatibility explicitly preserved. |
| [R-011:154](<spec.md#L154>) | DEC-016: provider saves preserve sibling values ([state:475–478](<.hai/state.yaml#L475-L478>)) | [Persisted state:54–60](<spec.md#L54-L60>), T-001/010; SD-006 locally extends no-clobber behavior to the new login field. |
| [R-012:155](<spec.md#L155>) | INT-004, DEC-018/019: in-window requests, Input Monitoring, correct Accessibility pane/relaunch ([state:484–498](<.hai/state.yaml#L484-L498>)) | F-008, UC-009, T-001/006/010, MV-004. AX/PostEvent are not conflated, and stricter setup checklist does not ban existing poll/clipboard fallback. |
| [R-013:156](<spec.md#L156>) | INT-010/DEC-034: no Speak UI on either redesigned view ([state:657–673](<.hai/state.yaml#L657-L673>)) | [Scope:27–29](<spec.md#L27-L29>), UC-011, T-006/009; explicitly removes indirect Services-settings affordance. Does not claim DEC-033's release gate completed. |
| [R-014:157](<spec.md#L157>) | INT-005, DEC-020..022: setup/orientation document, retained troubleshooting, aligned user/agent docs ([state:500–518](<.hai/state.yaml#L500-L518>)) | T-011 and [M3:414](<spec.md#L414>); narrowly update behavior docs without rewriting the other intent's contract or claiming a release. |
| [R-015:158](<spec.md#L158>) | DEC-043, backed by H40's exact selection: non-actionable ready/hotkey hint, keep window open/right-Option trigger ([state:381–387](<.hai/state.yaml#L381-L387>), [651–655](<.hai/state.yaml#L651-L655>)) | F-009, UC-010, T-012 and actual-control T-006/009; explicit zero capture/close/output effects from clicking guidance. ESC-001 is resolved, not guessed. |

Additional dispositions checked:

- **DEC-031/042:** generation is historical, not new execution authority. [State OBS-005:869–876](<.hai/state.yaml#L869-L876>), [render prompts:3–5](<docs/ui-drafts/prompts.md#L3-L5>) and tracked files at reviewed HEAD corroborate the reference artifacts. Opened [setup](<docs/ui-drafts/01-setup-view.png>), [HUD](<docs/ui-drafts/02-recording-hud.png>) and [extra in-window comparison](<docs/ui-drafts/02b-recording-window.png>). The rubric faithfully selects grouped setup/HUD and rejects the comparison's Stop/Cancel/Esc controls. Historical prompts' third-state/CTA wording is not elevated over DEC-036/043.
- **Other records:** DEC-005..009, INT-007/008 and INS-001..006 are dispositioned as completed distribution/workflow context, not present review/install/release authority ([spec:32–33,160–165](<spec.md#L160-L165>)). INT-006/DEC-023..028, its unresolved short-selection question, and INT-010/DEC-033/ASM-008 packaging mechanism are explicitly outside this single-intent change. No unrelated behavior is authorized through an assumption.
- **Assumptions/SD ownership:** [spec:274–300](<spec.md#L274-L300>) keeps ASM-003 soft with an explicit consequence; other-intent assumptions remain out of scope. Research is factual only; ASM-007 is not recreated. SD-001..010 are bounded/reversible engineering choices with rationales: drafts/receipts, non-generating probes, revision identities, deduplicated checklist, metering, optional login persistence, read-only panel, installed/owned-legacy adapters, retirement, and offline seams. The CTA choice is correctly human DEC-043, not an SD preference.

## Buildability and verification adequacy

- **Real seams inspected:** [delegate:289–354](<Sources/superwhisper/AppDelegate.swift#L289-L354>) currently launches independent callback tasks and drops the controller on stop; [actor:153–310](<Sources/superwhisper/DictationController.swift#L153-L310>) has injectable capture/transcribe/output/clock/file boundaries but no meter/shutdown. The spec concretely addresses ordered input, busy-event rejection without replay, generation/session/sequence freshness, pinned configuration, stop-before-await, late-result suppression and owned cleanup. T-004/005/009 exercise these rather than status-string parsing.
- **Config/auth/permissions:** [atomic saves/schema:119–223](<Sources/superwhisper/Transcriber.swift#L119-L223>), [ADC refresh/cache:58–114](<Sources/superwhisper/VertexAuth.swift#L58-L114>), [current prompt/body](<Sources/superwhisper/GeminiTranscriber.swift#L19-L27>), [fallback eligibility](<Sources/superwhisper/AppState.swift#L80-L91>) and [pane mapping tests](<Tests/EchoTests/PermissionGuidanceTests.swift#L6-L68>) support the proposed small extensions. Request/result identities, dirty/reverted inputs, fresh ADC context/cache, validation errors/timeouts, secret sanitization and failed-save runtime stability have explicit contracts/tests.
- **HUD/lifecycle/login:** [current close termination](<Sources/superwhisper/AppDelegate.swift#L92-L94>), [existing speech panel's key eligibility](<Sources/superwhisper/UI/SpeechHudController.swift#L242-L253>) and [exact legacy LaunchAgent shape](<scripts/install_app.sh#L124-L148>) were read. The spec does not blindly copy those behaviors: it separates close/Quit, requires a non-key/non-main recording panel, checks legacy ownership, prevents duplicate registration and separates requested preference from observed OS status with serialized latest-request reconciliation.
- **Objective gates:** all required sections, F-001..009, UC-001..011 and T-001..012 exist with mappings. [T-006..012](<spec.md#L337-L347>) requires actual controls, actual adapter logic and reviewer-owned reducer→effect→validator→renderer integration, not mocked final booleans. [M1..M3 commands](<spec.md#L378-L421>) name executable suites and require discovered/executed nonzero counts, zero failures and isolated side effects. New catch blocks, weakened/deleted coverage and scope creep are expressly excluded. These are future implementation gates, not results claimed by this review.

## Review commands and results

Every project command used the execution root above as explicit cwd. Tool reads/globs/grep/image reads were likewise rooted there; installed skill/worktree-contract reads were the only instruction-file exception. The substantive shell commands executed were:

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
pwd
shasum -a 256 spec.md .hai/state.yaml
git status --short
git rev-parse HEAD
npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai/state.yaml
git branch --show-current
git diff --exit-code HEAD -- Sources Tests scripts Package.swift README.md AGENTS.md docs devlogs.md
git diff --cached --name-only
git ls-files -- docs/ui-drafts
git log -1 --format='%H %s' -- docs/ui-drafts
shasum -a 256 spec.md .hai/state.yaml docs/ui-drafts/01-setup-view.png docs/ui-drafts/02-recording-hud.png docs/ui-drafts/02b-recording-window.png docs/ui-drafts/prompts.md
stat -f '%Lp %N' spec.md .hai/state.yaml
```

Workspace verification, state validation and the two authority hashes were rechecked at completion, unchanged; final diagnostic blocks explicitly reported `[exit code: 0]`. The implementation/docs diff command returned zero with no diff. All four design-reference files are tracked at base/HEAD, whose latest reference commit is `6383933dd67055179ee30df315dbdf65ddbb3b18`.

Only this report was written. No spec/code/state/status edits, commits, provider calls, user credential/config/profile reads, login registration, microphone/audio/output/TCC operations or real personal-service execution were performed. Remaining warnings are disclosed evidence limits/prerequisites, not unresolved human decisions or specification blockers.
