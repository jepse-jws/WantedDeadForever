# Changelog

All notable changes to **Wanted Dead Forever (WDF)** are documented in this file.

## [0.1.0] - 2026-11-29

### Added
- **Open-World PvP Bounty Registry (`Interface: 16001`):** Permanent open-world Azeroth bounty board (Battlegrounds, Arenas, dungeons, and raids excluded) with first-come, first-served claiming and multi-patron bounty stacking.
- **Verified Target Posting Only:** Zero fake or misspelled targets—bounties can only be placed on real encountered enemies via:
  - On-Death Bounty Popup (with multi-attacker Killer Picker fallback)
  - `/bounty <gold> [optional note]` while targeting a hostile player
  - Integrated **Death Notes** tab (`Post Public Bounty`)
  - **Wanted Board** (`Add Gold to Pot`)
- **Two-Lock Direct-Gold "Seal of Trust" (No CoD Required):**
  - Deterministic `[S:XXXXXX]` Seal Token generated on verified open-world kill.
  - **Lock 1 (Poster Side):** Docked Mailbox Assistant with 1-click **Pre-Fill Pay** (Send Money to verified bounty hunter with `[WDF #ID] PAY ... [S:SEAL]` and exact copper). Hooks `SendMail` + `MAIL_SEND_SUCCESS` and verifies real server wallet deduction (`moneyBefore - GetMoney() >= amountCopper`), rejecting removed/short gold and pausing the 24h timer during mail transit.
  - **Lock 2 (Bounty Hunter Side):** Automated Inbox scanner checks Blizzard's server-reported `money >= amountCopper`, exact sender, and Seal Token—automatically stamping **PAID**, boosting Poster Honesty Rating, and unlocking the **Paid Leaderboard**. Empty or short-changed WDF mails trigger a **PAY MISMATCH** alert to suspend posting privileges.
- **Zone Picker, `[MOST WANTED]` Badges & Subtle Unit Tooltip Tags:**
  - Wanted Board includes a 1-click Zone Picker (`All Zones` / `This Zone` / active bounty zones).
  - Outlaws with **3+ patrons** or **20g+ pot** automatically display the **`[MOST WANTED]`** badge.
  - Subtle `WANTED DEAD` / `MOST WANTED` / `Death Notes` unit tooltip tag when click-targeted or within ~50 yards.
- **In-Book Settings Tab, Keybind (`Shift+B`) & Silent Version Check:**
  - Dedicated two-page **Settings** tab (Mute toggle, Alert Volume slider, 8 classic WoW alert sounds with Test preview, 4 Book Size presets, Notification toggles, **Refresh** & Friend Pairing).
  - Native `Bindings.xml` keybinding support defaulting to **`Shift+B`**.
  - Silent version update check across synced peers.
- **Anti-Grief Limits, Timers & Redemption:**
  - Maximum **5 active bounties** per player at a time.
  - **1-hour cooldown** before cancelling an unslain open bounty (with live countdown).
  - **24-hour automatic payment window** after kill (no manual *Unpaid* grief button); overdue contracts automatically suspend posting and exclude the kill from the Leaderboard.
  - **Redemption System:** Suspended posters can click **Redemption** in *Leaderboard → Suspended* or *My Contracts*, pre-fill direct gold mail at any mailbox, and automatically lift their suspension once real gold is dispatched.
- **Integrated Death Notes Grimoire:** Personal PvP grudge book with HD race/sex portraits, class crests, faction emblems, hand-inked tallies, animated red-ink scratch-out & Wax Seal revenge stamps, and automatic one-time import from `DeathNotesDB`.
- **Red Round Wax Seal Raid-Warning Alerts:** Clean floating Raid-Warning style alerts with a stamping crimson Wax Seal (zero beige box) for spotted outlaws, new bounties, claimed kills, and verified payouts.
- **Two-Page User Guide Tab:** Simplified, card-based in-book rules, Direct-Gold Seal of Trust overview, and command reference.
- **Multi-Transport Sync:** Throttled `C_ChatInfo.SendAddonMessage` (`GUILD`, `PARTY`, `RAID`, online Friends & active session peers) plus click-triggered, chat-filtered `WDFWantedNet` channel broadcasts.
