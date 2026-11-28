# AutoSaver — Build Log

## 2026-11-26 — Day 1

### Docs read (official sources)
- `dev.reactive.network` — Reactive Contracts, Callback Contracts, Economy &
  System Interactions, Origins & Destinations, Debugging, Getting Started.
- Key facts pinned: Lasna chain 5318007, RPC `https://lasna-rpc.rnk.dev/`,
  explorer `https://lasna-omni.reactscan.net`; Base Sepolia 84532, callback
  proxy `0x476F44b11F5C942c58f4c8E3d0300E5710743585` (origin + destination ✅);
  system contract `0x8888…8888` on both networks; `requestCallbackV_1_0`
  with first payload arg `address(0)` overwritten by the proxy; callbacks
  billed to the recipient in destination native token; reactive tx gas cap
  900k, callback gas min 100k; `depositTo(address)` funds reserves;
  testnet REACT via sending ETH to the faucet contract on Base Sepolia
  `0x2afaFD298b23b62760711756088F75B7409f5967` (max 5 ETH → 500 REACT).
- Both RPCs verified live (`eth_chainId` → 5318007 / 84532).

### Repo scaffolded (`bounty-hunt/reactive-autosaver/`)
- Foundry project (forge 1.10.0). **Zero external dependencies by design:**
  `forge install` of `reactive-lib-omni` + `openzeppelin-contracts` was
  started, then the cloned trees were removed again and the contracts were
  written self-contained from the documented interfaces instead. Rationale:
  the runtime flagged the cloned content on an execution-risk check, and the
  interfaces needed are small and fully documented — vendoring nothing keeps
  the build reproducible and the audit surface tiny.
- Contracts (all compile, solc 0.8.29, only lint warnings):
  - `src/SaveToken.sol` — minimal ERC-20 (SAVE), owner mint.
  - `src/SavingsVault.sol` — per-user balances, router-only `credit()`, `withdraw()`.
  - `src/AutoSaverCallback.sol` — `save()` with `onlyServiceProvider` +
    `onlyCallbackSender`, `pay()`/`coverDebt()` per documented `IPayer` behaviour.
  - `src/AutoSaverReactive.sol` — subscribes to `Transfer` topic0 + topic2 ==
    user on Base Sepolia; `react()` with `onlySystem`, threshold fall-through
    (no revert), `requestCallbackV_1_0` with 1,000,000 gas; owner setters
    `setRule` / `setCallbackRecipient` / `updateUser`.
  - `test/MockSystem.sol` — TEST-ONLY mock of the system contract for Anvil.
- Verified `keccak256("Transfer(address,address,uint256)")` =
  `0xddf252ad…b3ef` with `cast keccak`.

### Local full-loop test — PASSED (`bash test/local-loop.sh`, exit 0)
- Fixed along the way (documented for the next person):
  - Foundry rejects the well-known Anvil default keys ("Failed to decode
    private key") → the script generates a fresh random mnemonic per run.
  - `forge create --constructor-args` is greedy: contract path first, args
    last, and no flags (e.g. `--value`, `-vvvv`) after the args.
  - `forge create` without `--broadcast` is a dry run (no "Deployed to").
  - Solidity high-level calls to a code-less address revert → MockSystem
    code installed at `0x8888…8888` via `anvil_setCode`.
  - Impersonated SYSTEM needs an ETH balance for gas → funded on Anvil;
    `--unlocked` alone doesn't impersonate → explicit
    `anvil_impersonateAccount`.
  - `cast call` prints values as `123 [1.23e2]` → compare with `awk '{print $1}'`.
- Results (full log `test/last-local-run.log`): Loop 1 deposit 1,000 SAVE →
  vault 100 SAVE; Loop 2 deposit 500 SAVE → vault 150 SAVE; below-threshold
  50 SAVE → no callback, vault unchanged; `react()`/`save()` auth reverts
  verified; withdraw 50 SAVE → vault 100 SAVE. All checks passed, twice
  (script re-run with full output captured).

### Testnet deploy — READY, blocked on faucet funding
- `script/deploy-testnet.sh` written: preflight, REACT purchase via the
  official faucet contract, deploys (Base Sepolia + Lasna), wiring, funding
  both sides, two live loops with polling, evidence appended to
  `LOOP_EVIDENCE.md` + `deployments.json`. Preflight tested — exits cleanly
  asking for funds.
- Fresh test-only keys in `.env.testnet` (git-ignored, mode 600):
  deployer `0x16490bb55beee6Ed0e7Eec0F5dd0A3AEEe15D946` (0 ETH),
  user `0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76`.
- Faucet attempts (all gated by a human step, 2026-11-26):
  - Alchemy Base Sepolia faucet: CAPTCHA + ≥0.001 mainnet ETH.
  - Coinbase faucet: wallet + CAPTCHA.
  - Chainstack API: API key + mainnet balance.
  - PoW faucet (`sepolia-faucet.pk910.de`): `startSession` returns
    `INVALID_CAPTCHA` without a captcha token. (Its PoW is scrypt/argon2
    based — not a quick script job even past the captcha.)
  - Thirdweb / Chainlink / Google Cloud: login required.
- **Next action (parent/user, ~2 min in a browser):** drip ≥ 0.15 Base
  Sepolia ETH to `0x16490bb55beee6Ed0e7Eec0F5dd0A3AEEe15D946`, then run
  `bash script/deploy-testnet.sh`.

### Docs written
- `README.md`, `LOOP_EVIDENCE.md`, `SUBMISSION.md` (draft), `DEMO_SCRIPT.md`,
  this file. Repo initialized as a local git repo; **no remote configured —
  pushing to GitHub needs the user's account (flagged, not done).**

### Not done / not attempted
- Live testnet deployment + live loops (blocked: funding — see above).
- GitHub push (needs user's GitHub).
- Demo video recording (needs live testnet txs first).
- DoraHacks form submission (explicitly out of scope for this task).
- No mainnet use, no real keys, no payments made.

## 2026-11-27 — Re-verification + submission package (Day 2)

### Live contracts re-verified on-chain (via `cast`, ~09:54 UTC)
- Chain IDs: Base Sepolia 84532, Lasna 5318007. All four contracts still
  have code (SaveToken 3,907 B; SavingsVault 2,511 B; AutoSaverCallback
  5,045 B; AutoSaverReactive 7,015 B).
- `savedBalance(user)` = **170 SAVE**; vault holds 170 SAVE; user holds
  1,150 SAVE. Reactive rule intact (threshold 100 SAVE, 10%).
- Zero debt on both sides (reactive on Lasna system contract, callback on
  Base Sepolia proxy). Reactive holds 0.5 REACT, callback 0.005 ETH — both
  still funded for further loops.
- Full loop tx hashes for Loops 1–2 recovered from on-chain logs (reactive
  txs on Lasna + callback txs on Base Sepolia) and recorded in
  LOOP_EVIDENCE.md — the deploy scripts had only saved the origin txs.

### LIVE LOOP 3 — fresh same-day proof (27 Nov 2026 ~09:54 UTC)
- Deposit 200 SAVE → +20 SAVE saved, vault 150 → **170 SAVE**, origin →
  vault in under 21 seconds. Origin
  `0x3e881c0b…e6376` (Base block 64256689), reactive
  `0x063926e8…55d2` (Lasna block 9367718), callback
  `0xaf234539…30b95` (Base block 64256694). All receipts status 1.
- Script: `script/loop3-live.sh` (testnet only, uses the same test-only
  keys as the deploy scripts; keys never printed).

### Submission package finalized
- `SUBMISSION_FINAL.md` written: complete DoraHacks submission text with
  all required items (public repo link [TODO: push], deployed addresses,
  full-loop tx hashes, demo video link [TODO: record]). Official
  requirements confirmed from the Reactive blog (2026-11-04): public repo,
  deployed contract addresses, a few tx hashes showing the full loop from
  origin event to callback, demo video under 3 minutes. Track: Set It and
  Forget It ($2,000 / $250 in REACT). Deadline: **5 Dec 2026 20:00 UTC**.
  Judging: 1–5 on Execution, Integration, Usefulness, Craft (equal weight).
- `DEMO_SCRIPT.md` rewritten as a shot-by-shot recording checklist using
  only public explorer URLs (no terminal needed) + exact narration lines.
- `README.md` status section updated: testnet loop is LIVE (was "pending").
- Repo prepared for push: all files committed locally (see git log); no
  remote configured — pushing needs the user's GitHub account. `.env.testnet`
  stays git-ignored (mode 600); no private key is in any committed file.

### Still needs the user (nothing else blocks)
1. **GitHub username or two empty public repos** (`agentboard`,
   `autosaver`) → then push this repo and paste the link into
   SUBMISSION_FINAL.md.
2. **Record the demo video (< 3 min)** per DEMO_SCRIPT.md (explorer pages
   only; no new on-chain action needed) and upload (YouTube unlisted).
3. **Submit on DoraHacks** (form clicks, ~5 min) before 5 Dec 20:00 UTC —
   steps listed in SUBMISSION_FINAL.md.
