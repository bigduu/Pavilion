#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' 0
mkdir "$fixture/bin" "$fixture/tmp"
export FIXTURE="$fixture" PATH="$fixture/bin:$PATH" TMPDIR="$fixture/tmp" HOME="$fixture"

cat > "$fixture/bin/uname" <<'EOF'
#!/bin/sh
case "$1" in
  -s) echo Linux ;;
  -m) echo "${TEST_ARCH:-x86_64}" ;;
esac
EOF
cat > "$fixture/bin/id" <<'EOF'
#!/bin/sh
echo 1000
EOF
cat > "$fixture/bin/curl" <<'EOF'
#!/bin/sh
set -eu
while [ "$1" != --output ]; do shift; done
if [ "$2" = /dev/null ]; then
  test "$3" = --write-out
  test "$4" = '%{redirect_url}'
  test "$5" = https://github.com/bigduu/Bodhi-AI/releases/latest/download/bodhi-release-v4.json
  printf '%s' "${TEST_LATEST-https://github.com/bigduu/Bodhi-AI/releases/download/app-v$TEST_VERSION/bodhi-release-v4.json}"
  exit 0
fi
case "$3" in
  "https://github.com/bigduu/Bodhi-AI/releases/download/app-v$TEST_VERSION/bodhi-release-v4.json")
    cp "$FIXTURE/release.json" "$2"
    ;;
  "$ASSET_URL")
    touch "$FIXTURE/downloaded"
    cp "$FIXTURE/package" "$2"
    ;;
  *) exit 1 ;;
esac
EOF
cat > "$fixture/bin/dpkg-deb" <<'EOF'
#!/bin/sh
case "$3" in
  Package) echo bodhi-ai ;;
  Architecture) echo "${TEST_PACKAGE_ARCH:-amd64}" ;;
  Version) echo "$TEST_VERSION" ;;
  *) exit 1 ;;
esac
EOF
cat > "$fixture/bin/dpkg-query" <<'EOF'
#!/bin/sh
if [ -e "$FIXTURE/apt-called" ]; then
  echo "installed $TEST_VERSION"
elif [ -n "${TEST_INSTALLED:-}" ]; then
  echo "installed $TEST_INSTALLED"
else
  exit 1
fi
EOF
cat > "$fixture/bin/sudo" <<'EOF'
#!/bin/sh
set -eu
test "$#" -eq 4
test "$1" = --
test "$2" = apt-get
test "$3" = install
cmp "$4" "$FIXTURE/package"
touch "$FIXTURE/apt-called"
EOF
printf '#!/bin/sh\nexit 1\n' > "$fixture/bin/apt-get"
chmod +x "$fixture/bin/"*
printf 'Bodhi test installer bytes\n' > "$fixture/package"
checksum=$(sha256sum < "$fixture/package")
export TEST_VERSION=2026.11.16
asset="Bodhi.AI_${TEST_VERSION}_amd64.deb"
url=https://github.com/bigduu/Bodhi-AI/releases/download/app-v$TEST_VERSION/$asset
export ASSET="$asset" ASSET_URL="$url" CHECKSUM="${checksum%% *}"

metadata() {
  python3 - "$1" > "$fixture/release.json" <<'PY'
import json
import os
import sys

case = sys.argv[1]
asset = {
    "name": os.environ["ASSET"],
    "state": "uploaded",
    "digest": "sha256:" + os.environ["CHECKSUM"],
}
release = {
    "schemaVersion": 4,
    "kind": "bodhi-original-installers",
    "reservation": {"repository": "bigduu/Bodhi-AI", "version": os.environ["TEST_VERSION"]},
    "assets": [asset],
}
if case == "missing":
    release["assets"] = []
elif case == "duplicate":
    release["assets"].append(asset)
elif case == "wrong_repo":
    release["reservation"]["repository"] = "other/Bodhi-AI"
elif case == "wrong_version":
    release["reservation"]["version"] = "2026.11.15"
elif case == "wrong_schema":
    release["schemaVersion"] = 3
elif case == "wrong_kind":
    release["kind"] = "other"
elif case == "pending":
    asset["state"] = "pending"
elif case == "missing_digest":
    del asset["digest"]
elif case == "checksum":
    asset["digest"] = "sha256:" + "0" * 64
print(json.dumps(release))
PY
}

# Attach a terminal for the sudo prompt while keeping the installer on stdin.
export INSTALL_SOURCE="$root/public/install.sh"
run_installer() {
  # The PTY child expands INSTALL_SOURCE after it inherits the environment.
  # shellcheck disable=SC2016
  script -q -e -c '/bin/sh < "$INSTALL_SOURCE"' /dev/null </dev/null
}

assert_clean() {
  test -z "$(find "$TMPDIR" -mindepth 1 -print -quit)"
}

metadata valid
run_installer > "$fixture/out"
grep -q "Installed Bodhi $TEST_VERSION" "$fixture/out"
test -e "$fixture/apt-called"
assert_clean
rm "$fixture/apt-called"

# A second invocation upgrades older packages, skips equal or newer ones.
TEST_INSTALLED=2026.11.9 run_installer > "$fixture/out"
test -e "$fixture/apt-called"
rm "$fixture/apt-called" "$fixture/downloaded"
for installed in "$TEST_VERSION" 2026.11.17 2027.1.1; do
  TEST_INSTALLED=$installed run_installer > "$fixture/out"
  grep -q "Bodhi $installed is already installed" "$fixture/out"
  test ! -e "$fixture/downloaded"
  test ! -e "$fixture/apt-called"
  assert_clean
done

metadata checksum
if run_installer > "$fixture/out" 2>&1; then
  printf 'Installer accepted a checksum mismatch\n' >&2
  exit 1
fi
grep -q 'SHA-256 mismatch' "$fixture/out"
test ! -e "$fixture/apt-called"
assert_clean

metadata valid
if TEST_PACKAGE_ARCH=arm64 run_installer > "$fixture/out" 2>&1; then
  printf 'Installer accepted the wrong DEB architecture\n' >&2
  exit 1
fi
grep -q 'architecture or version' "$fixture/out"
test ! -e "$fixture/apt-called"
assert_clean

for invalid in '' 'https://other.example/releases/download/app-v2026.11.16/bodhi-release-v4.json' \
  'https://github.com/bigduu/Bodhi-AI/releases/download/app-v2026.11.16-beta/bodhi-release-v4.json' \
  'https://github.com/bigduu/Bodhi-AI/releases/download/app-v2026.11.16/other'; do
  rm -f "$fixture/downloaded"
  if TEST_LATEST="$invalid" run_installer > "$fixture/out" 2>&1; then
    printf 'Installer accepted an invalid latest redirect\n' >&2
    exit 1
  fi
  grep -q 'valid Bodhi release version' "$fixture/out"
  test ! -e "$fixture/downloaded"
  assert_clean
done

for invalid in missing duplicate wrong_repo wrong_version wrong_schema wrong_kind pending missing_digest; do
  metadata "$invalid"
  rm -f "$fixture/downloaded"
  if run_installer > "$fixture/out" 2>&1; then
    printf 'Installer accepted the %s release fixture\n' "$invalid" >&2
    exit 1
  fi
  test ! -e "$fixture/downloaded"
  test ! -e "$fixture/apt-called"
  assert_clean
done

metadata valid
if TEST_ARCH=aarch64 run_installer > "$fixture/out" 2>&1; then
  printf 'Installer accepted an unsupported architecture\n' >&2
  exit 1
fi
grep -q 'requires Linux x64' "$fixture/out"
test ! -e "$fixture/downloaded"

if sed '/^  main /q' "$INSTALL_SOURCE" | /bin/sh > "$fixture/out" 2>&1; then
  printf 'Installer accepted a truncated script\n' >&2
  exit 1
fi
test ! -e "$fixture/downloaded"
printf 'Bodhi installer release selection, installation and failure checks passed.\n'

sh "$root/scripts/test-install-macos.sh"
