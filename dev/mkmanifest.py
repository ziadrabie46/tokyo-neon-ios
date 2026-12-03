# Writes Game/manifest.json: the game build number + size/sha1 of every shipped file.
# The apps compare it with the one published on the gh-pages branch to update themselves in-game.
import hashlib, json, os, re
R = os.path.dirname(os.path.abspath(__file__)) + '/../'
G = R + 'Game/'
gr = open(R + 'android/app/build.gradle').read()
build = int(re.search(r'versionCode\s+(\d+)', gr).group(1))
name = re.search(r"versionName\s+'([^']+)'", gr).group(1)
native = int(open(R + 'dev/NATIVE_MIN').read().strip())
SKIP = {'test.html', 'trailer.html', 'wtest.html', 'manifest.json'}
files = {}
for d, ds, fs in os.walk(G):
    ds[:] = [x for x in ds if not x.startswith('.') and x != '_kit']
    for f in fs:
        if f.startswith('.'): continue
        rel = os.path.relpath(os.path.join(d, f), G).replace('\\', '/')
        if rel in SKIP: continue
        b = open(os.path.join(d, f), 'rb').read()
        files[rel] = {'s': len(b), 'h': hashlib.sha1(b).hexdigest()}
json.dump({'build': build, 'name': name, 'minNative': native, 'files': dict(sorted(files.items()))}, open(G + 'manifest.json', 'w'), separators=(',', ':'))
print('manifest', build, name, len(files), 'files')
