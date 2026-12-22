#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu

repository=https://github.com/bigduu/Bodhi-AI
releases_url=$repository/releases/latest

work_dir=
stage_dir=
backup=
lock_dir=
mount_point=

fail() {
  printf 'Bodhi installer: %s\n' "$*" >&2
  exit 1
}

need() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command '$1' is missing. See $releases_url for manual installation."
}

cleanup() {
  if [ -n "$backup" ] && [ -d "$backup" ]; then
    if [ ! -e "$destination" ] && [ ! -L "$destination" ]; then
      mv -hn "$backup" "$destination" || :
    fi
    if [ -d "$backup" ]; then
      printf 'Bodhi installer: your previous app is preserved at %s\n' "$backup" >&2
      stage_dir=
    fi
  fi
  [ -z "$lock_dir" ] || rmdir "$lock_dir"
  [ -z "$stage_dir" ] || rm -rf "$stage_dir"
  if [ -n "$mount_point" ] && ! hdiutil detach "$mount_point" >/dev/null 2>&1; then
    printf 'Bodhi installer: could not detach %s. Unmount it before removing the temporary files.\n' "$mount_point" >&2
    return
  fi
  [ -z "$work_dir" ] || rm -rf "$work_dir"
}

fetch() {
  curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 \
    --fail --show-error --silent --connect-timeout 15 --retry 2 "$@"
}

json_value() {
  plutil -extract "$1" raw -expect "$2" "$metadata"
}

select_asset_macos() {
  [ "$(json_value schemaVersion integer)" = 4 ] &&
    [ "$(json_value kind string)" = bodhi-original-installers ] &&
    [ "$(json_value reservation.repository string)" = bigduu/Bodhi-AI ] &&
    [ "$(json_value reservation.version string)" = "$version" ] || return 1
  asset_count=$(json_value assets array) || return 1
  asset_index=0
  matched_key=
  while [ "$asset_index" -lt "$asset_count" ]; do
    asset_key="assets.$asset_index"
    name=$(json_value "$asset_key.name" string) || return 1
    if [ "$name" = "$asset" ]; then
      [ -z "$matched_key" ] || return 1
      matched_key=$asset_key
    fi
    asset_index=$((asset_index + 1))
  done
  [ -n "$matched_key" ] || return 1
  [ "$(json_value "$matched_key.state" string)" = uploaded ] &&
    json_value "$matched_key.digest" string
}

select_asset_linux() {
  if command -v jq >/dev/null 2>&1; then
    jq -er --arg name "$asset" --arg version "$version" '
      select(.schemaVersion == 4 and .kind == "bodhi-original-installers"
        and .reservation.repository == "bigduu/Bodhi-AI"
        and .reservation.version == $version and (.assets | type) == "array") |
      [.assets[] | select(.name == $name)] |
      select(length == 1 and .[0].state == "uploaded") |
      .[0].digest | strings' "$metadata"
  else
    python3 - "$metadata" "$asset" "$version" <<'PY'
import json
import sys

file, name, version = sys.argv[1:]
with open(file, encoding="utf-8") as stream:
    release = json.load(stream)
reservation = release.get("reservation", {})
assets = release.get("assets")
if (release.get("schemaVersion") != 4 or release.get("kind") != "bodhi-original-installers"
        or reservation.get("repository") != "bigduu/Bodhi-AI"
        or reservation.get("version") != version or not isinstance(assets, list)):
    sys.exit("Unexpected Bodhi release manifest")
matches = [asset for asset in assets if asset.get("name") == name]
if len(matches) != 1 or matches[0].get("state") != "uploaded" or not isinstance(matches[0].get("digest"), str):
    sys.exit("Expected one published installer")
print(matches[0]["digest"])
PY
  fi
}

valid_version() {
  case "$1" in *[!0-9.]*|'') return 1 ;; esac
  printf '%s\n' "$1" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'
}

app_version() {
  plist="$1/Contents/Info.plist"
  [ -d "$1" ] && [ ! -L "$1" ] && [ -f "$plist" ] &&
    [ "$(plutil -extract CFBundleIdentifier raw -expect string "$plist")" = com.bodhi.app ] &&
    plutil -extract CFBundleShortVersionString raw -expect string "$plist"
}

# Compare the three numeric components, including transitions such as .9 to .10.
needs_upgrade() {
  awk -v old="$1" -v new="$2" 'BEGIN {
    split(old, a, /[.]/); split(new, b, /[.]/)
    for (i = 1; i <= 3; i++) {
      if (a[i] + 0 < b[i] + 0) exit 0
      if (a[i] + 0 > b[i] + 0) exit 1
    }
    exit 1
  }'
}

# Caskroom tracks the installed app with a link. Let Homebrew maintain its
# receipt, dependencies and signing steps instead of replacing that app by hand.
upgrade_cask() {
  room=
  if command -v brew >/dev/null 2>&1; then
    room=$(brew --caskroom) || fail 'Could not check Homebrew ownership.'
    room=$room/bodhi
  fi
  for cask in "$room" /opt/homebrew/Caskroom/bodhi /usr/local/Caskroom/bodhi; do
    [ -n "$cask" ] || continue
    for link in "$cask"/*/"Bodhi AI.app"; do
      [ -L "$link" ] && [ "$link" -ef "$destination" ] || continue
      [ "$cask" = "$room" ] || fail "Run the Homebrew installation managing $cask to upgrade Bodhi."
      printf 'Upgrading Bodhi %s through Homebrew...\n' "$installed"
      brew update --quiet </dev/null || fail 'Homebrew could not refresh its package information.'
      HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade --cask bigduu/tap/bodhi </dev/null || fail 'Homebrew could not upgrade Bodhi.'
      actual=$(app_version "$destination") || fail "Check the Homebrew app at $destination."
      valid_version "$actual" || fail 'Homebrew installed an unexpected Bodhi version.'
      if needs_upgrade "$actual" "$version"; then
        fail "Homebrew still provides Bodhi $actual. Retry after the tap publishes $version."
      fi
      printf 'Upgraded Bodhi to %s. Reopen Bodhi AI to use it.\n' "$actual"
      exit 0
    done
  done
}

plan_macos() {
  destination=
  for app in "/Applications/Bodhi AI.app" "$HOME/Applications/Bodhi AI.app"; do
    if [ -e "$app" ] || [ -L "$app" ]; then
      [ -z "$destination" ] || fail 'Two Bodhi installations found. Keep one copy before upgrading.'
      destination=$app
    fi
  done
  installed=
  if [ -n "$destination" ]; then
    installed=$(app_version "$destination") || fail "Refusing to replace an unrecognized app at $destination."
    valid_version "$installed" || fail "Unknown Bodhi version at $destination."
    if ! needs_upgrade "$installed" "$version"; then
      printf 'Bodhi %s is already installed at %s (latest stable %s).\n' "$installed" "$destination" "$version"
      exit 0
    fi
    upgrade_cask
  else
    destination="$HOME/Applications/Bodhi AI.app"
  fi
  install_dir=${destination%/*}
  mkdir -p "$install_dir"
  [ -w "$install_dir" ] || fail "No write access to $install_dir. Upgrade from $releases_url."
}

linux_version() {
  dpkg-query -W -f='${db:Status-Status} ${Version}' bodhi-ai 2>/dev/null | sed -n 's/^installed //p'
}

plan_linux() {
  installed=$(linux_version)
  if [ -n "$installed" ] && dpkg --compare-versions "$installed" ge "$version"; then
    printf 'Bodhi %s is already installed (latest stable %s).\n' "$installed" "$version"
    exit 0
  fi
  need sudo
  ( : </dev/tty ) 2>/dev/null || fail 'Run this command in a terminal so sudo can prompt for your password.'
}

install_macos() {
  mounted_dir=$work_dir/volume
  mkdir "$mounted_dir"
  hdiutil attach -readonly -nobrowse -mountpoint "$mounted_dir" "$package" >/dev/null ||
    fail 'Could not mount the verified Bodhi disk image.'
  mount_point=$mounted_dir
  source_app="$mount_point/Bodhi AI.app"
  [ "$(app_version "$source_app")" = "$version" ] ||
    fail 'The app identity does not match the selected release.'

  stage_dir=$(mktemp -d "$install_dir/.bodhi-install.XXXXXXXX")
  staged_app="$stage_dir/Bodhi AI.app"
  ditto "$source_app" "$staged_app"
  codesign --verify --deep --strict "$staged_app" || fail 'The macOS app signature did not verify.'
  hdiutil detach "$mount_point" >/dev/null || fail 'Could not detach the Bodhi disk image.'
  mount_point=

  commit_macos
}

commit_macos() {
  # Serialize the final recheck and same-filesystem moves. An interrupted
  # replacement is restored by cleanup before the staging directory is removed.
  mkdir "$install_dir/.bodhi-install.lock" 2>/dev/null ||
    fail "Could not acquire the installer lock in $install_dir."
  lock_dir=$install_dir/.bodhi-install.lock
  if [ -n "$installed" ]; then
    [ "$(app_version "$destination")" = "$installed" ] ||
      fail 'The installed app changed during download. Run the command again.'
    backup=$stage_dir/previous.app
    mv -hn "$destination" "$backup"
  fi
  if [ -e "$destination" ] || [ -L "$destination" ]; then
    fail "The path $destination is already in use."
  fi
  mv -hn "$staged_app" "$install_dir/"
  [ ! -e "$staged_app" ] || fail "Bodhi already exists at $destination."
  backup=
  if [ -n "$installed" ]; then
    printf 'Upgraded Bodhi %s to %s at %s. Reopen Bodhi AI to use it.\n' "$installed" "$version" "$destination"
  else
    printf 'Installed Bodhi %s at %s\nOpen Bodhi AI in Finder to get started.\n' "$version" "$destination"
  fi
}

install_linux() {
  if [ "$(dpkg-deb -f "$package" Package)" != bodhi-ai ] ||
    [ "$(dpkg-deb -f "$package" Architecture)" != amd64 ] ||
    [ "$(dpkg-deb -f "$package" Version)" != "$version" ]; then
    fail 'The DEB package name, architecture or version does not match the selected release.'
  fi
  printf 'Installing Bodhi %s with APT. Review the package changes in your terminal.\n' "$version"
  # Open the terminal as the desktop user because stdin carries the script.
  # shellcheck disable=SC2024
  sudo -- apt-get install "$package" </dev/tty ||
    fail "APT could not install Bodhi. See $releases_url for manual installation."
  [ "$(linux_version)" = "$version" ] || fail "APT did not install Bodhi $version."
  printf 'Installed Bodhi %s. Open Bodhi AI from your application menu.\n' "$version"
}

main() {
  export LC_ALL=C
  case "$#" in
    0) ;;
    1) [ "$1" = --help ] || fail 'Usage: install.sh [--help]'
       printf 'Install or upgrade to the latest stable Bodhi AI on Apple Silicon macOS or APT-based Linux x64.\nUsage: install.sh [--help]\n'
       return ;;
    *) fail 'Usage: install.sh [--help]' ;;
  esac

  system=$(uname -s)
  arch=$(uname -m)
  case "$system" in
    Darwin)
      [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = 1 ] ||
        fail "Bodhi requires an Apple Silicon Mac. See $releases_url."
      macos_version=$(sw_vers -productVersion)
      major=${macos_version%%.*}
      rest=${macos_version#*.}
      minor=${rest%%.*}
      if [ "$major" -lt 13 ] || { [ "$major" -eq 13 ] && [ "$minor" -lt 5 ]; }; then
        fail "Bodhi requires macOS 13.5 or later. This Mac runs $macos_version."
      fi
      ;;
    Linux)
      case "$arch" in x86_64|amd64) ;; *) fail "This installer requires Linux x64. See $releases_url." ;; esac
      if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg-deb >/dev/null 2>&1; then
        fail "The Linux installer requires an APT-based distribution. See $releases_url for other packages."
      fi
      ;;
    *) fail "Unsupported platform ($system $arch). See $releases_url for available installers." ;;
  esac

  case "${HOME:-}" in /*) ;; *) fail 'HOME must be an absolute path.' ;; esac
  if [ "$system" = Darwin ]; then
    for utility in plutil shasum hdiutil ditto codesign; do need "$utility"; done
  else
    command -v jq >/dev/null 2>&1 || need python3
    need sha256sum
    need dpkg
    need dpkg-query
  fi
  [ "$(id -u)" != 0 ] || fail 'Run the command as your desktop user.'
  need curl

  temp_base=/tmp
  case "${TMPDIR:-}" in /*) temp_base=$TMPDIR ;; esac
  work_dir=$(mktemp -d "$temp_base/bodhi-install.XXXXXXXX")
  trap cleanup 0
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM

  # Resolve the stable manifest once. Pin the manifest and package to the
  # same tag even if another release is published during this installation.
  manifest=bodhi-release-v4.json
  latest=$(fetch --max-time 60 --output /dev/null --write-out '%{redirect_url}' "$releases_url/download/$manifest") ||
    fail "Could not read the latest Bodhi release from GitHub. See $releases_url."
  release_dir=${latest%/*}
  version=${release_dir#"$repository/releases/download/app-v"}
  if [ "$latest" != "$repository/releases/download/app-v$version/$manifest" ] || ! valid_version "$version"; then
    fail 'GitHub did not return a valid Bodhi release version.'
  fi
  metadata=$work_dir/$manifest
  fetch --location --max-time 60 --output "$metadata" "$latest" ||
    fail "Could not read the Bodhi $version manifest. See $releases_url."

  if [ "$system" = Darwin ]; then
    asset="Bodhi.AI_${version}_aarch64.dmg"
    asset_digest=$(select_asset_macos) || fail "Could not find a unique checksummed $asset release asset."
  else
    asset="Bodhi.AI_${version}_amd64.deb"
    asset_digest=$(select_asset_linux) || fail "Could not find a unique checksummed $asset release asset."
  fi
  case "$asset_digest" in sha256:*) ;; *) fail "GitHub did not provide SHA-256 for $asset." ;; esac
  expected_hash=${asset_digest#sha256:}
  case "$expected_hash" in *[!0-9a-f]*) fail "GitHub returned an invalid SHA-256 for $asset." ;; esac
  [ "${#expected_hash}" -eq 64 ] || fail "GitHub returned an invalid SHA-256 for $asset."

  if [ "$system" = Darwin ]; then
    plan_macos
  else
    plan_linux
  fi

  printf 'Downloading Bodhi %s (%s)...\n' "$version" "$asset"
  package=$work_dir/$asset
  fetch --location --output "$package" "$release_dir/$asset" || fail "Could not download $asset."
  if [ "$system" = Darwin ]; then
    checksum=$(shasum -a 256 < "$package")
  else
    checksum=$(sha256sum < "$package")
  fi
  [ "${checksum%% *}" = "$expected_hash" ] || fail "SHA-256 mismatch for $asset. Download discarded."

  if [ "$system" = Darwin ]; then
    install_macos
  else
    install_linux
  fi
}

# The closing parenthesis makes the shell parse the complete entry point
# before running it, even when curl pipes a partial response to sh.
(
  main "$@"
)
