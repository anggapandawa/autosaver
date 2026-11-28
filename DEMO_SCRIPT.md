# AutoSaver — Demo Video Script (< 3 minutes)

**Format:** screen recording with voiceover. No face cam needed. **Total target:
~2:30, hard limit 3:00.** Every shot shows the real product (public explorer
pages) — no slides pretending to be a demo, no fake terminal.

**Key point:** all three live loops are ALREADY on-chain (26–27 Nov 2026).
You do not need to run anything, spend anything, or touch a wallet to record
this. Just open the explorer links below in browser tabs and narrate.

## Prep — do this before pressing record (5 min)

- [ ] Open these 6 tabs (copy-paste the URLs exactly):
  1. **Loop 1 origin (Basescan):**
     https://sepolia.basescan.org/tx/0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b
  2. **Loop 1 reactive (Reactscan Lasna):**
     https://lasna-omni.reactscan.net/tx/0x543b70d159bcaa1d06e06a4e246448ee428dbbc498df46629f744734b35a34ec
  3. **Loop 1 callback (Basescan):**
     https://sepolia.basescan.org/tx/0x4aabff2e2d9c1cdc7be4e4429cf07207d42bda61781b3628b2dd009fba2ac8fc
  4. **Vault (Basescan) — shows the 170 SAVE balance:**
     https://sepolia.basescan.org/address/0x74ea40B45E6d829413eBd042C1446d7e6528DC1E#readContract
     (click `savedBalance`, enter `0x204F41acfa831dd4AF8eDDD61d7EEC9C5300Cd76`, click Query → `170000000000000000000`)
  5. **Reactive contract (Reactscan Lasna):**
     https://lasna-omni.reactscan.net/address/0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd
  6. **Repo README** (open the GitHub repo page once pushed, or the local
     README): shows the "How it works" section + the rule
     "save 10% of deposits ≥ 100 SAVE".
- [ ] Zoom the browser to 110–125% so text is readable on video.
- [ ] Close other tabs/notifications. Silence your phone.
- [ ] Do ONE dry run reading the narration out loud with a timer — if you
     pass 2:45, trim words, never rush the explorer shots.

## Shot-by-shot checklist

| Time | On screen (exact action) | Say this (narration) |
|---|---|---|
| 0:00–0:15 | Tab 6 (README). Point at the title "AutoSaver — Set It and Forget It" and the rule line. | "Every payday, most of us mean to save — and then we spend it first. AutoSaver flips that: the saving happens the moment the money arrives, on-chain, with no bot to run." |
| 0:15–0:35 | Tab 6, scroll to the "How it works" section. Walk through the three steps: deposit on Base Sepolia → reactive contract on Lasna → callback back to Base Sepolia. | "You set one rule: save ten percent of every deposit over one hundred. A reactive contract on Lasna watches your wallet on Base Sepolia. When a deposit lands, it fires a callback that moves the slice into your vault." |
| 0:35–0:55 | Tab 5 (reactive contract on Reactscan). Scroll to the contract name/address. Then Tab 4 (vault) — show the `savedBalance` query returning 170 SAVE. | "Everything is deployed on testnet: a token, a vault and a callback on Base Sepolia, and the reactive contract on Lasna. One approval, one rule — done. And here is the proof: the vault already holds one hundred seventy SAVE." |
| 0:55–1:25 | **Loop 1, live evidence.** Tab 1 (origin tx): point at From `0x1649…946`, To = token, and the Transfer log for 1,000 SAVE. Switch to Tab 2 (reactive tx): point at the DepositSeen and CallbackRequested logs. Switch to Tab 3 (callback tx): point at the Transfer into the vault and the Saved event for 100 SAVE. | "Watch loop one: the employer pays one thousand. The deposit event reaches Lasna, the reactive contract fires, the callback lands back on Base — and one hundred is already in the vault. Nobody clicked anything." |
| 1:25–1:50 | Tab 4 (vault) again — savedBalance 170 SAVE. Say the two numbers: Loop 2 added 50 (500 deposit), Loop 3 added 20 (200 deposit, 27 November). If you want, open the Loop 3 origin tx in a new tab: https://sepolia.basescan.org/tx/0x3e881c0bd1292666ab3afe5e000375ea4fd9f3bd70df75b9ee6d7000377e6376 | "Second payday, same thing — five hundred in, fifty saved. And a third run on 27 November: two hundred in, twenty saved, vault now at one-seventy. A deposit under the threshold? Nothing happens — the rule only fires when it should." |
| 1:50–2:10 | Tab 4 (vault). Point at the contract name "SavingsVault" and the `withdraw` function in the Write Contract tab (do NOT click it — just show it exists). | "It's your money. Withdraw any time — no lockup, no permission, no yield promise. A piggy bank, not a product." |
| 2:10–2:30 | Closing card: type or show a plain text file with: repo link, the four contract addresses, "Set it and forget it." | "AutoSaver: set the rule once, and every payday saves itself. Code and full transaction evidence are in the repo." |

## After recording

- [ ] Watch it back once: total under 3:00, voiceover audible, every tx hash
      on screen matches `LOOP_EVIDENCE.md` (compare the three origin hashes).
- [ ] Upload as **YouTube Unlisted** (title: "AutoSaver — Set It and Forget
      It (Reactive Omni Buildathon)").
- [ ] Paste the video link into `SUBMISSION_FINAL.md` sections 1 and 8.
- [ ] If anything on screen looks wrong (a tab failed to load, a number
      doesn't match), re-record just that shot — don't fake it.

## All explorer links in one place (copy-paste)

- Origin Loop 1: https://sepolia.basescan.org/tx/0x16aed86a9a78c18123e31df787a06a166a47414fd3eb1c72c7822e972fa4631b
- Reactive Loop 1: https://lasna-omni.reactscan.net/tx/0x543b70d159bcaa1d06e06a4e246448ee428dbbc498df46629f744734b35a34ec
- Callback Loop 1: https://sepolia.basescan.org/tx/0x4aabff2e2d9c1cdc7be4e4429cf07207d42bda61781b3628b2dd009fba2ac8fc
- Origin Loop 2: https://sepolia.basescan.org/tx/0x27a886eff3dcf2825ae68ea334273dc378865f7e74c4040ce804aa5d49851af9
- Reactive Loop 2: https://lasna-omni.reactscan.net/tx/0xb25979fea3c1a1a59eafbbb87c909fbae2a130c4c97689c7cb818644d31b0c41
- Callback Loop 2: https://sepolia.basescan.org/tx/0x1ae4040000ee355abb6bec36c7bd8e8dd8f13902293601ebd269662f0cb1c3d9
- Origin Loop 3: https://sepolia.basescan.org/tx/0x3e881c0bd1292666ab3afe5e000375ea4fd9f3bd70df75b9ee6d7000377e6376
- Reactive Loop 3: https://lasna-omni.reactscan.net/tx/0x063926e8b57b4a7e8e78b48b7d4b7a6fc02aee2d82c5dd8a119dcf8565d255d2
- Callback Loop 3: https://sepolia.basescan.org/tx/0xaf234539e77a3514ee78b5d862d47e6f28cd1eb0ff51db93e9ce4bebeed30b95
- Vault: https://sepolia.basescan.org/address/0x74ea40B45E6d829413eBd042C1446d7e6528DC1E
- Reactive contract: https://lasna-omni.reactscan.net/address/0x8FF00a794dD7541e130A3f0Bd35f69f7104b95bd
- SaveToken: https://sepolia.basescan.org/address/0x9AdEDE498B1C8f7d4A8fC8D5Bc08Cb3D8F3ac81d
- Callback contract: https://sepolia.basescan.org/address/0x3478756b8C4B0ff6A74619142f20caDF0102Db1C
