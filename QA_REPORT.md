# QA Report — AutoSaver (Reactive Omni Buildathon)

**Auditor:** Tim QA (independent — did not build this project)
**Date:** 27 Nov 2026, ~17:54 WIB
**Scope:** read-only audit. No code changed, no deploy, no commit, no submit.
**Verdict: READY TO SUBMIT (pending aa's two steps: GitHub push + demo video). 4 minor documentation fixes recommended, none blocking.**

---

## Checks

### 1. All 4 contracts have code on-chain — PASS
Chain IDs verified: Base Sepolia **84532**, Lasna **5318007**. Runtime code present (measured with `cast code`, 27 Nov ~17:54 WIB):
- SaveToken `0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d` — 1,952 bytes
- SavingsVault `0x74ea40B45E6d829413eBd042C1446d7e6528DC1E` — 1,254 bytes
- AutoSaverCallback `0x3478756b8C4B0ff6A74619142f20caDF0102Db1C` — 2,521 bytes
- AutoSaverReactive `0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd` — 3,506 bytes

Note on the figures in LOOP_EVIDENCE.md (3,907 / 2,511 / 5,045 / 7,015): those are the *character counts* of the `cast code` output including the `0x` prefix and trailing newline (e.g. 1,952 bytes = 3,904 hex chars + `0x` + newline = 3,907). Same contracts, different measurement — not a discrepancy.

### 2. savedBalance is 170 SAVE — PASS
`savedBalance(0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76)` on the vault = **170000000000000000000 wei = 170 SAVE**. Cross-checked: the vault's SAVE token balance is also 170 SAVE. User's SAVE balance is 1,530 SAVE, consistent with the three loops (1,700 SAVE received − 170 saved). See Minor issue 1 for a doc figure that disagrees with this.

### 3. All 3 loop tx hashes verified — PASS
Every receipt queried live with `cast receipt`; all **status 0x1**, blocks match SUBMISSION_FINAL.md exactly:
- Loop 1: origin `0x16aed86a…4631b` block 63909963; reactive `0x543b70d1…a34ec` block 9303751; callback `0x4aabff2e…ac8fc` block 63909967.
- Loop 2: origin `0x27a886ef…51af9` block 63910046; reactive `0xb25979fe…0c41` block 9303766; callback `0x1ae40400…c3d9` block 63910051.
- Loop 3: origin `0x3e881c0b…e6376` block 64256689; reactive `0x063926e8…55d2` block 9367718; callback `0xaf234539…30b95` block 64256694.

### 4. Funding / debt health — PASS
Reactive contract holds **0.5 REACT** on Lasna; callback holds **0.005 ETH** on Base Sepolia; `debt()` = **0** on both the Lasna system contract and the Base Sepolia callback proxy. Matches LOOP_EVIDENCE.md.

### 5. SUBMISSION_FINAL.md complete and consistent — PASS
- Section 4 contract addresses match `deployments.json` and LOOP_EVIDENCE.md exactly.
- Section 5 hashes/blocks match the live receipts verified above.
- Track "Set It and Forget It", prizes ($2,000 / $250 in REACT), judging criteria (1–5, four equally weighted), and the submission requirements were verified verbatim against the official Reactive blog (2026-11-04): "When you submit, include a link to your public repository, your deployed contract addresses, a few transaction hashes showing the full loop from origin event to callback, and a demo video under three minutes." (blog lines 76–77).
- Sections 1, 7, 8 honestly mark the repo link and video as TODO (user steps). Pre-submit checklist is complete and correct.

### 6. No secret material staged or committed — PASS
- Nothing staged (`git diff --cached` empty). Repo clean at commit `334b878` (2 commits).
- `.env.testnet` is gitignored and appears in **0** commits; **0** `PRIVATE_KEY=<64-hex>` lines in full git history.
- Keyword hits in tracked files are variable *names* only (`TEST_PRIVATE_KEY`, `$KEY` in scripts/docs) — no values.
- 64-hex strings in tracked files are event-topic hashes (e.g. Transfer `0xddf252ad…`, topic `0xa65f96fc…` in `src/AutoSaverReactive.sol`) and public Anvil/live tx hashes — not keys.
- Note: `.env.testnet` on disk holds testnet-only keys (values deliberately not reproduced in this report). It must stay gitignored; it is not part of any commit.

### 7. Demo script followable — PASS with minor issues (see Minor 2–3)
Timing fits: shots total **~2:30**, hard limit 3:00. All 13 explorer links use the tx hashes / contract addresses verified live above; the vault `savedBalance` readContract query was verified directly (function exists, returns 170 SAVE). Tab 6 (README) has a local fallback if the repo is not pushed yet.

---

## Issues (ranked)

### MINOR 1 — LOOP_EVIDENCE.md states the wrong user SAVE balance
Re-verification section says "user holds 1,150 SAVE (10,000 minted − 1,700 deposited, of which 170 saved)". Live balance is **1,530 SAVE** (1,700 received − 170 saved); the arithmetic in the parenthesis does not produce 1,150 either. The submission-critical figure (vault 170 SAVE) is correct; only this side figure is wrong.
**Fix:** change to 1,530 SAVE with the correct derivation (1,700 received across 3 deposits − 170 saved).

### MINOR 2 — DEMO_SCRIPT.md references a README architecture diagram that does not exist
Shot 0:15–0:35 says "Tab 6, scroll to the architecture diagram. Point at the three boxes: Base Sepolia → Lasna → Base Sepolia." No "diagram" exists anywhere in README.md, SUBMISSION.md, or SUBMISSION_FINAL.md — the README has a text "How it works" section only (verified by grep).
**Fix:** either add a small ASCII architecture diagram to the README (three boxes + arrows) or rewrite the shot to point at the "How it works" text / the closing card.

### MINOR 3 — DEMO_SCRIPT.md "yesterday" wording will go stale
Shot 1:25–1:50 says "And yesterday we ran it again: two hundred in, twenty saved" (Loop 3, 27 Nov). If the video is recorded after 28 Nov, "yesterday" is wrong.
**Fix:** say "and a third run on 27 November" instead.

### MINOR 4 — Deadline time 20:00 UTC not confirmed from the official blog
The blog confirms the date ("runs until December 5th") but gives no time; the 20:00 UTC in SUBMISSION_FINAL.md presumably comes from the DoraHacks page, which the execution team could not read (JS-heavy). Date is confirmed; time is not independently confirmed.
**Fix:** re-confirm the exact cutoff on the DoraHacks page at submit time; do not leave submission to the last day either way.

---

## Verdict
**READY TO SUBMIT** once aa provides the GitHub push and records the demo video. Recommended before recording: fix Minor 2 (diagram shot) and Minor 3 ("yesterday"), and correct Minor 1 in LOOP_EVIDENCE.md — all are quick documentation edits, none block submission. Submit before **5 Dec 2026 20:00 UTC** (6 Dec 03:00 WIB).
