#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $EUID == 0 && $(uname -m) == x86_64 && $(uname -s) == Linux ]] || { echo '需要 root 和 Linux x86_64' >&2; exit 1; }
docker info >/dev/null
docker compose version
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
curl --proto '=https' --proto-redir '=https' -fSL --retry 3 --connect-timeout 20 -o game.tar https://github.com/StirfriedPork/heart-flight-install/releases/download/v1.0.0/heart-flight-offline-amd64.tar
echo 'b79b5e93a09cd565d3c503cb751913318fe229fb3f72ab948761b708c11e2194  game.tar' | sha256sum -c -
tar -xf game.tar install-offline.sh heart-flight.tar.gz
bash install-offline.sh
