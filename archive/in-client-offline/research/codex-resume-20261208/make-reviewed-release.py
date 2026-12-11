import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument('commit')
args = p.parse_args()
assert re.fullmatch(r'[0-9a-f]{40}', args.commit)
root = Path(__file__).resolve().parents[2]
assert root.name == 'starfall-offline'
def git(*parts):
    return subprocess.check_output(['git', *parts], cwd=root)
assert git('rev-parse', args.commit).decode().strip() == args.commit
output = root / 'build' / 'releases' / args.commit[:12]
assert output.resolve().is_relative_to((root / 'build' / 'releases').resolve())
output.mkdir(exist_ok=True)
paths = git('ls-tree', '-r', '--name-only', args.commit, '--', 'patches/lua').decode().splitlines()
paths = [s for s in paths if s.endswith('.lua') and s != 'patches/lua/LoginScriptList.lua']
paths.append('patches/offline.lua')
manifest = {'commit': args.commit, 'files': []}
for source in paths:
    data = git('show', args.commit + ':' + source)
    target = 'o' if source == 'patches/offline.lua' else 'lua/' + Path(source).name
    dest = output / target
    assert dest.resolve().is_relative_to(output.resolve())
    dest.parent.mkdir(exist_ok=True)
    if dest.exists():
        assert dest.read_bytes() == data, 'existing immutable artifact differs'
    else:
        dest.write_bytes(data)
    manifest['files'].append({'path': target, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
text = json.dumps(manifest, indent=2) + '\n'
dest = output / 'manifest.json'
if dest.exists():
    assert json.loads(dest.read_text(encoding='utf-8')) == manifest
else:
    dest.write_text(text, encoding='utf-8', newline='\n')
print('immutableRelease=' + args.commit + ' files=' + str(len(manifest['files'])) + ' bytes=' + str(sum(f['bytes'] for f in manifest['files'])))
