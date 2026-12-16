# Recording reliability

## Reproduce an early stop offline

Run from the repo root. The focused test drives the actual hotkey monitor, runtime,
recording actor, offscreen HUD and a temporary history store. Keyboard samples,
recorder, clock, transcription and insertion are injected. No native event is posted.

```sh
LOGGING_LEVEL=debug swift test --filter 'EchoTests.RecordingReliabilityTests/testMissingBothKeyCodesWhileOptionFlagStaysDown'
swift test --filter 'EchoTests.RecordingReliabilityTests'
swift build && swift test
```

Read the run's `logs/echo-test-runs/<UUID>/echo-tests-*.log` or use an absolute
`ECHO_TEST_ROOT` under this checkout's `logs/`. In the trace, `uptime_ms` measures
real process timing. The test advances the recorder clock directly. Use
`simulated_ms` and poll counts for the injected timeline.

1. Right Option goes down. Keep the aggregate Option flag set and provide no release event.
2. Return false for **both** Option key codes (61 and 58), including the final recheck.
3. After 23 polls the recorder is running. At poll 24 (nominally 840 ms at 35 ms per poll),
   the monitor emits up. The actor stops, the HUD hides and the partial recording reaches
   the transcription, history and insertion boundaries. Release is sent at simulated 3 s.
4. Compare with the control where only 58 remains down. That hold survives. A false
   release event primes the counter at one, so just three missing samples can also end a hold.

The release decision in [HotkeyMonitor.swift](../Sources/superwhisper/HotkeyMonitor.swift)
uses the two key states even when the modifier flag disagrees. The trace observes that
disagreement. A missing native release **must** still allow a genuine release through
polling. Preserve this control when fixing the early stop.

## Coverage of the 70 planned cases

New offline tests are in [RecordingReliabilityTests.swift](../Tests/EchoTests/RecordingReliabilityTests.swift).
Other suite names below refer to [Tests/EchoTests](../Tests/EchoTests/).
**Known failure** marks a reproduced defect. Each has a strict `XCTExpectFailure`
around one new assertion. Review the expected-failure lines even when XCTest exits
successfully. Remove the marker and retain the assertion when fixing that defect.

| Cases | Exercise | Coverage |
| --- | --- | --- |
| 01–04 | Hold 1, 5, 30 and 120 s | New simulated holds through runtime, HUD, output and history |
| 05–08 | Left-only samples during a right hold, then 1, 3 or 23 missed samples | HotkeyMonitorTests and new recovery controls |
| 09 | 24 missing samples with Option flag held | **Known failure** in the full offline path |
| 10 | False release event | Recovers on a held sample. **Known failure** with three missing samples |
| 11–13 | Duplicate down/up, missing release | HotkeyMonitorTests, DictationFeedbackTests and seeded sequences |
| 14–15 | Tap disabled, stale and duplicate input | New injected events. Real tap re-enabling needs a live check |
| 16–18 | Actor elapsed time 149 ms, 150 ms and immediate release | New boundary test. Physical hold duration also includes debounce effects |
| 19–21 | Failed start, interruption, missing audio | DictationFeedbackTests. Meter loss is traced and tested. Actual device interruption remains live |
| 22 | Zero bytes at an existing URL | **Known failure** in DictationBehavior. Empty audio proceeds to transcription |
| 23–24 | Silent container and unavailable meter | New PCM silence, late signal and AAC fixtures. Trace measures audio without rejecting silence |
| 25–27 | Cancel then reuse, busy press, hold through completion | MainPageRuntimeTests and new unchanged-provider control |
| 28–29 | Change provider during recording or transcription | MainPageIntegrationTests and MainPageRuntimeTests |
| 30 | Hold a rejected press across a pending provider switch | **Known failure** when a replacement monitor samples the same key |
| 31–32 | Refresh and close the setup window during capture | New refresh coverage and extended WindowLifecycleTests |
| 33–35 | Quit recording, quit while transcribing, late feedback | DictationFeedbackTests and WindowLifecycleTests |
| 36–38 | Right, left and both Options | HotkeyMonitorTests. Verify sided delivery physically |
| 39–44 | Delete, arrows, Shift, prior held key, Caps Lock and typing after release | HotkeyMonitorTests and MainPageRuntimeTests. Native shortcuts need physical checks |
| 45 | Release and quickly press again | New 0–5 poll gap sweep. Confirm physical timing live |
| 46–49 | Built-in, Magic, USB and Bluetooth keyboards | Live only |
| 50–53 | AirPods, disconnect, wake and unlock | Live only |
| 54–55 | Input Monitoring denied and CPU load | MainPageStateTests and MainPageIntegrationTests cover guidance. Real fallback and load remain live |
| 56–60 | TextEdit, Chrome, VS Code, Terminal and fullscreen | Live focus and insertion checks |
| 61–62 | OpenAI and Gemini | MainPageIntegrationTests drive both adapters with fixture HTTP. Live accuracy unverified |
| 63–65 | Network loss and retry, unavailable insertion, failed history write | New recovery test, MainPageIntegrationTests and DictationControllerBehaviorTests |
| 66 | 1,000 sequential recording cycles | New runtime test checks transitions, 1,000 unique history entries, output and cleanup calls |
| 67 | 10,000 keyboard sequences | New deterministic seeds 1–10,000. Each failure reports its seed and input parameters |
| 68 | 100 physical attempts | Live only |
| 69 | 10-minute hold | New virtual-time test. Real audio duration, memory and device stability remain live |
| 70 | Eight-hour session | Live only |

The randomized run varies poll/event starts and ends, duplicated events, right/left
samples, combos and dropouts of 0–23 polls or 0–2 polls following a false release.
The longer loss cases run separately. To replay a seed, narrow the loop in
`testTenThousandSeededKeyboardSequences` to that seed locally. These synthetic
counts do not estimate the frequency of a hardware failure.

## Live follow-up with permission

Use the same Mac, keyboard, input device, foreground app and permissions for each
build. Record the build identity and active backends. Keep the installed patch
intact until its identity is known. Use a signed build with the diagnostics and
set `LOGGING_LEVEL=debug` in its launch environment. The extra trace goes to
`~/logs/echo_diagnostics.log`. It records device type, timing, aggregate modifier
state, session IDs and audio metrics without ordinary key identities or transcript text.
Debug mode decodes the finalized recording before transcription, which can add latency.

Hold right Option alone for 10 seconds and speak a marker every two seconds.
Independently note the physical release time. Compare the last spoken marker,
HUD visibility, decoded duration, History and the actual text at the cursor.

- Early `hotkey_up` with `option_flag=true` points to conflicting key samples. Check
  `event_candidate`, the streak and the timing of the eventual native release.
- `hotkey_cancel` followed by `reason=cancel` indicates combo detection. Expect no transcription.
- `recording_meter` becoming unavailable, `active_at_stop=false` or short decoded audio
  warrants investigating the input device. Silence alone does not prove a device failed.
- A panel disappearing while the actor keeps recording warrants a display check.
  If audio is complete, inspect transcription and insertion separately.
