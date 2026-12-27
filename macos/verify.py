"""Check Finder metadata on the final, read-only disk image."""
import plistlib
import sys
from pathlib import Path

from ds_store import DSStore

volume = Path(sys.argv[1])
app = volume / 'Moilang.app/Contents'
info = plistlib.loads((app / 'Info.plist').read_bytes())
version, build = sys.argv[2:]
if (info['CFBundleShortVersionString'] != version.split('-')[0]
        or info['CFBundleVersion'] != build
        or info['MoilangSDKVersion'] != version
        or (app / 'Resources/moi/VERSION').read_text().strip() != 'moi' + version):
    raise ValueError('Inconsistent SDK version in mounted app')
icon = (app / 'Resources' / info['CFBundleIconFile']).read_bytes()
if not icon.startswith(b'icns') or (volume / '.VolumeIcon.icns').read_bytes() != icon:
    raise ValueError('Application and volume must use the Moi icon')
if (volume / 'Applications').readlink() != Path('/Applications'):
    raise ValueError('Incorrect Applications alias')
if not (volume / '.background.tiff').is_file():
    raise ValueError('Missing Retina background')
with DSStore.open(str(volume / '.DS_Store'), 'r') as db:
    window = db['.']['bwsp']
    view = db['.']['icvp']
    if window['ShowToolbar'] or '680, 420' not in window['WindowBounds']:
        raise ValueError('Unexpected Finder window layout')
    if view['backgroundType'] != 2 or not view['backgroundImageAlias'] or view['iconSize'] != 112:
        raise ValueError('Unexpected Finder icon view')
    for name, center in [('Moilang.app', (166, 188)), ('Applications', (514, 188))]:
        if tuple(db[name]['Iloc']) != center:
            raise ValueError(f'Incorrect position for {name}')
print('Verified Moilang icon, Finder layout and Applications shortcut')
