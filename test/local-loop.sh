#!/usr/bin/env bash
# Local full-loop simulation of AutoSaver on Anvil.
#
# Simulates the REAL on-chain flow as closely as a local chain allows:
#   1. employer pays user 1,000 SAVE  (Transfer event on the "origin" chain)
#   2. the Reactive system contract delivers that log to AutoSaverReactive.react()
#      (simulated by calling react() FROM the system address 0x8888... via
#      Anvil account impersonation — exactly who calls it on Lasna)
#   3. react() requests a callback (CallbackRequested event; on Lasna the
#      system contract would emit CallbackRequest and the signer would deliver it)
#   4. the callback is delivered: the Base Sepolia callback proxy calls
#      AutoSaverCallback.save() (simulated by calling save() FROM the proxy
#      address, with the first arg = the reactive contract, exactly as the
#      proxy overwrites it on the destination chain)
#   5. 10% of the deposit lands in the user's SavingsVault balance.
#
# Runs the loop TWICE plus a below-threshold deposit (no save) and the
# auth negative tests. Exits non-zero on any failed check.
set -euo pipefail

export PATH="$PATH:/home/hatch/.foundry/bin"
RPC="http://127.0.0.1:8545"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# NOTE: Foundry rejects the well-known Anvil default key (0xac0974...) with
# "Failed to decode private key", so this script generates a FRESH random
# mnemonic per run and funds its accounts via Anvil. Test-only keys.
MNEMONIC=$(cast wallet new-mnemonic | awk '/Phrase:/{getline; print}')
key_at() { cast wallet private-key "$MNEMONIC" "$1"; }
addr_of() { cast wallet address --private-key "$1"; }
DEPLOYER_KEY=$(key_at 0); DEPLOYER=$(addr_of "$DEPLOYER_KEY")
PROXY=$(addr_of "$(key_at 1)")   # fake Base Sepolia callback proxy
EMPLOYER_KEY=$(key_at 2); EMPLOYER=$(addr_of "$EMPLOYER_KEY")
SYSTEM=0x8888888888888888888888888888888888888888
USER=$DEPLOYER
THRESHOLD=100000000000000000000   # 100 SAVE
BPS=1000                          # 10%

fail() { echo "FAIL: $*" >&2; exit 1; }
check() { # check <label> <actual> <expected>
  if [ "$2" != "$3" ]; then fail "$1: got $2, want $3"; else echo "ok: $1 = $2"; fi
}

fuser -k 8545/tcp 2>/dev/null || true
sleep 1
anvil --silent -m "$MNEMONIC" > /tmp/autosaver-anvil.log 2>&1 &
ANVIL_PID=$!
trap 'kill $ANVIL_PID 2>/dev/null || true' EXIT
sleep 2
echo "deployer/user: $DEPLOYER"
echo "fake proxy:    $PROXY"
echo "employer:      $EMPLOYER"

# Fund the SYSTEM address: impersonation bypasses signatures, not gas payment.
# On Lasna the validator pays for reactive txs; on Anvil the caller must hold ETH.
# Paid from account 3 (not the deployer) so the deployer's CREATE nonces stay 0..3.
MOCK_DEPLOYER_KEY=$(key_at 3)
cast send --rpc-url $RPC --private-key "$MOCK_DEPLOYER_KEY" $SYSTEM --value 1ether > /dev/null
echo "funded SYSTEM with 1 ETH for impersonated react() calls"
# --unlocked alone does not impersonate: explicitly impersonate SYSTEM + proxy.
cast rpc --rpc-url $RPC anvil_impersonateAccount $SYSTEM > /dev/null
cast rpc --rpc-url $RPC anvil_impersonateAccount $PROXY > /dev/null
echo "impersonating SYSTEM and proxy"
MOCK=$(forge create --broadcast --rpc-url $RPC --private-key "$MOCK_DEPLOYER_KEY" \
  test/MockSystem.sol:MockSystem | grep "Deployed to" | awk '{print $3}')
MOCK_CODE=$(forge inspect test/MockSystem.sol:MockSystem deployedBytecode)
cast rpc --rpc-url $RPC anvil_setCode $SYSTEM "$MOCK_CODE" > /dev/null
echo "mock system: $MOCK (code installed at SYSTEM $SYSTEM)"

# --- Predict deployment addresses (CREATE nonce order) ---
TOKEN_PREDICTED=$(cast compute-address $DEPLOYER --nonce 1 --rpc-url $RPC | awk '{print $NF}')
CALLBACK_PREDICTED=$(cast compute-address $DEPLOYER --nonce 3 --rpc-url $RPC | awk '{print $NF}')
echo "predicted token:    $TOKEN_PREDICTED"
echo "predicted callback: $CALLBACK_PREDICTED"

# --- Deploy (nonce 0..3) ---
REACTIVE=$(forge create --broadcast --rpc-url $RPC --private-key $DEPLOYER_KEY \
  src/AutoSaverReactive.sol:AutoSaverReactive \
  --constructor-args $TOKEN_PREDICTED $USER $THRESHOLD $BPS | grep "Deployed to" | awk '{print $3}')
echo "reactive: $REACTIVE"
TOKEN=$(forge create --broadcast --rpc-url $RPC --private-key $DEPLOYER_KEY \
  src/SaveToken.sol:SaveToken | grep "Deployed to" | awk '{print $3}')
echo "token:    $TOKEN"
[ "$TOKEN" = "$TOKEN_PREDICTED" ] || fail "token address mismatch"
VAULT=$(forge create --broadcast --rpc-url $RPC --private-key $DEPLOYER_KEY \
  src/SavingsVault.sol:SavingsVault \
  --constructor-args $TOKEN $CALLBACK_PREDICTED | grep "Deployed to" | awk '{print $3}')
echo "vault:    $VAULT"
CALLBACK=$(forge create --broadcast --rpc-url $RPC --private-key $DEPLOYER_KEY \
  --value 0.05ether src/AutoSaverCallback.sol:AutoSaverCallback \
  --constructor-args $PROXY $REACTIVE $TOKEN $VAULT | grep "Deployed to" | awk '{print $3}')
echo "callback: $CALLBACK"
[ "$CALLBACK" = "$CALLBACK_PREDICTED" ] || fail "callback address mismatch"

# Wire reactive -> callback; fund employer; user approves the callback once.
cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $REACTIVE \
  "setCallbackRecipient(address)" $CALLBACK > /dev/null
cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $TOKEN \
  "mint(address,uint256)" $EMPLOYER 10000000000000000000000 > /dev/null  # 10,000 SAVE
cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $TOKEN \
  "approve(address,uint256)" $CALLBACK 10000000000000000000000 > /dev/null
echo "wired: reactive->callback, employer funded, user approved callback"

# --- Helper: deliver one origin log to react() as SYSTEM, then deliver callback ---
# $1 = deposit tx hash, $2 = expected vault total after this loop
run_loop() {
  local tx="$1" expected="$2" label="$3"
  echo "--- $label (origin tx $tx) ---"
  local tuple
  tuple=$(cast receipt "$tx" --rpc-url $RPC --json | python3 -c "
import json, sys
r = json.load(sys.stdin)
log = r['logs'][0]
topics = log['topics']
data = log['data']
print('(%d,%s,%s,%s,%s,0,%s,%d,3,0,%s,0)' % (
  84532, log['address'], topics[0], topics[1], topics[2], data,
  int(log['blockNumber'], 16), int(r['transactionHash'], 16)))
")
  # react() as SYSTEM (impersonated). On Lasna the system contract is the caller.
  local react_tx
  react_tx=$(cast send --rpc-url $RPC --unlocked --from $SYSTEM $REACTIVE \
    "react((uint256,address,uint256,uint256,uint256,uint256,bytes,uint256,uint256,uint256,uint256,uint256))" \
    "$tuple" --json | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
  echo "reactive tx: $react_tx"
  local cb_topic
  cb_topic=$(cast keccak "CallbackRequestedV1(uint256,address,uint64,bytes)")
  cast receipt "$react_tx" --rpc-url $RPC --json | SYSTEM_ADDR="$SYSTEM" CB_TOPIC="$cb_topic" python3 -c "
import json, sys, os
r = json.load(sys.stdin)
assert r['status'] == '0x1', 'react() tx failed'
logs = r['logs']
assert len(logs) == 3, 'expected 3 logs (DepositSeen, CallbackRequested, mock CallbackRequestedV1), got %d' % len(logs)
mock_logs = [l for l in logs if l['address'].lower() == os.environ['SYSTEM_ADDR'].lower()
             and l['topics'][0].lower() == os.environ['CB_TOPIC'].lower()]
assert len(mock_logs) == 1, 'SYSTEM mock did not record the callback request'
print('react() status: success; SYSTEM mock recorded CallbackRequestedV1')"
  # Deliver the callback as the proxy would: msg.sender = proxy, arg0 = reactive.
  local dep
  dep=$(cast receipt "$tx" --rpc-url $RPC --json | python3 -c "
import json, sys
r = json.load(sys.stdin)
print(int(r['logs'][0]['data'], 16))")
  local cb_tx
  cb_tx=$(cast send --rpc-url $RPC --unlocked --from $PROXY $CALLBACK \
    "save(address,address,uint256,uint256)" $REACTIVE $USER "$dep" $BPS --json \
    | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
  echo "callback tx: $cb_tx"
  local total
  total=$(cast call --rpc-url $RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}')
  check "$label vault total (wei)" "$total" "$expected"
}

# --- Loop 1: payday deposit 1,000 SAVE -> 100 SAVE saved ---
TX1=$(cast send --rpc-url $RPC --private-key $EMPLOYER_KEY $TOKEN \
  "transfer(address,uint256)" $USER 1000000000000000000000 --json \
  | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
run_loop "$TX1" 100000000000000000000 "LOOP 1: deposit 1000 SAVE"

# --- Loop 2: second deposit 500 SAVE -> +50 SAVE saved (total 150) ---
TX2=$(cast send --rpc-url $RPC --private-key $EMPLOYER_KEY $TOKEN \
  "transfer(address,uint256)" $USER 500000000000000000000 --json \
  | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
run_loop "$TX2" 150000000000000000000 "LOOP 2: deposit 500 SAVE"

# --- Below threshold: deposit 50 SAVE -> react() runs, NO callback, vault unchanged ---
echo "--- LOOP 3 (negative): deposit 50 SAVE, below 100 SAVE threshold ---"
TX3=$(cast send --rpc-url $RPC --private-key $EMPLOYER_KEY $TOKEN \
  "transfer(address,uint256)" $USER 50000000000000000000 --json \
  | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
tuple3=$(cast receipt "$TX3" --rpc-url $RPC --json | python3 -c "
import json, sys
r = json.load(sys.stdin)
log = r['logs'][0]
t = log['topics']
print('(%d,%s,%s,%s,%s,0,%s,%d,3,0,%s,0)' % (84532, log['address'], t[0], t[1], t[2], log['data'], int(log['blockNumber'], 16), int(r['transactionHash'], 16)))")
RX3=$(cast send --rpc-url $RPC --unlocked --from $SYSTEM $REACTIVE \
  "react((uint256,address,uint256,uint256,uint256,uint256,bytes,uint256,uint256,uint256,uint256,uint256))" \
  "$tuple3" --json | python3 -c "import json,sys; print(json.load(sys.stdin)['transactionHash'])")
nlogs=$(cast receipt "$RX3" --rpc-url $RPC --json | python3 -c "import json,sys; print(len(json.load(sys.stdin)['logs']))")
check "below-threshold react() logs (DepositSeen only, no CallbackRequested)" "$nlogs" "1"
total3=$(cast call --rpc-url $RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}')
check "vault unchanged after below-threshold deposit" "$total3" "150000000000000000000"

# --- Auth negative tests ---
echo "--- AUTH negative tests ---"
if cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $REACTIVE \
  "react((uint256,address,uint256,uint256,uint256,uint256,bytes,uint256,uint256,uint256,uint256,uint256))" \
  "(84532,$TOKEN,0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef,0,0,0,0x0000000000000000000000000000000000000000000000000000000000000001,0,3,0,0,0)" 2>/dev/null; then
  fail "react() from non-SYSTEM should revert"
else echo "ok: react() from non-SYSTEM reverts"; fi
if cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $CALLBACK \
  "save(address,address,uint256,uint256)" $REACTIVE $USER 1000000000000000000000 $BPS 2>/dev/null; then
  fail "save() from non-proxy should revert"
else echo "ok: save() from non-proxy reverts"; fi
if cast send --rpc-url $RPC --unlocked --from $PROXY $CALLBACK \
  "save(address,address,uint256,uint256)" $DEPLOYER $USER 1000000000000000000000 $BPS 2>/dev/null; then
  fail "save() with wrong reactive sender should revert"
else echo "ok: save() with wrong reactive sender reverts"; fi

# --- Withdraw: user takes 50 SAVE back out ---
cast send --rpc-url $RPC --private-key $DEPLOYER_KEY $VAULT "withdraw(uint256)" 50000000000000000000 > /dev/null
total4=$(cast call --rpc-url $RPC $VAULT "savedBalance(address)(uint256)" $USER | awk '{print $1}')
check "vault after user withdraws 50 SAVE" "$total4" "100000000000000000000"

echo
echo "ALL LOCAL LOOP CHECKS PASSED"
echo "reactive=$REACTIVE token=$TOKEN vault=$VAULT callback=$CALLBACK"
