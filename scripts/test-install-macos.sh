#!/bin/sh
# Exercise macOS decisions and replacement under Linux CI using private bundles.
set -eu
root=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' 0
sed '/^# The closing parenthesis/,$d' "$root/public/install.sh" > "$fixture/functions"
# shellcheck disable=SC1091
. "$fixture/functions"

install_dir=$fixture/Applications
destination="$install_dir/Bodhi AI.app"
installed=2026.12.9
version=2026.12.13
mkdir -p "$destination"
printf '%s\n' "$installed" > "$destination/version"
app_version() { cat "$1/version"; }

needs_upgrade 2026.12.9 2026.12.13
! needs_upgrade 2026.12.13 2026.12.13 || exit 1
! needs_upgrade 2027.1.1 2026.12.13 || exit 1

# Emulate BSD mv, failing only the move that publishes the staged app.
mv() {
  test "$1" = -hn
  shift
  if [ "$1" = "$staged_app" ] && [ "$inject_failure" = yes ]; then return 1; fi
  command mv -n "$@"
}
replace() (
  trap cleanup 0
  inject_failure=$1
  stage_dir=$(mktemp -d "$install_dir/.bodhi-install.XXXXXXXX")
  staged_app="$stage_dir/Bodhi AI.app"
  mkdir "$staged_app"
  echo "$version" > "$staged_app/version"
  commit_macos
)

# Execute failures in a separate shell with errexit active, outside an if.
set +e
( set -e; replace yes )
result=$?
set -e
test "$result" != 0
test "$(app_version "$destination")" = "$installed"
test ! -e "$install_dir/.bodhi-install.lock"
replace no
test "$(app_version "$destination")" = "$version"
test -z "$(find "$install_dir" -name '.bodhi-*' -print -quit)"

# Ownership requires a link to this exact bundle. A stale tap cannot claim success.
mkdir -p "$fixture/Caskroom/bodhi/$installed"
brew() {
  case "$*" in
    --caskroom) echo "$fixture/Caskroom" ;;
    'update --quiet') touch "$fixture/refreshed" ;;
    'upgrade --cask bigduu/tap/bodhi')
      test -e "$fixture/refreshed"
      echo "$brew_result" > "$destination/version" ;;
    *) exit 1 ;;
  esac
}
echo "$installed" > "$destination/version"
upgrade_cask
test ! -e "$fixture/refreshed"
ln -s "$destination" "$fixture/Caskroom/bodhi/$installed/Bodhi AI.app"
brew_result=$installed
if (upgrade_cask) > "$fixture/out" 2>&1; then exit 1; fi
grep -q 'Homebrew still provides' "$fixture/out"
brew_result=$version
(upgrade_cask)
test "$(app_version "$destination")" = "$version"
echo 'macOS upgrade, rollback and Homebrew checks passed.'
