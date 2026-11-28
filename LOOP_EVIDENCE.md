# AutoSaver — Loop Evidence

This file records every executed end-to-end loop of AutoSaver. Nothing here is
simulated by hand-waving: each entry lists the real transactions that ran, in
order, with the exact state change they produced.

> Status 2026-11-26: the full loop is **verified locally on Anvil** (below).
> The **live testnet loop is VERIFIED** — three live loops ran end-to-end on
> Base Sepolia + Lasna on 26–27 Nov 2026 (see "Live testnet loop — VERIFIED"
> below). Re-verified on-chain 27 Nov 2026 ~09:54 UTC: all four contracts
> still have code, vault `savedBalance(user)` = **170 SAVE**, reactive rule
> intact (threshold 100 SAVE, 10%), zero debt on both sides.

---

## The loop (what "full loop" means)

```
1. ORIGIN (Base Sepolia): employer transfers SAVE to the user
   -> ERC-20 Transfer(from=employer, to=user, amount) is emitted
2. REACTIVE (Lasna): the Reactive system contract delivers that log to
   AutoSaverReactive.react()  [onlySystem]
   -> react() checks amount >= threshold, emits DepositSeen + CallbackRequested
   -> react() calls SYSTEM.requestCallbackV_1_0(...) for the Base Sepolia callback
3. CALLBACK (Base Sepolia): the callback proxy calls AutoSaverCallback.save()
   [onlyServiceProvider + onlyCallbackSender]
   -> save() pulls amount*bps/10000 SAVE from the user (pre-approved once)
     into the SavingsVault and credits the user's vault balance
   -> SavingsVault emits Saved(user, amount, userTotal)
```

Rule used in every loop below: **save 1000 bps (10%) of every deposit >= 100 SAVE**.

---

## Local verification — Anvil, 2026-11-26 (PASSED)

Reproduce with: `bash test/local-loop.sh` (exit code 0; full log in
`test/last-local-run.log`).

Local-fidelity notes (read before judging this evidence):
- Anvil has no code at the Reactive system address `0x8888…8888`, and Solidity
  high-level calls to a code-less address revert — so the test deploys
  `test/MockSystem.sol` (clearly marked TEST-ONLY) and installs its runtime
  code at `0x8888…8888` via `anvil_setCode`. On Lasna the real system contract
  lives there, so `subscribe()` / `requestCallbackV_1_0()` behave the same.
- `react()` is invoked **from** `0x8888…8888` (Anvil impersonation) — exactly
  who calls it on Lasna — and the mock records the callback request as an
  event the test asserts on.
- `save()` is invoked **from** the fake callback-proxy address with the first
  argument set to the reactive contract — exactly what the real proxy does
  (it overwrites the first payload slot with the requester's address).
- The token, vault, callback and reactive contracts are the real,
  unmodified sources from `src/`.

### Deployed (Anvil, fresh random mnemonic each run)

| Contract | Address |
|---|---|
| AutoSaverReactive | `0xf8b7B276758c78AE8551cb0fb553Ed4832acF442` |
| SaveToken (SAVE) | `0xc7ABefE8c7D1fC555813E6b4511081e8fB710184` (= predicted address; script asserts equality) |
| SavingsVault | `0xc7d39fEe08cD4b6b936bFe5272F8AC44A49F1d48` |
| AutoSaverCallback | `0x24d2E0bA3e5DbcCfBC7FCaC6c10C63fA049812E4` |
| MockSystem (test-only) | `0x7b54305786a3a1988d8849dF5E2F10A47392458D`, code installed at SYSTEM `0x8888888888888888888888888888888888888888` |
| User / deployer | `0x5cD980D9121731099C4aA6A82852cB8Bb91582b2` |
| Employer | `0xDDE1FF5908411236aCdbFB81F4BD3370Fe0df5c3` |
| Fake callback proxy | `0x3d6A96B6e9E057385f0F7482BDD895189245FB33` |

### Loop 1 — deposit 1,000 SAVE → 100 SAVE saved

| Step | Tx hash (Anvil) |
|---|---|
| 1. Origin: employer → user, 1,000 SAVE | `0x2825ace7a4cf4768d4f4182103ba4aaacfb57590d347c823726998814b8d884c` |
| 2. Reactive: `react()` from SYSTEM | `0x8576b63d636bc587478589fcc3bd6dd666cf442220b9f776e92bf90c0bf3c85c` |
| 3. Callback: `save()` from proxy | `0xeb08f9b8c9ab93901e8964954a1164a8581cf17a5484f86d12847fcb85a7f8aa` |

Result: `savedBalance(user)` = **100 SAVE** (100000000000000000000 wei). ✔
The reactive receipt contains 3 logs: `DepositSeen`, `CallbackRequested`,
and the mock SYSTEM's `CallbackRequestedV1` — proving the callback request
actually went through the system contract.

### Loop 2 — deposit 500 SAVE → +50 SAVE saved

| Step | Tx hash (Anvil) |
|---|---|
| 1. Origin: employer → user, 500 SAVE | `0x6eeed419674edb8ea128a74dd06f8c63b936a7edea35f40676ab83a15f992069` |
| 2. Reactive: `react()` from SYSTEM | `0xaa9dfbd9237a6e861cc809333a87bdf26200eb4ca2383a9a31c589137b7cfe86` |
| 3. Callback: `save()` from proxy | `0x2e43c55377ac9d92bf495ff2c6ffd0d58050068aa7cbe52dd389681778358a15` |

Result: `savedBalance(user)` = **150 SAVE** (150000000000000000000 wei). ✔

### Loop 3 (negative) — deposit 50 SAVE, below the 100 SAVE threshold

- Origin deposit executed; `react()` ran and emitted **only** `DepositSeen`
  (1 log — no `CallbackRequested`, no mock callback request).
- Vault balance unchanged at **150 SAVE**. ✔ (Below-threshold deposits cost
  nothing and trigger nothing.)

### Auth negative tests (all passed)

- `react()` called from a non-SYSTEM address → reverts. ✔
- `save()` called from a non-proxy address → reverts. ✔
- `save()` called from the proxy but with the wrong reactive sender → reverts. ✔

### Withdraw

- User withdrew 50 SAVE from the vault; `savedBalance(user)` = **100 SAVE**. ✔

**Verdict: all local loop checks passed** (`bash test/local-loop.sh` exit 0;
run again 2026-11-26, full log `test/last-local-run.log`).

---

## Live testnet loop — VERIFIED (26 Nov 2026, re-verified 27 Nov 2026)

Target: origin + destination **Base Sepolia (84532)**, reactive contract on
**Reactive Lasna (5318007)**. Rule in every loop: **save 1000 bps (10%) of
every deposit >= 100 SAVE** to user
`0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76`.

Deployed contracts (all live, code present, verified 27 Nov 2026 ~09:54 UTC):

| Contract | Chain | Address | Explorer |
|---|---|---|---|
| SaveToken (SAVE) | Base Sepolia | `0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d` | https://sepolia.basescan.org/address/0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d |
| SavingsVault | Base Sepolia | `0x74ea40B45E6d829413eBd042C1446d7e6528DC1E` | https://sepolia.basescan.org/address/0x74ea40B45E6d829413eBd042C1446d7e6528DC1E |
| AutoSaverCallback | Base Sepolia | `0x3478756b8C4B0ff6A74619142f20caDF0102Db1C` | https://sepolia.basescan.org/address/0x3478756b8C4B0ff6A74619142f20caDF0102Db1C |
| AutoSaverReactive | Lasna | `0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd` | https://lasna-omni.reactscan.net/address/0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd |

### LIVE LOOP 1 — deposit 1,000 SAVE → 100 SAVE saved (26 Nov 2026)

| Step | Tx hash | Block | Explorer |
|---|---|---|---|
| 1. Origin: employer → user, 1,000 SAVE (Base Sepolia) | `0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b` | 63909963 | https://sepolia.basescan.org/tx/0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b |
| 2. Reactive: `react()` via system contract (Lasna) | `0x543b70d159bcaa1d06e06a4e246448ee428dbbc498df46629f744734b35a34ec` | 9303751 | https://lasna-omni.reactscan.net/tx/0x543b70d159bcaa1d06e06a4e246448ee428dbbc498df46629f744734b35a34ec |
| 3. Callback: `save()` via proxy (Base Sepolia) | `0x4aabff2e2d9c1cdc7be4e4429cf07207d42bda61781b3628b2dd009fba2ac8fc` | 63909967 | https://sepolia.basescan.org/tx/0x4aabff2e2d9c1cdc7be4e4429cf07207d42bda61781b3628b2dd009fba2ac8fc |

Receipts all status 1. The reactive receipt contains `DepositSeen` +
`CallbackRequested` from the reactive contract and `CallbackRequestedV1`
from the system contract `0x8888…8888` — proving the callback request went
through the system contract. The callback receipt contains the SAVE
`Transfer` (user → vault), the vault `Saved` event, and the callback
`Saved` event. Result: `savedBalance(user)` = **100 SAVE**. ✔

### LIVE LOOP 2 — deposit 500 SAVE → +50 SAVE saved (26 Nov 2026)

| Step | Tx hash | Block | Explorer |
|---|---|---|---|
| 1. Origin: employer → user, 500 SAVE (Base Sepolia) | `0x27a886eff3dcf2825ae68ea334273dc378865f7e74c4040ce804aa5d49851af9` | 63910046 | https://sepolia.basescan.org/tx/0x27a886eff3dcf2825ae68ea334273dc378865f7e74c4040ce804aa5d49851af9 |
| 2. Reactive: `react()` via system contract (Lasna) | `0xb25979fea3c1a1a59eafbbb87c909fbae2a130c4c97689c7cb818644d31b0c41` | 9303766 | https://lasna-omni.reactscan.net/tx/0xb25979fea3c1a1a59eafbbb87c909fbae2a130c4c97689c7cb818644d31b0c41 |
| 3. Callback: `save()` via proxy (Base Sepolia) | `0x1ae4040000ee355abb6bec36c7bd8e8dd8f13902293601ebd269662f0cb1c3d9` | 63910051 | https://sepolia.basescan.org/tx/0x1ae4040000ee355abb6bec36c7bd8e8dd8f13902293601ebd269662f0cb1c3d9 |

Receipts all status 1. Result: `savedBalance(user)` = **150 SAVE**. ✔

### LIVE LOOP 3 — deposit 200 SAVE → +20 SAVE saved (27 Nov 2026)

Fresh same-day proof the loop is still live (run 27 Nov 2026 ~09:54 UTC,
`bash script/loop3-live.sh`; origin → vault in under 21 seconds).

| Step | Tx hash | Block | Explorer |
|---|---|---|---|
| 1. Origin: employer → user, 200 SAVE (Base Sepolia) | `0x3e881c0bd1292666ab3afe5e000375ea4fd9f3bd70df75b9ee6d7000377e6376` | 64256689 | https://sepolia.basescan.org/tx/0x3e881c0bd1292666ab3afe5e000375ea4fd9f3bd70df75b9ee6d7000377e6376 |
| 2. Reactive: `react()` via system contract (Lasna) | `0x063926e8b57b4a7e8e78b48b7d4b7a6fc02aee2d82c5dd8a119dcf8565d255d2` | 9367718 | https://lasna-omni.reactscan.net/tx/0x063926e8b57b4a7e8e78b48b7d4b7a6fc02aee2d82c5dd8a119dcf8565d255d2 |
| 3. Callback: `save()` via proxy (Base Sepolia) | `0xaf234539e77a3514ee78b5d862d47e6f28cd1eb0ff51db93e9ce4bebeed30b95` | 64256694 | https://sepolia.basescan.org/tx/0xaf234539e77a3514ee78b5d862d47e6f28cd1eb0ff51db93e9ce4bebeed30b95 |

Receipts all status 1. Result: `savedBalance(user)` = **170 SAVE**. ✔

### Re-verification — 27 Nov 2026 ~09:54 UTC (via `cast`)

- Chain IDs: Base Sepolia 84532, Lasna 5318007. ✔
- Code present: SaveToken 3,907 bytes; SavingsVault 2,511 bytes;
  AutoSaverCallback 5,045 bytes; AutoSaverReactive 7,015 bytes. ✔
- `savedBalance(user)` = 170 SAVE; vault holds 170 SAVE; user holds
  1,530 SAVE (1,700 received across 3 deposits − 170 saved). ✔
- Reactive rule on-chain: user `0x204F…Cd76`, threshold 100 SAVE,
  saveBps 1000 (10%). ✔
- Health: reactive debt on the Lasna system contract = 0; callback debt on
  the Base Sepolia proxy = 0; reactive holds 0.5 REACT; callback holds
  0.005 ETH — both still funded for further loops. ✔

### How the deploy was funded (for the record)

The deployer was funded by grinding the free Coinbase CDP Base Sepolia
faucet (0.0001 ETH/claim, 300 claims, 0.03 ETH total) on 26 Nov 2026 — no
real money was spent anywhere. REACT was bought from the official Reactive
faucet contract on Base Sepolia (`0x2afaFD298b23b62760711756088F75B7409f5967`).
Earlier faucet attempts (Alchemy, Coinbase, Chainstack, PoW, Thirdweb,
Chainlink, Google Cloud) were all captcha/login-gated; details in BUILD_LOG.md.

### Testnet addresses / tx hashes

_All filled — see the tables above._
## Testnet deployment — 2026-11-26T14:38:12Z

- SaveToken (Base Sepolia): 0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d — https://sepolia.basescan.org/address/0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d
- SavingsVault (Base Sepolia): 0x74ea40B45E6d829413eBd042C1446d7e6528DC1E — https://sepolia.basescan.org/address/0x74ea40B45E6d829413eBd042C1446d7e6528DC1E
- AutoSaverCallback (Base Sepolia): 0x3478756b8C4B0ff6A74619142f20caDF0102Db1C — https://sepolia.basescan.org/address/0x3478756b8C4B0ff6A74619142f20caDF0102Db1C
- AutoSaverReactive (Lasna): 0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd — https://lasna-omni.reactscan.net/address/0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd
- Rule: save 1000 bps (10%) of every deposit >= 100 SAVE to 0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76

LIVE LOOP 1: deposit 1000 SAVE | origin_tx=0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b | vault_total_wei=100000000000000000000
LIVE LOOP 2: deposit 500 SAVE | origin_tx=0x27a886eff3dcf2825ae68ea334273dc378865f7e74c4040ce804aa5d49851af9 | vault_total_wei=150000000000000000000

