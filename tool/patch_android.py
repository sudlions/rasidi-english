"""يعدّل ملفات أندرويد التي يولّدها flutter create: اسم التطبيق وصلاحية محرك النطق."""
import re, pathlib
m = pathlib.Path("android/app/src/main/AndroidManifest.xml")
s = m.read_text(encoding="utf-8")
s = re.sub(r'android:label="[^"]*"', 'android:label="رصيدي"', s)
tts = '<intent>\n            <action android:name="android.intent.action.TTS_SERVICE" />\n        </intent>'
if "TTS_SERVICE" not in s:
    if "<queries>" in s:
        s = s.replace("<queries>", "<queries>\n        " + tts, 1)
    else:
        s = s.replace("</manifest>", "    <queries>\n        " + tts + "\n    </queries>\n</manifest>")
m.write_text(s, encoding="utf-8")
print(s)
