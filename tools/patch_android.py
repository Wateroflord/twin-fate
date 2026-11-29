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
