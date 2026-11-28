# AutoSaver — DoraHacks Submission Draft

**Hackathon:** Reactive Omni Buildathon (DoraHacks)
**Track:** Set It and Forget It (1st $2,000 / runner-up $250 in REACT; total pool $5,500)
**Deadline:** 5 December 2026, 20:00 UTC
**Status:** DRAFT — code complete, local loop verified; live testnet loop pending
faucet funding (see blockers). Do NOT submit until the testnet section is filled.

---

## What it is

**AutoSaver** — set a rule once ("save 10% of every deposit ≥ 100 SAVE"), and
every time your wallet gets paid on Base Sepolia, a Reactive contract on
Lasna automatically moves that slice into your savings vault on Base Sepolia.
No bot, no keeper, no server. Your savings are withdrawable at any time.

## Repo

- Public repo link: _TODO — push this local repo to GitHub (public) and paste the link here._
  (Local path: `bounty-hunt/reactive-autosaver/`; git repo initialized locally,
  no remote configured — pushing needs the user's GitHub account.)

## Deployed contracts

| Contract | Chain | Address |
|---|---|---|
| SaveToken (SAVE) | Base Sepolia (84532) | _pending testnet deploy_ |
| SavingsVault | Base Sepolia (84532) | _pending testnet deploy_ |
| AutoSaverCallback | Base Sepolia (84532) | _pending testnet deploy_ |
| AutoSaverReactive | Reactive Lasna (5318007) | _pending testnet deploy_ |

## Full-loop evidence (origin event → reactive tx → callback)

_Live testnet hashes pending — filled by `bash script/deploy-testnet.sh` into
`LOOP_EVIDENCE.md` once the deployer is funded._

Local verification (Anvil, 2026-11-26, `bash test/local-loop.sh`, exit 0):
- Loop 1: deposit 1,000 SAVE → origin `0x2825ace7…884c`, reactive
  `0x8576b63d…c85c`, callback `0xeb08f9b8…f8aa` → vault 100 SAVE.
- Loop 2: deposit 500 SAVE → origin `0x6eeed419…2069`, reactive
  `0xaa9dfbd9…fe86`, callback `0x2e43c553…8a15` → vault 150 SAVE.
- Full hashes + negative tests in [LOOP_EVIDENCE.md](LOOP_EVIDENCE.md).

## Demo video

- Link: _TODO — record per [DEMO_SCRIPT.md](DEMO_SCRIPT.md), < 3 minutes, upload._
- Script + shot-by-shot storyboard: [DEMO_SCRIPT.md](DEMO_SCRIPT.md).

## Judging criteria (self-assessment)

- **Execution:** reactive transactions + callbacks on-chain. Local: verified
  (reactive tx + `CallbackRequestedV1` through the system contract + callback
  tx + vault state change). Testnet: pending funding.
- **Integration:** the reactive contract does the real work — it filters
  deposits by recipient + threshold and computes/routing the save via callback.
  No off-chain component exists in the loop.
- **Usefulness:** automatic saving on every payday is a real personal-finance
  habit problem; the rule runs even if the project disappears.
- **Craft:** dependency-free readable contracts, full local test harness,
  one-command testnet deploy, honest docs (including the funding blocker).

## Blockers before submission

1. **Faucet funding (only blocker).** Deployer
   `0x16490bb55beee6Ed0e7Eec0F5dd0A3AEEe15D946` needs ≥ 0.15 Base Sepolia ETH
   (free faucet, ~2 min in a browser — every scriptable path is captcha- or
   login-gated; details in `LOOP_EVIDENCE.md`). Then run
   `bash script/deploy-testnet.sh` (~10 min) to get live addresses + tx hashes.
2. **Push to public GitHub** (needs the user's GitHub account/remote).
3. **Record the < 3 min demo video** per `DEMO_SCRIPT.md`.
4. **Submit the DoraHacks form** with the repo link, addresses, tx hashes,
   and video link.
