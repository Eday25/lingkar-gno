#!/usr/bin/env bash
# Deploy Lingkar to Gno.land Onyx testnet (chain onyx-1) and seed a demo circle.
#
# Prerequisites:
#   1. Gno toolchain v1.8.1 on PATH (gno, gnokey).
#   2. Key "lingkar-dev" in the gnokey keybase (deployer
#      g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0). Testnet-only key.
#   3. Deployer funded from https://faucet.gno.land (pick Onyx; captcha step,
#      done by a human). ~5 GNOT covers deploy + seed calls comfortably:
#      storage deposit is 100 ugnot/byte and this package is ~20 KB.
#   4. GNOKEY_PASSWORD env var with the key passphrase (never commit it).
#
# VM note: on this VM gnokey's direct TLS to the RPC is broken by the egress
# proxy, so commands go through scripts/rpc_forwarder.py on 127.0.0.1:26657.
# On a normal machine set REMOTE=https://rpc.onyx.testnets.gno.land:443.
set -euo pipefail
cd "$(dirname "$0")/.."

export PATH="$HOME/.gno/bin:$PATH"
[ -d "$HOME/workspace/gnome-tavern/gno-src" ] && export GNOROOT="${GNOROOT:-$HOME/workspace/gnome-tavern/gno-src}"
REMOTE="${REMOTE:-http://127.0.0.1:26657}"
CHAINID="onyx-1"
PKG="gno.land/r/g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0/lingkar"
KEY="${KEY:-lingkar-dev}"
ADDR="g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0"

: "${GNOKEY_PASSWORD:?set GNOKEY_PASSWORD (key passphrase) in the environment}"

# Start the RPC forwarder if using the local one and it is not up yet.
if [ "$REMOTE" = "http://127.0.0.1:26657" ] && ! curl -s --max-time 3 http://127.0.0.1:26657/status >/dev/null; then
  cat /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/hatch-egress-ca.pem > /tmp/ca-bundle.pem 2>/dev/null || true
  nohup python3 scripts/rpc_forwarder.py 26657 > /tmp/rpc_fwd.log 2>&1 &
  sleep 2
fi

echo "== balance of $ADDR"
BAL=$(gnokey query "bank/balances/$ADDR" -remote "$REMOTE" | sed -n 's/^data: "\(.*\)"$/\1/p')
echo "balance: ${BAL:-0 (empty)}"
if [ -z "$BAL" ] || [ "$BAL" = "0ugnot" ]; then
  echo "STOP: deployer not funded. Claim test GNOT at https://faucet.gno.land"
  echo "      paste $ADDR, select Onyx, solve captcha, then re-run this script."
  exit 2
fi

echo "== tests must be green before deploy (a realm path is one-shot)"
(cd realm/lingkar && gno test .)

echo "== simulate addpkg"
printf '%s\n' "$GNOKEY_PASSWORD" | gnokey maketx addpkg -insecure-password-stdin \
  -pkgpath "$PKG" -pkgdir realm/lingkar \
  -gas-fee 100000ugnot -gas-wanted 100000000 \
  -chainid "$CHAINID" -remote "$REMOTE" -simulate only "$KEY"

echo "== broadcast addpkg"
printf '%s\n' "$GNOKEY_PASSWORD" | gnokey maketx addpkg -insecure-password-stdin \
  -pkgpath "$PKG" -pkgdir realm/lingkar \
  -gas-fee 100000ugnot -gas-wanted 100000000 -max-deposit 5000000ugnot \
  -chainid "$CHAINID" -remote "$REMOTE" -broadcast "$KEY"

echo "== wait for package activation, then seed demo circle (1 GNOT, 3 seats, 1-day rounds)"
sleep 10
printf '%s\n' "$GNOKEY_PASSWORD" | gnokey maketx call -insecure-password-stdin \
  -pkgpath "$PKG" -func CreateCircle \
  -args "Warung Maju" -args 1000000 -args 3 -args 86400 \
  -send 1000000ugnot -gas-fee 10000ugnot -gas-wanted 10000000 \
  -chainid "$CHAINID" -remote "$REMOTE" -broadcast "$KEY"

echo "LIVE: https://onyx.testnets.gno.land/r/g1dp0c4s4q9x6faxtj0rhwkj7jlfnqwy2zpar6l0/lingkar"
echo "Check package status if the page 404s: https://gpas.onyx.testnets.gno.land (search the pkg path)"
