#!/bin/bash
# DavinciSafeZones opens this in the background, because a script in Resolve would freeze Resolve while
# it waits for GitHub. It asks if you want a newer version, then opens its installer. It sends nothing
# about you or your Mac, and only an installer that matches its checksum is opened.
set -euo pipefail
repo=https://github.com/aerocreative/SafeZonesOverlay
file=DavinciSafeZones.pkg
current=$(cat "$(dirname "$0")/version")
skipped="$HOME/Library/Preferences/com.aerocreative.DavinciSafeZones.skip.txt"
[ "$current" != 0.0.0 ] || exit 0 # a build that isn't a release

get() { curl -fsSL --proto =https --proto-redir =https --max-time "$1" -A SafeZonesOverlay "${@:2}"; }
# Offline or GitHub is down: look again next time.
releases=$(get 15 "https://api.github.com/repos/aerocreative/SafeZonesOverlay/releases?per_page=100") || exit 0
# Leaves out a release that doesn't have its installer yet. GitHub takes a while to build it.
newest=$(osascript -l JavaScript -e '
  function run([releases, current, file]) {
    const size = version => version.split(".").reduce((sum, part) => sum * 1e5 + Number(part), 0);
    return JSON.parse(releases)
      .filter(release => !release.draft && !release.prerelease && /^v\d{1,5}\.\d{1,5}\.\d{1,5}$/.test(release.tag_name))
      .filter(release => [file, file + ".sha256"].every(name => release.assets.some(asset => asset.name === name)))
      .map(release => release.tag_name.slice(1)).filter(version => size(version) > size(current))
      .sort((a, b) => size(b) - size(a))[0] || "";
  }' "$releases" "$current" "$file")
[ -n "$newest" ] && [ "$newest" != "$(cat "$skipped" 2> /dev/null)" ] || exit 0

say() {
  osascript -e 'on run argv
    activate
    if (count of argv) is 1 then return display dialog (item 1 of argv) with title "DavinciSafeZones update" buttons {"OK"} default button 1
    return button returned of (display dialog (item 1 of argv) with title "DavinciSafeZones update" buttons {"Skip this version", "Not now", "Install"} default button 3)
  end run' "$@"
}
answer=$(say "DavinciSafeZones $newest is out. You have $current.

After you install it, close the panel in Resolve and open it again." ask)
case $answer in
  "Skip this version") echo "$newest" > "$skipped" ;;
  Install)
    cd "$(mktemp -d)"
    if get 120 -O "$repo/releases/download/v$newest/$file" -O "$repo/releases/download/v$newest/$file.sha256" \
      && [ "$(shasum -a 256 < "$file" | cut -c1-64)" = "$(cut -c1-64 "$file.sha256")" ]; then
      open "$file"
    else
      say "Couldn't download the update, so nothing has changed. You can get it from $repo/releases/latest."
    fi ;;
esac
