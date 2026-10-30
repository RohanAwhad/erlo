# Pending sequential login review notes

Observed while helper writers active; NOT a final review or gate result. Builder has not changed either login file.

- Native SDK SMAppService.h (Xcode installed SDK) lines250–270 supports statusForLegacyPlist(at:) since macOS13 for detecting user disablement. Native-only observation is a defensible minimal local seam; no real OS query performed. load/unload -w is production-only behind injected command boundary; stale native status must produce visible nonconfirmation, never assume operation succeeded.
- Final join must reconcile removed legacyStatus/parseDisabledServices/userID APIs with remaining tests and confirm both helper finals.
- Check policy enabled→queued Off→old enable completion→Off persistence failure: ensure latest desired remains Off and actual observed status is refreshed/read-only (not a false Off from an old observation). Stale completions must not replace newer request identity.
- Check native legacy .unknown with no plist: do not silently register mainApp when a pre-existing legacy state cannot be determined.
- Native status documents approval/registration eligibility; load/unload -w writes durable launchd Disabled overrides. Native approval alone may not reflect the adapter's durable unload override. Sequential review must prevent false enabled when owned plist Disabled=true or OS print-disabled override=true while native approval remains enabled. A minimal native-status AND read-only injected launchctl print-disabled combination is preferable to treating either plist presence or override alone as proof of enabled. No live command needed/authorized; parse actual expected output shape via fake boundary and fail transparently on unavailable/unparseable observation.
- No test/build/formatter/generator process started during overlap; final builder sequential diff review + compiler/tests still required.
