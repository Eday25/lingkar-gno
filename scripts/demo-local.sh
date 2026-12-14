#!/usr/bin/env bash
# Local end-to-end demo: boots gnodev, runs a full 3-member Lingkar circle
# including a missed round covered by bond, and prints the gnoweb render.
# Requires keys lingkar-dev / lingkar-bob / lingkar-citra + GNOKEY_PASSWORD.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.gno/bin:$PATH"
[ -d "$HOME/workspace/gnome-tavern/gno-src" ] && export GNOROOT="${GNOROOT:-$HOME/workspace/gnome-tavern/gno-src}"
PKG="gno.land/r/g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0/lingkar"
REMOTE="http://127.0.0.1:26658"
: "${GNOKEY_PASSWORD:?set GNOKEY_PASSWORD}"

(cd realm/lingkar && nohup gnodev local -empty-blocks -node-rpc-listener 127.0.0.1:26658 \
  -web-listener 127.0.0.1:18888 \
  -add-account lingkar-dev=100000000000ugnot \
  -add-account lingkar-bob=100000000000ugnot \
  -add-account lingkar-citra=100000000000ugnot . > /tmp/gnodev-demo.log 2>&1 &)
sleep 12

call() { # key func send args...
  local key=$1 func=$2 send=$3; shift 3
  local sendflag=(); [ "$send" != "0" ] && sendflag=(-send "${send}ugnot")
  echo ">> $key $func $* (send $send ugnot)"
  printf '%s\n' "$GNOKEY_PASSWORD" | gnokey maketx call -insecure-password-stdin \
    -pkgpath "$PKG" -func "$func" "$@" "${sendflag[@]}" \
    -gas-fee 10000ugnot -gas-wanted 10000000 \
    -chainid dev -remote "$REMOTE" -broadcast "$key" > /tmp/lingkar-call.log 2>&1 \
    || { echo "CALL FAILED:"; tail -5 /tmp/lingkar-call.log; exit 1; }
  grep -E '^\(|OK!' /tmp/lingkar-call.log || true
  grep -o '"type":"[A-Za-z]*"' /tmp/lingkar-call.log | sort -u || true
}

call lingkar-dev   CreateCircle 1000000 -args "Warung Maju" -args 1000000 -args 3 -args 60
call lingkar-bob   Join         1000000 -args 1
call lingkar-citra Join         1000000 -args 1
call lingkar-dev   Start        0       -args 1
echo "-- round 1: pot to seat 1; bob misses, bond covers after deadline"
call lingkar-dev   Contribute   1000000 -args 1
call lingkar-citra Contribute   1000000 -args 1
sleep 62
call lingkar-dev   SettleRound  0       -args 1
echo "-- round 2: pot to bob, held until he replenishes his bond"
call lingkar-dev   Contribute   1000000 -args 1
call lingkar-bob   Contribute   1000000 -args 1
call lingkar-citra Contribute   1000000 -args 1
call lingkar-dev   SettleRound  0       -args 1
call lingkar-bob   ReplenishBond 1000000 -args 1
echo "-- round 3: pot to citra, circle completes, bonds return"
call lingkar-dev   Contribute   1000000 -args 1
call lingkar-bob   Contribute   1000000 -args 1
call lingkar-citra Contribute   1000000 -args 1
call lingkar-dev   SettleRound  0       -args 1

echo "== gnoweb render: http://127.0.0.1:18888/r/g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0/lingkar"
curl -s http://127.0.0.1:18888/r/g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0/lingkar \
  | sed -e 's/<[^>]*>/ /g' | tr -s ' \n' ' \n' | grep -A3 -i "reputation" | head -8
