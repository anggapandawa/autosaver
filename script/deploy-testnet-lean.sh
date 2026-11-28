#!/usr/bin/env bash
# AutoSaver — testnet deployment + live-loop verification.
#
# LEAN VARIANT — same flow with much smaller reserves, for when only ~0.03
# Base Sepolia ETH is available (e.g. CDP faucet 0.0001/claim + small drips).
# Reductions vs the full script: REACT buy 0.05 -> 0.01 ETH (~1 REACT),
# reactive top-up 1.5 -> 0.5 REACT, callback value 0.05 -> 0.005 ETH,
# proxy deposit 0.05 -> 0.005 ETH, user funding 0.005 -> 0.002 ETH.
# Only 2 live loops are run, so reserves should still cover them; if a loop
# fails on callback debt, top the callback up later and re-run.
# Deploys everything (Base Sepolia + Reactive Lasna), wires the contracts,
# funds both sides, and runs the FULL loop live twice:
#   deposit (Base Sepolia) -> reactive tx (Lasna) -> callback (Base Sepolia)
#   -> funds in the SavingsVault.
#
# PREREQUISITES (testnet only, never mainnet, never real keys):
#   - .env.testnet with TEST_PRIVATE_KEY (deployer/employer) and
#     USER_PRIVATE_KEY (the saver; generated automatically if absent).
#   - Base Sepolia ETH on the deployer (>= ~0.03 ETH). Get it free from a
#     faucet, e.g. https://www.alchemy.com/faucets/base-sepolia (0.1 ETH/day)
#     or https://coinbase.com/faucets/base-sepolia-faucet.
#     This script CANNOT fetch faucet funds itself (captchas / wallet login).
#   - If the deployer has < 1 REACT on Lasna, the script buys testnet REACT
#     from the official Reactive faucet contract on Base Sepolia
#     (0.05 ETH -> ~5 REACT; max 5 ETH per tx; see dev.reactive.network).
#
# All addresses and transaction hashes are appended to LOOP_EVIDENCE.md and
# deployments.json. Exits non-zero if any live loop does not complete.
set -euo pipefail

export PATH="$PATH:/home/hatch/.foundry/bin"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
source .env.testnet

BASE_RPC="https://sepolia.base.org"
LASNA_RPC="https://lasna-rpc.rnk.dev"
SYSTEM="0x8888888888888888888888888888888888888888"
BASE_PROXY="0x476F44b11F5C942c58f4c8E3d0300E5710743585"   # Base Sepolia callback proxy
REACT_FAUCET="0x2afaFD298b23b62760711756088F75B7409f5967" # Reactive faucet on Base Sepolia
THRESHOLD=100000000000000000000  # 100 SAVE
BPS=1000                         # 10%

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "==> $*"; }

# --- User key (the saver). Generate once, reuse on later runs. ---
if [ -z "${USER_PRIVATE_KEY:-}" ]; then
  note "generating fresh USER key (the saver)"
  USER_JSON=$(cast wallet new --json)
  USER_PRIVATE_KEY=$(echo "$USER_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin)['data'][0]['private_key'])")
  USER_ADDRESS=$(cast wallet address --private-key "$USER_PRIVATE_KEY")
  printf '\nUSER_PRIVATE_KEY=%s\nUSER_ADDRESS=%s\n' "$USER_PRIVATE_KEY" "$USER_ADDRESS" >> .env.testnet
fi
DEPLOYER="$TEST_ADDRESS"
USER="$USER_ADDRESS"
note "deployer/employer: $DEPLOYER"
note "user/saver:         $USER"

# --- Preflight: Base Sepolia ETH ---
BASE_BAL=$(cast balance --rpc-url $BASE_RPC $DEPLOYER)
BASE_BAL_ETH=$(cast --to-unit "$BASE_BAL" ether)
note "deployer Base Sepolia balance: $BASE_BAL_ETH ETH"
python3 -c "import sys; sys.exit(0 if float('$BASE_BAL_ETH') >= 0.03 else 1)" || fail \
  "need >= 0.03 Base Sepolia ETH on $DEPLOYER. Get it free from https://www.alchemy.com/faucets/base-sepolia or https://coinbase.com/faucets/base-sepolia-faucet, then re-run this script."

# --- Step 0: testnet REACT (only if needed) ---
LASNA_BAL=$(cast balance --rpc-url $LASNA_RPC $DEPLOYER)
if python3 -c "import sys; sys.exit(0 if int('$LASNA_BAL') >= 10**18 else 1)"; then
  note "Lasna REACT balance sufficient: $(cast --to-unit "$LASNA_BAL" ether) REACT"
else
  note "buying testnet REACT: sending 0.01 Base Sepolia ETH to the Reactive faucet contract $REACT_FAUCET (=> ~1 REACT on Lasna, same address)"
  cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $REACT_FAUCET --value 0.01ether
  note "waiting 90s for the faucet to credit Lasna..."
  sleep 90
  LASNA_BAL=$(cast balance --rpc-url $LASNA_RPC $DEPLOYER)
  note "Lasna REACT balance now: $(cast --to-unit "$LASNA_BAL" ether) REACT"
  python3 -c "import sys; sys.exit(0 if int('$LASNA_BAL') >= 10**18 else 1)" || fail \
    "no REACT arrived on Lasna after 90s. Check https://lasna-omni.reactscan.net/address/$DEPLOYER — the faucet may be delayed; re-run this script later (it will skip this step once funded)."
fi

# --- Step 1: SaveToken on Base Sepolia ---
BASE_NONCE=$(cast nonce --rpc-url $BASE_RPC $DEPLOYER)
VAULT_NONCE=$((BASE_NONCE + 1))
CALLBACK_NONCE=$((BASE_NONCE + 2))
CALLBACK_PREDICTED=$(cast compute-address $DEPLOYER --nonce $CALLBACK_NONCE --rpc-url $BASE_RPC | awk '{print $NF}')
note "deployer Base nonce: $BASE_NONCE; predicted callback: $CALLBACK_PREDICTED"

TOKEN=$(forge create --broadcast --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" \
  src/SaveToken.sol:SaveToken | grep "Deployed to" | awk '{print $3}')
note "SaveToken (Base Sepolia): $TOKEN"
cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $TOKEN \
  "mint(address,uint256)" $DEPLOYER 10000000000000000000000 > /dev/null # 10,000 SAVE

# --- Step 2: AutoSaverReactive on Lasna (funded with 0.5 REACT at deploy) ---
REACTIVE=$(forge create --broadcast --rpc-url $LASNA_RPC --private-key "$TEST_PRIVATE_KEY" \
  --value 0.5ether src/AutoSaverReactive.sol:AutoSaverReactive \
  --constructor-args $TOKEN $USER $THRESHOLD $BPS | grep "Deployed to" | awk '{print $3}')
note "AutoSaverReactive (Lasna): $REACTIVE"
note "topping up reactive reserves: 0.5 REACT via SYSTEM depositTo"
cast send --rpc-url $LASNA_RPC --private-key "$TEST_PRIVATE_KEY" $SYSTEM \
  "depositTo(address)" $REACTIVE --value 0.5ether > /dev/null

# --- Step 3: Vault + Callback on Base Sepolia ---
VAULT=$(forge create --broadcast --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" \
  src/SavingsVault.sol:SavingsVault \
  --constructor-args $TOKEN $CALLBACK_PREDICTED | grep "Deployed to" | awk '{print $3}')
note "SavingsVault (Base Sepolia): $VAULT"
CALLBACK=$(forge create --broadcast --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" \
  --value 0.005ether src/AutoSaverCallback.sol:AutoSaverCallback \
  --constructor-args $BASE_PROXY $REACTIVE $TOKEN $VAULT | grep "Deployed to" | awk '{print $3}')
[ "$CALLBACK" = "$CALLBACK_PREDICTED" ] || fail "callback address mismatch: got $CALLBACK, predicted $CALLBACK_PREDICTED"
note "AutoSaverCallback (Base Sepolia): $CALLBACK"

# --- Step 4: wire + fund ---
note "pointing reactive at callback"
cast send --rpc-url $LASNA_RPC --private-key "$TEST_PRIVATE_KEY" $REACTIVE \
  "setCallbackRecipient(address)" $CALLBACK > /dev/null
note "funding callback reserves: 0.005 Base Sepolia ETH via proxy depositTo"
cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $BASE_PROXY \
  "depositTo(address)" $CALLBACK --value 0.005ether > /dev/null
note "funding user with 0.002 ETH for the approval tx"
cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $USER --value 0.002ether > /dev/null
note "user approves the callback contract to pull SAVE (the one-time 'set it' step)"
cast send --rpc-url $BASE_RPC --private-key "$USER_PRIVATE_KEY" $TOKEN \
  "approve(address,uint256)" $CALLBACK 10000000000000000000000 > /dev/null

# --- Step 5: live loops ---
run_live_loop() {
  local amount_wei="$1" expected_total="$2" label="$3"
  note "--- $label: employer pays user $(cast --to-unit "$amount_wei" ether) SAVE ---"
  local tx
  tx=$(cast send --rpc-url $BASE_RPC --private-key "$TEST_PRIVATE_KEY" $TOKEN \
    "transfer(address,uint256)" $USER "$amount_wei" --json \
    | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
  echo "origin tx (Base Sepolia): $tx"
  echo "  explorer: https://sepolia.basescan.org/tx/$tx"
  note "waiting for Reactive + callback (polling vault up to 5 min)..."
  local total=""
  for _ in $(seq 1 20); do
    sleep 15
    total=$(cast call --rpc-url $BASE_RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}')
    echo "  vault balance now: $(cast --to-unit "$total" ether) SAVE (want $(cast --to-unit "$expected_total" ether))"
    if [ "$total" = "$expected_total" ]; then break; fi
  done
  [ "$total" = "$expected_total" ] || fail \
    "$label did not complete: vault $(cast --to-unit "$total" ether) SAVE, want $(cast --to-unit "$expected_total" ether). Check reactive tx on https://lasna-omni.reactscan.net/address/$REACTIVE and callback debt: cast call $BASE_PROXY \"debt(address)\" $CALLBACK --rpc-url $BASE_RPC"
  echo "OK: $label complete — vault total $(cast --to-unit "$total" ether) SAVE"
  echo "$label | origin_tx=$tx | vault_total_wei=$total" >> "$ROOT/live-loop-results.txt"
}

run_live_loop 1000000000000000000000 100000000000000000000 "LIVE LOOP 1: deposit 1000 SAVE"
run_live_loop 500000000000000000000 150000000000000000000 "LIVE LOOP 2: deposit 500 SAVE"

# --- Record deployments ---
cat > "$ROOT/deployments.json" <<EOF
{
  "network": { "origin_chain": "Base Sepolia (84532)", "reactive_chain": "Reactive Lasna (5318007)" },
  "deployer_employer": "$DEPLOYER",
  "user": "$USER",
  "contracts": {
    "SaveToken_base_sepolia": "$TOKEN",
    "SavingsVault_base_sepolia": "$VAULT",
    "AutoSaverCallback_base_sepolia": "$CALLBACK",
    "AutoSaverReactive_lasna": "$REACTIVE"
  },
  "config": { "threshold_save_wei": "$THRESHOLD", "save_bps": $BPS },
  "system_contract": "$SYSTEM",
  "base_sepolia_callback_proxy": "$BASE_PROXY"
}
EOF
{
  echo "## Testnet deployment — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo ""
  echo "- SaveToken (Base Sepolia): $TOKEN — https://sepolia.basescan.org/address/$TOKEN"
  echo "- SavingsVault (Base Sepolia): $VAULT — https://sepolia.basescan.org/address/$VAULT"
  echo "- AutoSaverCallback (Base Sepolia): $CALLBACK — https://sepolia.basescan.org/address/$CALLBACK"
  echo "- AutoSaverReactive (Lasna): $REACTIVE — https://lasna-omni.reactscan.net/address/$REACTIVE"
  echo "- Rule: save ${BPS} bps (10%) of every deposit >= $(cast --to-unit "$THRESHOLD" ether) SAVE to $USER"
  echo ""
  cat "$ROOT/live-loop-results.txt"
  echo ""
} >> "$ROOT/LOOP_EVIDENCE.md"
note "ALL LIVE LOOPS COMPLETE. Evidence appended to LOOP_EVIDENCE.md; deployments in deployments.json"
