#!/usr/bin/env bash
# AutoSaver — Live Loop 3 (fresh same-day proof the loop is still live).
# Deposit 200 SAVE -> +20 SAVE saved (vault 150 -> 170 SAVE).
# Testnet only, uses the same test-only keys as the deploy scripts.
# No keys are ever printed.
set -euo pipefail

export PATH="$PATH:/home/hatch/.foundry/bin"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
source .env.testnet

BASE_RPC="https://sepolia.base.org"
LASNA_RPC="https://lasna-rpc.rnk.dev"
TOKEN="0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d"
VAULT="0x74ea40B45E6d829413eBd042C1446d7e6528DC1E"
REACTIVE="0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd"
USER="$USER_ADDRESS"
DEPLOYER="$TEST_ADDRESS"

echo "==> preflight"
echo "    vault before: $(cast call --rpc-url $BASE_RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}') wei"
echo "    reactive REACT: $(cast balance --rpc-url $LASNA_RPC $REACTIVE | awk '{print $1}') wei"

echo "==> deposit 200 SAVE (employer -> user)"
TX=$(cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $TOKEN \
  "transfer(address,uint256)" $USER 200000000000000000000 --json \
  | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
echo "origin tx (Base Sepolia): $TX"
echo "  explorer: https://sepolia.basescan.org/tx/$TX"

echo "==> polling vault for 170 SAVE (up to 5 min)..."
TOTAL=""
for _ in $(seq 1 20); do
  sleep 15
  TOTAL=$(cast call --rpc-url $BASE_RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}')
  echo "  vault now: $TOTAL wei"
  [ "$TOTAL" = "170000000000000000000" ] && break
done
[ "$TOTAL" = "170000000000000000000" ] || { echo "FAIL: vault $TOTAL, want 170000000000000000000" >&2; exit 1; }
echo "OK: LIVE LOOP 3 complete — vault total 170 SAVE"
echo "LIVE LOOP 3: deposit 200 SAVE | origin_tx=$TX | vault_total_wei=$TOTAL" >> "$ROOT/live-loop-results.txt"
