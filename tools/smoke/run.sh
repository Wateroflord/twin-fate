#!/bin/bash
# Ставит APK с автопилотом, делает скриншоты каждые 4 секунды, собирает лог.
set +e
APK=$1
PKG=com.winter.twin_fate
mkdir -p out
adb install -r "$APK" > out/install.txt 2>&1 || { cat out/install.txt; exit 1; }
# экран как у обычного телефона 20:9 (853×394 в горизонтальном положении)
adb shell wm size 592x1280
adb shell wm density 240
sleep 2
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in $(seq -w 1 520); do
  sleep 4
  adb exec-out screencap -p > "out/shot_$i.png"
  if adb logcat -d -s flutter:I | grep -q "SMOKE DONE\|SMOKE FAIL"; then
    sleep 2
    adb exec-out screencap -p > "out/shot_${i}b.png"
    break
  fi
  [ -n "$(adb shell pidof $PKG)" ] || { echo "приложение упало"; break; }
done
adb logcat -d -s flutter:V AndroidRuntime:E > out/logcat.txt
adb logcat -d > out/logcat_full.txt
# уменьшить скриншоты, если есть ImageMagick
if command -v mogrify >/dev/null; then mogrify -resize 50% out/*.png; fi
grep -q "SMOKE DONE" out/logcat.txt && exit 0
exit 1
