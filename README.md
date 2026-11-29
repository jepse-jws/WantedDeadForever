# WDF — Wanted Dead Forever

**A Open-World PvP Bounty Registry, Direct-Gold Seal of Trust, Paid Leaderboard, and Integrated Death Notes Grimoire for World of Warcraft: Forever.**

---

## Core Features

- **100% Verified Real Targets Only:** No fake names or typos. Bounties can only be placed on real, encountered hostile players via:
  1. **On-Death Popup** when slain in Open-World Azeroth.
  2. **`/bounty <gold> [optional note]`** while targeting an enemy player.
  3. **Death Notes Tab** (`Post Public Bounty` on any recorded PvP killer).
  4. **Wanted Board** (`Add Gold to Pot` to stack gold onto an active outlaw).
- **Open-World Azeroth Only:** Battlegrounds, Arenas, dungeons, and raids are excluded.
- **Permanent Registry, Zone Picker & Most Wanted:** Bounties never expire until slain. Filter the Wanted Board by **All Zones**, **This Zone**, or any active outlaw zone. Multiple patrons' bounties stack into one pot—targets with **3+ patrons** or **20g+ pot** earn the **`[MOST WANTED]`** badge.
- **Two-Lock Direct-Gold "Seal of Trust"**
- **Anti-Grief Limits, Timers & Redemption:**
  - **Max 5 active bounties** per player at a time (default reward `1g`).
  - **1-hour wait** before an unslain open bounty can be cancelled.
  - **24-hour automatic payment window** after a target is slain (no manual *Unpaid* button that could be abused to grief).
  - **Redemption:** Posters suspended for missing a 24h payment can click **Redemption** in *Leaderboard → Suspended* and mail the owed gold directly at any mailbox to restore posting privileges.
- **Integrated Death Notes Grimoire & Subtle Tooltip Tags:** Tracks personal PvP killers with hand-inked tallies, portraits, animated crimson scratch-out & Wax Seal stamps on revenge, and shows a subtle `WANTED DEAD` / `MOST WANTED` unit tooltip line when a target is click-targeted or within ~50 yards.
- **In-Book Settings, Keybind & Update Check:** Press **`Shift+B`** (customizable in WoW Keybindings) to toggle the ledger. Includes an in-book **Settings** tab (Mute, Alert Volume slider, 8 selectable WoW alert sounds with live preview, Book Size presets, Refresh & Friend Pairing) and silent version update notices.

---

## Installation

1. Download the latest release zip (or clone this repository).
2. Extract so the folder path is:
   ```text
   World of Warcraft/_forever_/Interface/AddOns/WantedDeadForever/WantedDeadForever.toc
   ```
3. Restart World of Warcraft: Forever and enable **Wanted Dead Forever** on the AddOns menu.

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/wdf` or `/wanted` | Open or close the Wanted Dead Forever ledger |
| `/bounty <gold> [note]` | Place a verified bounty on your currently targeted enemy player |
| `/wdf guide` | Open the in-book 2-page User Guide |
| `/wdf sync [Name]` | Sync the bounty registry with guild, party, friends, or a specific player |
| `/wdf peer <FriendName>` | Pair directly with an online friend for whisper sync |
| `/wdf scale <0.75-2.5>` | Resize the parchment book frame |
| `/wdf minimap` | Toggle the Crimson Wax Seal minimap button |
| `/wdf help` | Print all commands |

---


## Fair Play & In-Game Gold Only

- **100% In-Game Gold Only:** Wanted Dead Forever is strictly for emergent Open-World PvP and RP mercenary gameplay using normal in-game gold and standard in-game mail. Real-money trading (RMT) is strictly prohibited.
- **Zero Automation:** WDF never sends mail or gold automatically—it only assists with pre-filling Blizzard's standard mailbox UI; every action requires a direct player click.
- **No Harassment / One-Kill Contracts:** Bounties can only be placed on verified encountered enemy players, close automatically after a single open-world kill, never spam public chat channels, and are meant for lighthearted faction PvP—never targeted harassment or griefing.

---

## License

MIT — see [LICENSE](LICENSE).
