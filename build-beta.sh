#!/bin/bash
# Keep the private beta ID stable across uploads and home paths out of debug.xml.
set -eu
cd "$(dirname "$0")"
sdk="${CIQ_HOME:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}"
if [[ -x /opt/homebrew/opt/openjdk/bin/java ]]; then
  export PATH="/opt/homebrew/opt/openjdk/bin:$PATH"
fi
mkdir -p bin
target="$PWD/bin/WeatherLabBeta.iq"
work=$(mktemp -d /tmp/weatherlab-beta.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
cp -R source resources monkey.jungle "$work/"
sed 's/add86745ba054466ad71cc3f47214c81/ff2e67c0f0374dc7b6ac8b8b34e61db9/' manifest.xml > "$work/manifest.xml"
grep -q 'id="ff2e67c0f0374dc7b6ac8b8b34e61db9"' "$work/manifest.xml"
cd "$work"
"$sdk/bin/monkeyc" -f monkey.jungle -e -r -y "${CIQ_KEY:-$HOME/.garmin/developer_key.der}" -o "$target"
