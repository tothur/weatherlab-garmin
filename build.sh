#!/bin/bash
set -eu
cd "$(dirname "$0")"
sdk="${CIQ_HOME:-$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")}"
if [[ -x /opt/homebrew/opt/openjdk/bin/java ]]; then
  export PATH="/opt/homebrew/opt/openjdk/bin:$PATH"
fi
mkdir -p bin
"$sdk/bin/monkeyc" -f monkey.jungle -d epix2 -y "${CIQ_KEY:-$HOME/.garmin/developer_key.der}" -o bin/WeatherLab.prg "$@"
