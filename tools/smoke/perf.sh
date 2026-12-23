#!/bin/bash
# Ставит APK с замером скорости и ждёт итогов; без скриншотов, чтобы не мешать кадрам.
set +e
APK=$1
PKG=com.winter.twin_fate
mkdir -p out
adb install -r "$APK" > out/install.txt 2>&1 || { cat out/install.txt; exit 1; }
adb shell wm size 592x1280
adb shell wm density 240
sleep 10
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity > out/start.txt 2>&1 || adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
for i in $(seq 1 90); do
  sleep 5
  adb logcat -d -s flutter:I | grep -q "SMOKE DONE\|SMOKE FAIL" && break
  [ -n "$(adb shell pidof $PKG)" ] || { echo "приложение упало"; break; }
done
adb exec-out screencap -p > out/last.png
adb logcat -d -s flutter:V AndroidRuntime:E > out/logcat.txt
grep "SMOKE" out/logcat.txt
grep -q "SMOKE DONE" out/logcat.txt && exit 0
exit 1
