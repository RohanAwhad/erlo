# INT-009 supplemental live validation and PR authorization

## Human instruction — verbatim

> you can do a live integration/behaviour test and take screenshots and finally when you raise a pr, attach those

Source: current human conversation, session `session-1cc5b908-5351-4702-bc4f-c77e9f208886`, received during the M3 offline review on 2026-10-30. This separately authorizes live behavior validation, screenshots and raising a PR. It does not change the approved product requirements or retroactively turn offline fixtures into live evidence.

## Agent-selected reversible execution limits

- Current accepted source/binary provenance; no use of the older installed Echo as if it were this implementation.
- Distinct temporary app bundle identifier, owned profile/temp, scrubbed environment and path-confinement probe before launch. Explicit `launch_at_login:false`; no login toggle/Retry, installed-app replacement, certificate/keychain signing or installer.
- Ask before new/changed TCC/Automation/Screen Recording or login grants/settings. Read-only preflights do not grant permission.
- Start with missing credentials and no eligible recorder/monitor. Do not read personal shell profiles/config/ADC implicitly. Additional provider credentials/calls must be deliberately scoped; no bulk model sweep.
- Synthetic target/content only. Real output requires lossless in-memory clipboard preservation and guarded restoration; never publish clipboard contents or overwrite a newer unrelated copy.
- Capture only owned windows, inspect sanitized copies before publication, keep raw/private files out of Git/PR. No fabricated ready/connected/HUD state presented as live behavior.
- Actual next-login/restart, permission revocation, multi-display/Spaces and live calls not exercised remain explicitly NOT RUN. A blocked permission is not silently bypassed or labeled product success.
- PR is draft on the dedicated branch, with actual script/output and sanitized screenshot embeds; no merge, release or attribution footer.

## Frozen offline baseline

M3 independent review returned exact PASS at `2026-10-30T07:01:54Z`: 13/13 new named integration tests, full253/253, debug/release and all prescribed gates. Report SHA256 `30553aeacda798d6b2f8eb3e0bac55dcd22cee2f095d83cc21dfeeaf9d389349`. Its MV ledger is historical offline-scope evidence and stays immutable; this supplemental report will record any subsequently executed live checks separately.

The canonical state/spec hashes remain unchanged. Permission/publication authorization is recorded operationally here; it does not silently edit human-approved YAML intent status or relax any implementation gate.
