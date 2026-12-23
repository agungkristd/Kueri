#!/bin/sh
# Builds a self-contained universal Kueri-<version>.dmg for people who don't build from source.
# The Homebrew libraries (libpq, OpenSSL, Kerberos) and the PostgreSQL client tools
# (pg_dump, pg_restore, psql) are copied into the app, so nothing else needs installing.
# Runs on an Intel Mac: the Intel slice comes from the local Homebrew, the Apple silicon slice
# from Homebrew's arm64 bottles, downloaded once into tmp/arm64 (ignored by git).
set -e
cd "$(dirname "$0")"
# The arm64 bottles are pinned in arm64-bottles.txt (formula, version, sha256, url), so a download
# is checked against a value that lives in this repository. `./package.sh --update-bottles` rewrites
# that file from the Homebrew API; review the diff, then commit it.
LOCK=arm64-bottles.txt
if [ "$1" = "--update-bottles" ]; then
  for f in libpq openssl@4 krb5 readline; do
    curl -sfL "https://formulae.brew.sh/api/formula/$f.json" | python3 -c '
import json, sys
d = json.load(sys.stdin); b = d["bottle"]["stable"]["files"]["arm64_sequoia"]
ver = d["versions"]["stable"] + ("_%d" % d["revision"] if d["revision"] else "")
print(d["name"], ver, b["sha256"], b["url"])'
  done > "$LOCK"
  cat "$LOCK"; exit 0
fi
./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Kueri.app/Contents/Info.plist)
APP=Kueri.app
PQ=$(brew --prefix libpq 2>/dev/null || echo /usr/local/opt/libpq)

ARM=tmp/arm64
mkdir -p "$ARM"
while read -r f ver sha url; do
  case "$url" in https://ghcr.io/v2/homebrew/core/*) ;; *) echo "unexpected bottle url: $url" >&2; exit 1;; esac
  tgz="$ARM/$f-$ver.tar.gz"
  [ -f "$tgz" ] || curl -sfL --proto '=https' -H "Authorization: Bearer QQ==" "$url" -o "$tgz"
  echo "$sha  $tgz" | shasum -a 256 -c - >/dev/null   # on every run, cached archive included
  # Extracted fresh on every run: only the archive is checksummed, so a cached tree is not trusted.
  # Bottles ship read-only directories, hence the chmod before rm.
  [ -d "$ARM/$f" ] && chmod -R u+w "$ARM/$f" && rm -rf "$ARM/$f"
  tar xzf "$tgz" -C "$ARM"
done < "$LOCK"
APQ="$ARM/libpq/$(awk '$1 == "libpq" { print $2 }' "$LOCK")"; ASSL="$ARM/openssl@4/$(awk '$1 == "openssl@4" { print $2 }' "$LOCK")"
# Homebrew stopped publishing Intel bottles, so the Intel slice (local Homebrew) can lag behind.
echo "libpq: Intel $("$PQ/bin/pg_dump" --version | awk '{ print $NF }'), arm64 $(basename "$APQ")"
swift build -c release --arch arm64 --build-path .build/arm64 -Xcc -I"$APQ/include" -Xlinker -L"$APQ/lib" -Xcc -I"$ASSL/include" -Xlinker -L"$ASSL/lib"
lipo -create .build/release/Kueri .build/arm64/arm64-apple-macosx/release/Kueri -output "$APP/Contents/MacOS/Kueri"

mkdir -p "$APP/Contents/Frameworks" "$APP/Contents/Helpers"
for t in pg_dump pg_restore psql; do lipo -create "$PQ/bin/$t" "$APQ/bin/$t" -output "$APP/Contents/Helpers/$t"; done

# Copy every non-system library the app and helpers load (recursively) into Frameworks and
# point all references at @rpath, so the bundle never looks in /usr/local or /opt/homebrew.
# A library both slices need is joined with lipo; one only the arm64 slice loads (readline for
# psql, OpenSSL 4) stays arm64-only, which dyld never looks at on Intel.
python3 - "$APP" "$ARM" <<'PY'
import glob, os, subprocess, sys
app, arm = sys.argv[1], sys.argv[2]
fw = os.path.join(app, "Contents/Frameworks")
bins = [os.path.join(app, "Contents/MacOS/Kueri")] + [os.path.join(app, "Contents/Helpers", f) for f in os.listdir(os.path.join(app, "Contents/Helpers"))]
# Bottles are relocatable: their load commands carry @@HOMEBREW_PREFIX@@ / @@HOMEBREW_CELLAR@@.
armlibs = {os.path.basename(p): os.path.realpath(p) for p in glob.glob(os.path.join(arm, "*/*/lib/*.dylib"))}

def deps(path):
    out = subprocess.run(["otool", "-arch", "all", "-L", path], capture_output=True, text=True, check=True).stdout.splitlines()
    return sorted({l.strip().split(" (")[0] for l in out if l.startswith("\t") and l.strip().startswith(("/usr/local/", "/opt/homebrew/", "@@HOMEBREW_"))})

def source(d):
    return armlibs[os.path.basename(d)] if d.startswith("@@HOMEBREW_") else os.path.realpath(d)

todo, copied = list(bins), {}
while todo:
    f = todo.pop()
    for d in deps(f):
        name = os.path.basename(d)
        if name not in copied:
            dst = os.path.join(fw, name)
            srcs = sorted({source(x) for x in deps(f) if os.path.basename(x) == name})
            subprocess.run(["lipo", "-create", *srcs, "-output", dst], check=True)
            os.chmod(dst, 0o755)
            copied[name] = dst
            todo.append(dst)

def tool(*a): subprocess.run(["install_name_tool", *a], check=True, capture_output=True)
for f in bins + list(copied.values()):
    for d in deps(f):
        tool("-change", d, "@rpath/" + os.path.basename(d), f)
    if f in copied.values():
        tool("-id", "@rpath/" + os.path.basename(f), f)
        tool("-add_rpath", "@loader_path", f)
    else:
        tool("-add_rpath", "@executable_path/../Frameworks", f)
left = [f for f in bins + list(copied.values()) if deps(f)]
if left: sys.exit("still linked to Homebrew: " + ", ".join(left))
print("bundled:", ", ".join(sorted(copied)))
for f in bins + list(copied.values()):
    print(" ", os.path.basename(f), subprocess.run(["lipo", "-archs", f], capture_output=True, text=True, check=True).stdout.strip())
PY

# License texts of everything bundled (their licenses require them with redistribution).
SSL=$(brew --prefix openssl@3 2>/dev/null || echo /usr/local/opt/openssl@3)
KRB=$(brew --prefix krb5 2>/dev/null || echo /usr/local/opt/krb5)
L="$APP/Contents/Resources/Licenses"
mkdir -p "$L"
cp LICENSE "$L/Kueri-LICENSE.txt"
cp THIRD_PARTY_NOTICES.md "$L/"
cp "$PQ/COPYRIGHT" "$L/PostgreSQL-libpq-COPYRIGHT.txt"
cp "$SSL/LICENSE.txt" "$L/OpenSSL-LICENSE.txt"
cp "$KRB/NOTICE" "$L/MIT-Kerberos-NOTICE.txt"
cp "$ARM/readline/$(awk '$1 == "readline" { print $2 }' "$LOCK")/COPYING" "$L/GNU-Readline-COPYING.txt"

# Inner code first, then the app, with the same identity build.sh used (see README for opening a
# downloaded copy: it isn't notarized).
SIGN=${KUERI_SIGN_IDENTITY:-$(security find-identity -p codesigning 2>/dev/null | grep -q '"Kueri Local Signing"' && echo "Kueri Local Signing" || echo -)}
codesign -s "$SIGN" --force "$APP/Contents/Frameworks/"*.dylib "$APP/Contents/Helpers/"*
codesign -s "$SIGN" --force "$APP"
"$APP/Contents/Helpers/psql" --version >/dev/null

STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "Kueri-$VERSION.dmg"
hdiutil create -quiet -volname "Kueri $VERSION" -srcfolder "$STAGE" -format UDZO "Kueri-$VERSION.dmg"
rm -rf "$STAGE"
echo "Packaged $(pwd)/Kueri-$VERSION.dmg ($(du -h "Kueri-$VERSION.dmg" | cut -f1))"
