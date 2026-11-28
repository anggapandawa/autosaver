# AutoSaver — Set It and Forget It

**AutoSaver watches your wallet and saves for you — on-chain, with no bot to
run.** Set a rule once ("save 10% of every deposit of 100 SAVE or more"), and
every time you get paid, a Reactive contract automatically moves that slice
into your savings vault. Payday saves itself.

Built for the **Reactive Omni Buildathon** ("Set It and Forget It" track,
deadline 5 Dec 2026). Testnets only: origin + destination **Base Sepolia**,
reactive contract on **Reactive Lasna**.

## Why this is useful

- **Saving fails because it needs willpower every payday.** AutoSaver removes
  the decision: the save happens in the same moment the money arrives, before
  you can spend it.
- **No bot, no keeper, no server.** The rule lives in a reactive contract.
  If the team behind it disappears, your rule keeps running — it is enforced
  by Reactive Network, not by an off-chain service that can go down.
- **Your money stays yours.** Funds sit in a plain vault contract you can
  withdraw from at any time. No lockup, no yield promises, no custody.
- **You set it once.** One approval (let the callback contract pull the
  saving slice) and one rule (threshold + percentage). Change the rule or the
  watched wallet any time with an owner transaction.

## How it works

```
   Employer pays you                 Reactive Lasna                Base Sepolia
  ┌──────────────┐   Transfer event   ┌───────────────────┐  callback ┌──────────────────┐
  │  SaveToken   │ ────────────────▶  │ AutoSaverReactive │ ────────▶ │ AutoSaverCallback│
  │ (Base Sepolia)│  (to your wallet) │  watches Transfer │           │ pulls 10% of the │
  └──────────────┘                    │  to your address  │           │ deposit from you │
                                      │  amount >= 100?   │           │ (pre-approved)   │
                                      └───────────────────┘           └──────┬───────────┘
                                                                            │ credit
                                                                    ┌───────▼───────────┐
                                                                    │   SavingsVault    │
                                                                    │  your balance:    │
                                                                    │  100 SAVE, 150... │
                                                                    └───────────────────┘
```

1. **Origin event (Base Sepolia).** Your employer pays you in SAVE
   (any ERC-20 works; SAVE is a mock token for the demo). The `Transfer`
   event is the trigger.
2. **Reactive contract (Lasna).** `AutoSaverReactive` subscribes to
   `Transfer` events from the SAVE contract where `to == your wallet`
   (topic2 filter). On each matching log, `react()` checks the amount
   against your threshold. Below threshold: nothing happens (and it does
   not revert — a revert would still be billed). At/above threshold: it
   requests a callback to Base Sepolia.
3. **Callback (Base Sepolia).** The callback proxy calls
   `AutoSaverCallback.save()`, which verifies two things — the caller is
   the official callback proxy, and the injected sender is our reactive
   contract — then pulls `deposit * bps / 10000` SAVE from your wallet
   (you approved the callback contract once) into the `SavingsVault`,
   which credits your balance.
4. **Withdraw any time.** `SavingsVault.withdraw(amount)` returns your
   savings to your wallet.

## Contracts

| Contract | Chain | Purpose |
|---|---|---|
| `src/SaveToken.sol` | Base Sepolia | Mock ERC-20 (SAVE) — stands in for any token you're paid in |
| `src/SavingsVault.sol` | Base Sepolia | Holds per-user savings; only the callback contract can credit |
| `src/AutoSaverCallback.sol` | Base Sepolia | Receives callbacks; pulls the saving slice into the vault |
| `src/AutoSaverReactive.sol` | Lasna | Subscribes to deposits; requests the save callback |
| `test/MockSystem.sol` | Anvil only | TEST-ONLY mock of the Reactive system contract (never deployed to a real chain) |

Design choices worth knowing:
- **Dependency-free.** No external imports — the reactive/callback bases are
  minimal re-implementations of the interfaces documented at
  `dev.reactive.network` (system contract `0x8888…8888`, `subscribe`,
  `requestCallbackV_1_0`, `pay`/`debt` settlement). The repo builds with
  just Foundry.
- **The callback payload's first argument is `address(0)`.** The proxy
  overwrites it with the requesting reactive contract's address — that is
  how the destination authenticates the sender (per the official docs).
- **Funding both sides.** The reactive contract pays for reactions in REACT
  (funded at deploy + `depositTo` reserves on the system contract); the
  callback contract pays for callbacks in Base Sepolia ETH (`depositTo`
  reserves on the callback proxy). A contract in debt receives nothing, so
  both are funded up front; `coverDebt()` is exposed on both.
- **Threshold check without revert.** Below-threshold logs fall through
  silently — the docs warn a reverting `react()` is still billed.

## Status

- ✅ Contracts compile; full loop verified locally on Anvil (twice + negative
  tests) — see [LOOP_EVIDENCE.md](LOOP_EVIDENCE.md).
- ✅ **Live testnet loop VERIFIED** — three live loops ran end-to-end on Base
  Sepolia + Lasna (26–27 Nov 2026): 1,000 SAVE → 100 saved, 500 SAVE → +50,
  200 SAVE → +20. Vault balance now **170 SAVE**. Full tx hashes in
  [LOOP_EVIDENCE.md](LOOP_EVIDENCE.md) and `deployments.json`.
  Re-verified on-chain 27 Nov 2026 ~09:54 UTC (zero debt, both sides funded).

## Run it

### Prerequisites

- [Foundry](https://getfoundry.sh/) (`forge`, `cast`, `anvil`)
- For testnet: a fresh test-only key in `.env.testnet` + ≥ 0.15 Base Sepolia
  ETH (free from a faucet — see below). Never use a real key or mainnet.

### 1. Local full loop (no funds needed)

```bash
forge build
bash test/local-loop.sh   # exit 0 = loop verified twice + negative tests
```

### 2. Testnet deploy + live loops

```bash
# 1. Get free Base Sepolia ETH for the deployer address in .env.testnet
#    (0x16490bb55beee6Ed0e7Eec0F5dd0A3AEEe15D946) from e.g.
#    https://www.alchemy.com/faucets/base-sepolia
# 2. Run the deploy script — it buys testnet REACT, deploys everything,
#    wires it up, funds both sides, and runs the live loop twice:
bash script/deploy-testnet.sh
# 3. Evidence lands in LOOP_EVIDENCE.md + deployments.json
```

### 3. Use it (after deployment)

```bash
# Change the rule (threshold in wei, bps: 1000 = 10%)
cast send --rpc-url https://lasna-rpc.rnk.dev --private-key $KEY $REACTIVE \
  "setRule(uint256,uint256)" 200000000000000000000 1500
# Watch a different wallet
cast send --rpc-url https://lasna-rpc.rnk.dev --private-key $KEY $REACTIVE \
  "updateUser(address)" $NEW_USER
# Withdraw your savings (Base Sepolia)
cast send --rpc-url https://sepolia.base.org --private-key $KEY $VAULT \
  "withdraw(uint256)" 50000000000000000000
# Check your savings
cast call --rpc-url https://sepolia.base.org $VAULT "savedBalance(address)(uint256)" $USER
# Check reactive health / callback delivery
cast call --rpc-url https://lasna-rpc.rnk.dev 0x8888888888888888888888888888888888888888 \
  "debt(address)" $REACTIVE
```

## Addresses & transactions

See [LOOP_EVIDENCE.md](LOOP_EVIDENCE.md) (live testnet addresses + all loop
tx hashes) and `deployments.json`.

## Submission

Track: **Set It and Forget It** — see [SUBMISSION.md](SUBMISSION.md).
Demo script: [DEMO_SCRIPT.md](DEMO_SCRIPT.md). Build notes: [BUILD_LOG.md](BUILD_LOG.md).

## License

MIT. Built during the Reactive Omni Buildathon (Nov–Dec 2026).
