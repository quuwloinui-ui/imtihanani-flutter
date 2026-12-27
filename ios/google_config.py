"""Run before Flutter iOS builds, then with Runner.app to verify the archive."""
from pathlib import Path
import plistlib
import re
import sys

root = Path(__file__).resolve().parent
name = 'GoogleService-Info.plist'
config = plistlib.loads((root / 'Runner' / name).read_bytes())
scheme = config['REVERSED_CLIENT_ID']
if (config['BUNDLE_ID'] != 'com.imtihanani.app'
        or not re.fullmatch(r'com\.googleusercontent\.apps\.[A-Za-z0-9-]+', scheme)
        or scheme != '.'.join(reversed(config['CLIENT_ID'].split('.')))):
    raise SystemExit('Invalid iOS Google client or Runner bundle ID')
if len(sys.argv) == 1:
    (root / 'Flutter' / 'GoogleSignIn.xcconfig').write_text(
        f'REVERSED_CLIENT_ID = {scheme}\n')
else:
    app = Path(sys.argv[1])
    bundled = plistlib.loads((app / name).read_bytes())
    info = plistlib.loads((app / 'Info.plist').read_bytes())
    schemes = [s for item in info['CFBundleURLTypes'] for s in item['CFBundleURLSchemes']]
    if bundled != config or scheme not in schemes or info['CFBundleIdentifier'] != config['BUNDLE_ID']:
        raise SystemExit('Runner.app does not match the configured Google client')
