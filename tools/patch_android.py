"""Настраивает сгенерированный Android-проект: название, альбомная ориентация, полноэкранный режим."""
import pathlib
import re

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text(encoding="utf-8")
text = re.sub(r'android:label="[^"]*"', 'android:label="Twin Fate"', text, count=1)
if "screenOrientation" not in text:
    text = text.replace(
        'android:name=".MainActivity"',
        'android:name=".MainActivity"\n            android:screenOrientation="sensorLandscape"',
        1,
    )
manifest.write_text(text, encoding="utf-8")
print(text)

# Тёмный экран запуска вместо белого (и на Android 12+ тоже — через тёмную тему запуска).
res = pathlib.Path("android/app/src/main/res")
dark = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <item><color android:color="#FF0E1220" /></item>\n'
    '</layer-list>\n'
)
for d in ("drawable", "drawable-v21"):
    f = res / d / "launch_background.xml"
    if f.exists():
        f.write_text(dark, encoding="utf-8")
for d in ("values", "values-night"):
    f = res / d / "styles.xml"
    if f.exists():
        t = f.read_text(encoding="utf-8")
        t = t.replace("@android:style/Theme.Light.NoTitleBar", "@android:style/Theme.Black.NoTitleBar")
        f.write_text(t, encoding="utf-8")
