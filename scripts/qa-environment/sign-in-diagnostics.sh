#!/bin/bash
#
# DEBUG: prints what $ANDROID_SERIAL shows after a failed sign-in (window on top, texts, crashes, a
# small screenshot in base64), for who only has the log of the run. Never fails.
#
export ANDROID_SERIAL="${ANDROID_SERIAL:?}"
PACKAGE="${1:?the package of the app}"
section() { echo "--- $*"; }

# First, before anything below changes the screen
SHOT="$(mktemp)"
adb exec-out screencap >"$SHOT" 2>/dev/null

section "app process"
adb shell pidof "$PACKAGE" || echo "$PACKAGE is not running"
section "window on top"
adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp|KeyguardShowing' | sort -u | head -8
section "load (host, device), device memory"
cut -d' ' -f1-3 /proc/loadavg 2>/dev/null; nproc 2>/dev/null
adb shell 'cat /proc/loadavg; uptime; head -3 /proc/meminfo'
section "device"
adb shell 'getprop ro.build.version.release; getprop ro.product.cpu.abi; getprop persist.sys.locale; wm size'
section "texts on screen"
adb shell am force-stop dev.mobile.maestro.test >/dev/null 2>&1
adb shell am force-stop dev.mobile.maestro >/dev/null 2>&1
adb shell uiautomator dump /data/local/tmp/ui.xml 2>&1 | head -2
adb shell cat /data/local/tmp/ui.xml 2>/dev/null | grep -oE '(package|text|content-desc)="[^"]+"' | sort -u | head -40
section "crashes"
adb logcat -b crash -d -t 60 2>/dev/null | cut -c1-240
section "ANR, Flutter"
adb logcat -d 2>/dev/null | grep -E 'ANR in|flutter |Displayed .*teammail|am_crash|lowmemorykiller.*teammail' | tail -40 | cut -c1-240
section "screenshot, 1/4 scale, PNG in base64"
python3 - "$SHOT" <<'PY'
import base64, struct, sys, zlib
raw = open(sys.argv[1], "rb").read()
if len(raw) < 16:
    sys.exit("no screenshot")
w, h = struct.unpack("<II", raw[:8])
px, step = raw[len(raw) - w * h * 4:], 4
rows = b""
for y in range(0, h - step + 1, step):
    line = px[y * w * 4:(y + 1) * w * 4]
    rows += b"\0" + bytes(line[x * 4 + 1] & 0xF0 for x in range(0, w - step + 1, step))  # green, 4 bits: grey is enough
chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w // step, h // step, 8, 0, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
text = base64.b64encode(png).decode()
for i in range(0, len(text), 200):
    print("PNG64:" + text[i:i + 200])
PY
rm -f "$SHOT"
exit 0
