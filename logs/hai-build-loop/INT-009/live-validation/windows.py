
import CoreGraphics, json, sys
target = int(sys.argv[1])
out = []
for info in (CoreGraphics.CGWindowListCopyWindowInfo(CoreGraphics.kCGWindowListOptionAll, CoreGraphics.kCGNullWindowID) or []):
    if int(info.get('kCGWindowOwnerPID', -1)) == target:
        out.append({'id': int(info.get('kCGWindowNumber', 0)), 'name': str(info.get('kCGWindowName') or ''), 'layer': int(info.get('kCGWindowLayer', 0)), 'bounds': dict(info.get('kCGWindowBounds') or {}), 'onscreen': bool(info.get('kCGWindowIsOnscreen', False))})
print(json.dumps(out, indent=2))
