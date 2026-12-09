"""Prints a channel's manifest, which installed apps read to find updates
(lib/services/app_update_service.dart) and install.sh to find the package.

  python3 tool/release_manifest.py dist --channel beta --build 1042 --origin https://downloads.example.com
"""
import argparse
import hashlib
import json
import pathlib
import re

p = argparse.ArgumentParser()
p.add_argument('dist', type=pathlib.Path)
p.add_argument('--channel', required=True)
p.add_argument('--build', type=int, required=True)
p.add_argument('--origin', required=True)
a = p.parse_args()
if not a.origin.startswith('https://'):
    p.error('--origin must be an https:// address (repository variable DOWNLOADS_ORIGIN)')

version = re.search(r'^version:\s*([0-9.]+)', pathlib.Path('pubspec.yaml').read_text(), re.M)[1]


def entry(pattern):
    files = sorted(a.dist.glob(pattern))
    if len(files) != 1:
        p.error(f'expected one {pattern} in {a.dist}, found {len(files)}')
    return {
        'url': f'{a.origin.rstrip("/")}/{a.channel}/{a.build}/{files[0].name}',
        'sha256': hashlib.sha256(files[0].read_bytes()).hexdigest(),
    }


print(json.dumps({
    'version': version,
    'build': a.build,
    'linux': entry('nexora-*-linux-x64.tar.gz'),
    'deb': entry('nexora_*_amd64.deb'),
    'windows': entry('nexora-*-setup.exe'),
}, indent=2))
