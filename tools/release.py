"""Builds the app to share (one APK) and, with --play, the bundle for Google Play, and checks both.

  python tools/release.py [--play]

An update installs over the old app, and keeps the progress, only while three things stay for ever as they are:
the name of the package, the key it is signed with, and a version code that only goes up
(the bundle gets one more than the APK; the next APK needs more than the last bundle, so raise it by 2). This stops when one of
them is not right. The key: C:/Users/Admin/keys/riyad-release.jks, read through app/android/key.properties. Nothing
of it is shown. Keep copies of both in two other places: without the key no update is ever possible again.
"""
import os
import re
import shutil
import subprocess
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(HERE, '../app')
OUT = 'C:/Users/Admin/Music/رياض الصالحين'
TOOLS = 'D:/Android/build-tools/36.0.0/'
JAVA = 'D:/Java/jdk-17'
PACKAGE = 'com.muhammedzain.riyad'
# Of the key that Google Play has for Riyad, and that signed every APK shared so far.
KEY = '46b1a0815e05f0de266775ef6e790cc102735e9b2b51bc564c793e9e41d4c673'
LOCAL = b'127.0.0.1:87'  # any of our ports

env = dict(os.environ, JAVA_HOME=JAVA)
env['ORG_GRADLE_PROJECT_kotlin.compiler.execution.strategy'] = 'in-process'


def run(*command, **more):
    r = subprocess.run(command, capture_output=True, text=True, encoding='utf8', errors='replace', **{'env': env, **more})
    if r.returncode:
        sys.exit(f'{os.path.basename(command[0])} failed\n{r.stdout[-1500:]}\n{r.stderr[-1500:]}')
    return r.stdout


version, code = re.search(r'^version: ([\d.]+)\+(\d+)', open(f'{APP}/pubspec.yaml', encoding='utf8').read(), re.M).groups()
# The only way to read a crash report of this build. Java and the compiler do not read Arabic folder names: everything is
# made and checked in the build folder, and copied out at the end.
symbols = f'{APP}/build/symbols/{version}+{code}'
os.makedirs(symbols, exist_ok=True)
small = ['--release', '--obfuscate', f'--split-debug-info={symbols}']


def flutter(*args):
    run('cmd', '/c', 'flutter', *args, *small, cwd=APP)


# ---- the APK to share: 64 and 32 bit phones in one file
flutter('build', 'apk', '--target-platform', 'android-arm64,android-arm')
built = f'{APP}/build/app/outputs/flutter-apk/app-release.apk'
work = f'{APP}/build/share'
os.makedirs(work, exist_ok=True)
with zipfile.ZipFile(built) as a, zipfile.ZipFile(f'{work}/1.apk', 'w') as b:
    for i in a.infolist():
        # A leftover for computers, which would keep the app from starting there; and the old signature.
        if i.filename.startswith('lib/x86') or re.match(r'META-INF/.*\.(SF|RSA|MF)$', i.filename):
            continue
        b.writestr(i, a.read(i), compresslevel=9)
run(TOOLS + 'zipalign.exe', '-f', '-z', '4', f'{work}/1.apk', f'{work}/2.apk')  # -z: packed as tightly as zip can

properties = dict(l.strip().split('=', 1) for l in open(f'{APP}/android/key.properties', encoding='utf8') if '=' in l)
signing = dict(env, KS=properties['storePassword'], KP=properties['keyPassword'])
share = f'{OUT}/apk/Riyad-us-Saliheen-{version}.apk'
jar = [f'{JAVA}/bin/java', '-jar', TOOLS + 'lib/apksigner.jar']
run(*jar, 'sign', '--ks', properties['storeFile'].replace('\\\\', '/').replace('\\:', ':'), '--ks-key-alias', properties['keyAlias'],
    '--ks-pass', 'env:KS', '--key-pass', 'env:KP', '--v4-signing-enabled', 'false', '--out', f'{work}/3.apk', f'{work}/2.apk', env=signing)

# ---- is it what it has to be?
certificates = run(*jar, 'verify', '--print-certs', f'{work}/3.apk')
badging = run(TOOLS + 'aapt2.exe', 'dump', 'badging', f'{work}/3.apk')
about = re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging).groups()
sdk = [re.search(rf"{k}:'(\d+)'", badging).group(1) for k in ('minSdkVersion', 'targetSdkVersion')]
with zipfile.ZipFile(f'{work}/3.apk') as a, zipfile.ZipFile(built) as b:
    abis = sorted({n.split('/')[1] for n in a.namelist() if n.startswith('lib/')})
    code_of = [a.read(f'lib/{abi}/libapp.so') for abi in abis]
    same = all(a.read(n) == b.read(n) for n in a.namelist() if not n.startswith('META-INF/'))
assert re.findall(r'certificate SHA-256 digest: (\w+)', certificates) == [KEY], 'signed with another key!'
assert about == (PACKAGE, code, version), about
assert abis == ['arm64-v8a', 'armeabi-v7a'], abis
assert same, 'the packing changed something'
assert not any(LOCAL in c for c in code_of), 'this is the build for tests with sound from the computer'
assert 'application-debuggable' not in badging
os.makedirs(f'{OUT}/apk', exist_ok=True)
shutil.copy(f'{work}/3.apk', share)  # older ones stay: people have them
shutil.copytree(symbols, f'{OUT}/symbols/{version}+{code}', dirs_exist_ok=True)
print(f'{share}\n  {os.path.getsize(share) / 1e6:.1f} MB (built: {os.path.getsize(built) / 1e6:.1f}), version {version} ({code}), Android API {sdk[0]} and newer, made for {sdk[1]}, {" + ".join(abis)}, the right key')

# ---- the bundle for Google Play
if '--play' in sys.argv:
    # One more than the shared APK: Play only updates an app over a lower code.
    code = int(code) + 1
    flutter('build', 'appbundle', f'--build-number={code}')
    bundle = f'{OUT}/play/Riyad-us-Saliheen-{version}-{code}.aab'
    os.makedirs(f'{OUT}/play', exist_ok=True)
    made = f'{APP}/build/app/outputs/bundle/release/app-release.aab'
    printed = run(f'{JAVA}/bin/keytool', '-printcert', '-jarfile', made)
    found = {f.replace(':', '').lower() for f in re.findall(r'SHA256: ([0-9A-F:]+)', printed)}
    assert KEY in found, 'signed with another key!'
    with zipfile.ZipFile(made) as a:
        assert not any(LOCAL in a.read(n) for n in a.namelist() if n.endswith('libapp.so'))
    shutil.copy(made, bundle)
    print(f'{bundle}\n  {os.path.getsize(bundle) / 1e6:.1f} MB (a phone fetches only its own part), the right key')
