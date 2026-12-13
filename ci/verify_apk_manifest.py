"""Validate apkanalyzer's dump of a packaged, signed LingoForge APK."""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

manifest = ET.parse(sys.argv[1]).getroot()
abi = {'armeabi-v7a': 1, 'arm64-v8a': 2, 'x86_64': 4}[sys.argv[2]]
name, build = re.search(r'^version:\s*([^+\s]+)\+(\d+)', Path(sys.argv[3]).read_text(), re.M).groups()
a = '{http://schemas.android.com/apk/res/android}'
assert manifest.attrib['package'] == 'com.example.lingoforge_flutter', 'Package changed'
assert manifest.attrib[a+'versionName'] == name, 'Version name mismatch'
assert int(manifest.attrib[a+'versionCode']) == abi * 1000 + int(build), 'ABI version code mismatch'
permissions = {p.attrib.get(a+'name') for p in manifest.findall('uses-permission')}
for permission in ('INTERNET', 'RECORD_AUDIO', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED'):
    assert 'android.permission.'+permission in permissions, f'Missing {permission}'
app = manifest.find('application')
assert app.attrib.get(a+'label') == 'LingoForge', 'App label mismatch'
receivers = {r.attrib.get(a+'name'): r for r in app.findall('receiver')}
prefix = 'com.dexterous.flutterlocalnotifications.'
boot = receivers[prefix+'ScheduledNotificationBootReceiver']
assert boot.attrib.get(a+'exported') == 'false', 'Boot receiver must not be exported'
assert prefix+'ScheduledNotificationReceiver' in receivers, 'Missing reminder receiver'
actions = {r.attrib.get(a+'name') for r in boot.findall('./intent-filter/action')}
assert {'android.intent.action.BOOT_COMPLETED', 'android.intent.action.MY_PACKAGE_REPLACED'} <= actions, 'Missing reboot/update actions'
assert not any(r.endswith('.TodaysWordWidget') for r in receivers), 'Deferred widget registered'
print(f'Packaged manifest verified: {sys.argv[2]} {name} ({abi * 1000 + int(build)}), INTERNET and boot/update receiver present')
