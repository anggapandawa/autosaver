# AutoSaver — DoraHacks Submission (FINAL)

**Hackathon:** Reactive Omni Buildathon (DoraHacks)
**Track:** Set It and Forget It — 1st $2,000 / runner-up $250 (paid in REACT)
**Deadline:** **5 December 2026, 20:00 UTC** (6 Dec 03:00 WIB)
> Note: the date (5 Dec) is confirmed from the official Reactive blog;
> the 20:00 UTC hour comes from the DoraHacks page (JS-heavy, could not be
> re-read at prep time). Re-confirm the exact cutoff hour on the DoraHacks
> page at submit time, and do not leave submission to the last day.
**Team:** Angga (builder) + Muse (AI agent)
**Status:** READY TO SUBMIT except two user steps (see checklist at the bottom).
Submission page: https://dorahacks.io/hackathon/reactive-omni-buildathon/detail

---

## 1. What the DoraHacks form needs (official requirements)

Confirmed from the official Reactive blog (2026-11-04,
https://blog.reactive.network/reactive-omni-buildathon-thirty-days-to-find-out-what-one-second-buys/):

> "When you submit, include a link to your public repository, your deployed
> contract addresses, a few transaction hashes showing the full loop from
> origin event to callback, and a demo video under three minutes."

| Required item | Status | Value / location |
|---|---|---|
| Public repository link | ⏳ TODO (user) | Push this repo to GitHub (public) and paste the link here |
| Deployed contract addresses | ✅ READY | Section 4 below |
| Tx hashes showing the full loop (origin → reactive → callback) | ✅ READY | Section 5 below (3 complete loops) |
| Demo video under 3 minutes | ⏳ TODO (user) | Record per `DEMO_SCRIPT.md`, upload (YouTube unlisted), paste link here |
| Track selection | ✅ | Set It and Forget It |

Judging (Reactive team, 1–5 on four equally weighted criteria): **Execution**
(does it run — reactive txs + callbacks on-chain), **Integration** (does the
reactive contract do real work), **Usefulness** (does it solve a real problem),
**Craft** (readable code, working demo, docs someone else could follow).
Self-assessment against each criterion is in section 6.

---

## 2. Title + short description (paste into the form)

**Title:** AutoSaver — Set It and Forget It

**Short description (paste-ready):**
> AutoSaver watches your wallet and saves for you — on-chain, with no bot to
> run. Set a rule once ("save 10% of every deposit of 100 SAVE or more"), and
> every time you get paid, a Reactive contract automatically moves that slice
> into your savings vault. Payday saves itself.

---

## 3. Full description (paste into the form)

**The problem.** Saving fails because it needs willpower on every payday.
People mean to save, then spend first. Existing "auto-save" apps are
off-chain services: they can go down, get acquired, or quietly change the
rules — and they hold your money or your keys.

**What AutoSaver does.** You set one rule on-chain — threshold + percentage —
and approve the callback contract once. From then on, every qualifying
deposit to your wallet triggers the full loop with zero clicks:

1. **Origin event (Base Sepolia).** Your employer pays you in SAVE (any
   ERC-20 works; SAVE is a mock token for the demo). The `Transfer` event is
   the trigger.
2. **Reactive contract (Lasna).** `AutoSaverReactive` subscribes to
   `Transfer` events from the SAVE contract where `to == your wallet`. On
   each matching log, `react()` checks the amount against your threshold.
   Below threshold it falls through silently (a revert would still be
   billed). At/above threshold it requests a callback to Base Sepolia.
3. **Callback (Base Sepolia).** The callback proxy calls
   `AutoSaverCallback.save()`, which verifies the caller is the official
   callback proxy and the injected sender is our reactive contract, then
   pulls `deposit × 10%` SAVE from your wallet (pre-approved once) into the
   `SavingsVault`, which credits your balance.
4. **Withdraw any time.** `SavingsVault.withdraw(amount)` returns your
   savings. No lockup, no yield promises, no custody.

**Why it fits "Set It and Forget It".** The rule lives in a reactive
contract, enforced by Reactive Network — not by an off-chain service that
can disappear. If the team behind it vanishes, your rule keeps running.
Speed matters less here than usefulness: the question is whether you would
actually leave it running — and a rule that saves 10% of every payday, with
your money withdrawable at any time, is exactly that.

**Design notes.**
- Dependency-free: no external imports. The reactive/callback bases are
  minimal re-implementations of the interfaces documented at
  `dev.reactive.network` (system contract `0x8888…8888`, `subscribe`,
  `requestCallbackV_1_0`, `pay`/`debt` settlement). Builds with just Foundry.
- The callback payload's first argument is `address(0)`; the proxy
  overwrites it with the requesting reactive contract's address — that is
  how the destination authenticates the sender (per the official docs).
- Both sides are funded up front (reactive pays in REACT, callback pays in
  Base Sepolia ETH); a contract in debt receives nothing, so `coverDebt()`
  is exposed on both.
- Change the rule (`setRule`) or the watched wallet (`updateUser`) any time
  with an owner transaction.

**How to run it (from the README).**
```bash
forge build
bash test/local-loop.sh   # local full loop on Anvil, exit 0 = verified
# Testnet: bash script/deploy-testnet.sh  (deploys + runs live loops)
```

---

## 4. Deployed contracts (testnet)

| Contract | Chain | Address |
|---|---|---|
| SaveToken (SAVE) | Base Sepolia (84532) | `0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d` |
| SavingsVault | Base Sepolia (84532) | `0x74ea40B45E6d829413eBd042C1446d7e6528DC1E` |
| AutoSaverCallback | Base Sepolia (84532) | `0x3478756b8C4B0ff6A74619142f20caDF0102Db1C` |
| AutoSaverReactive | Reactive Lasna (5318007) | `0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd` |

Rule on-chain: save **1000 bps (10%)** of every deposit **≥ 100 SAVE** to
user `0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76`.
Verified live 27 Nov 2026 ~09:54 UTC (all contracts have code, vault balance
170 SAVE, zero debt on both sides). Explorer links in `LOOP_EVIDENCE.md`.

---

## 5. Full-loop evidence (origin event → reactive tx → callback)

Rule: save 10% of every deposit ≥ 100 SAVE. Full tables, receipts and
explorer links: `LOOP_EVIDENCE.md`.

### Loop 1 — deposit 1,000 SAVE → 100 SAVE saved (26 Nov 2026)

| Step | Tx hash | Block |
|---|---|---|
| Origin (Base Sepolia) | `0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b` | 63909963 |
| Reactive (Lasna) | `0x543b70d159bcaa1d06e06a4e246448ee428dbbc498df46629f744734b35a34ec` | 9303751 |
| Callback (Base Sepolia) | `0x4aabff2e2d9c1cdc7be4e4429cf07207d42bda61781b3628b2dd009fba2ac8fc` | 63909967 |

Vault after loop: **100 SAVE**. All receipts status 1. Reactive receipt
contains `DepositSeen` + `CallbackRequested` and the system contract's
`CallbackRequestedV1`.

### Loop 2 — deposit 500 SAVE → +50 SAVE saved (26 Nov 2026)

| Step | Tx hash | Block |
|---|---|---|
| Origin (Base Sepolia) | `0x27a886eff3dcf2825ae68ea334273dc378865f7e74c4040ce804aa5d49851af9` | 63910046 |
| Reactive (Lasna) | `0xb25979fea3c1a1a59eafbbb87c909fbae2a130c4c97689c7cb818644d31b0c41` | 9303766 |
| Callback (Base Sepolia) | `0x1ae4040000ee355abb6bec36c7bd8e8dd8f13902293601ebd269662f0cb1c3d9` | 63910051 |

Vault after loop: **150 SAVE**. All receipts status 1.

### Loop 3 — deposit 200 SAVE → +20 SAVE saved (27 Nov 2026)

Fresh same-day proof the loop is still live (origin → vault in < 21 s).

| Step | Tx hash | Block |
|---|---|---|
| Origin (Base Sepolia) | `0x3e881c0bd1292666ab3afe5e000375ea4fd9f3bd70df75b9ee6d7000377e6376` | 64256689 |
| Reactive (Lasna) | `0x063926e8b57b4a7e8e78b48b7d4b7a6fc02aee2d82c5dd8a119dcf8565d255d2` | 9367718 |
| Callback (Base Sepolia) | `0xaf234539e77a3514ee78b5d862d47e6f28cd1eb0ff51db93e9ce4bebeed30b95` | 64256694 |

Vault after loop: **170 SAVE**. All receipts status 1.

Local verification (Anvil, `bash test/local-loop.sh`, exit 0): same three
loops plus a below-threshold negative test (50 SAVE → no callback, vault
unchanged) and auth reverts for `react()`/`save()` — see `LOOP_EVIDENCE.md`.

---

## 6. Judging criteria — self-assessment

- **Execution (5/5):** three complete live loops on testnet, every receipt
  status 1, plus a same-day re-run (Loop 3) proving the system is still
  live — not a one-off deploy. A fourth loop can be run any time
  (`bash script/loop3-live.sh` pattern).
- **Integration (5/5):** the reactive contract does the real work — it
  filters deposits by recipient + threshold, computes the saving slice, and
  routes it via callback. There is no off-chain component anywhere in the
  loop: no bot, no keeper, no server.
- **Usefulness (4/5):** automatic saving on every payday is a real
  personal-finance habit problem; the rule keeps running even if the project
  disappears, and funds stay withdrawable. (Honest caveat: the demo token
  is a mock SAVE; the same contracts work with any ERC-20 a user is paid in.)
- **Craft (5/5):** dependency-free readable contracts, a full local test
  harness (`test/local-loop.sh`), one-command testnet deploy, and honest
  docs — including the funding grind and the exact verification steps in
  `BUILD_LOG.md` and `LOOP_EVIDENCE.md`.

---

## 7. Repository

- Public repo link: **TODO — push this repo to GitHub (public) and paste the link here.**
  Local repo: `bounty-hunt/reactive-autosaver/` (clean, committed, no
  remote yet). Contents: `src/` (4 contracts), `test/` (MockSystem +
  local-loop harness), `script/` (deploy + live-loop scripts), `README.md`,
  `LOOP_EVIDENCE.md`, `BUILD_LOG.md`, `DEMO_SCRIPT.md`, `deployments.json`.
  `.env.testnet` (test-only keys) is git-ignored and never committed.

## 8. Demo video

- Link: **TODO — record per `DEMO_SCRIPT.md` (< 3 min), upload (YouTube unlisted), paste the link here.**
- The video shows the three live loops on public explorer pages
  (Basescan + Reactscan) with voiceover — no new on-chain action needed.

---

## 9. Pre-submit checklist (for the user)

- [ ] Push this repo to a public GitHub repo (needs your GitHub username or
      an empty repo named `autosaver`) and paste the link into sections 1 & 7.
- [ ] Record the demo video (< 3 min) per `DEMO_SCRIPT.md` and paste the
      link into sections 1 & 8.
- [ ] Open https://dorahacks.io/hackathon/reactive-omni-buildathon/detail,
      register / pick track **Set It and Forget It**, and submit the form
      with: title, short + full description (sections 2–3), repo link,
      contract addresses (section 4), tx hashes (section 5), video link.
- [ ] Submit before **5 Dec 2026 20:00 UTC** (6 Dec 03:00 WIB) — re-confirm
      the exact cutoff hour on the DoraHacks page when submitting.
- [ ] After submitting, save the DoraHacks submission confirmation/URL in
      `BUILD_LOG.md`.

Nothing else blocks submission. No payment, no mainnet use, no real keys
anywhere in this package.
