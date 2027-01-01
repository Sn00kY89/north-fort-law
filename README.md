# CODENAME: NORTH FORT LAW

A **VISE package for GTA VI (VODKA)**: raid the game's gang hideouts with the police on your side.
The whole mod is one folder in `packages`. Its phone app is drawn by **phone-kit**, a separate plugin (see Requirements).

**Latest version: 0.9.0** - Hargrove on WhatUp, with your replies, and an armchair in the trailer. [Download](https://github.com/Sn00kY89/north-fort-law/releases/latest) | [What changed](CHANGELOG.md)

---

## What it does

- **A story.** Lieutenant Hargrove, SWAT, thinks somebody warns the gangs before his raids. He texts Jason, meets him in person at night and puts him to the test; then he orders one raid at a time and wants to see him again at every promotion. His texts are in **WhatUp**, the phone's own messages app, with his name and picture: press up when one comes in to open the chat. **You can answer him:** pick a reply under his last message, for example to confirm an order, have him repeat the place, turn the order down or ask how much is waiting for you. Only with Jason: when you play as Lucia, the contact and the chat are not on the phone at all. The meetings are voiced in English, with subtitles.
- **Two places in Balsero, a few hundred metres apart.** The **trailer** is your hideout: the gear is in a metal locker, and your pay waits in the safe. Its front door opens by itself when you come. **Paradise Taxi** is the cover: the contraband goes into the old wreck in its workshop. The cab and the people inside go away as you arrive, so you can drive in and shut the door.
- **Assault gear.** At the metal locker in the trailer you put on a SWAT-style outfit built on top of your own clothes. Taking it off later gives your clothes back.
- **Gun locker (optional).** With **Homestead** 0.6.0 or later, a gun locker stands in the trailer: press the prompt in front of it to open the game's own weapon page. Without Homestead it is not there, and nothing else changes. The first time, the 3D weapon can take a few seconds to appear.
- **An armchair in the trailer.** Press the prompt in front of it to sit down, as Jason or as Lucia. Move, or press the prompt again, to get up. You also get up by yourself if you are hit, if somebody shoots nearby or if a story mission starts. If you have **Sit Anywhere**, its key to pass the time works here too.
- **Paradise Taxi app on the phone.** Outside it is the dull app of a taxi firm, and that is all Lucia ever sees. With Jason, **Y** opens the black side: a summary, the order with the hideout's file (map, distance, and a handwritten note by Hargrove for each of the 41 hideouts), rank and pay (Left / Right to change page, X twice to confirm, B back to the taxis). The new look needs **phone-kit** (see Requirements); without it you get a simpler app that does the same things, without the summary, the map and the notes.
- **41 hideouts of the game**, given out one by one by Hargrove. The whole list opens only at the highest rank, Commander:
  - the 15 criminal camps;
  - the 26 bases of the 8 gangs: Guardia Brothers, Final Chapter, Kingfishers, Kolt & Associates, Polilla Negra, M7, PTT Youngin and San4San.

  The list is sorted by distance, with drug hideouts first.
- **The police are on your side.** While you wear the gear the police ignore you and you get no stars. It lasts as long as you wear it: take it off when you are done (Hargrove reminds you). The shootout at the hideout (your shots or the gang's) brings the game's police, who go after the gang.
- **Call the squad.** When you get to the hideout Hargrove texts you: answer him, and he sends it. Or use the app: near the hideout (within 170 m) the order page shows a button, Squad: **Y** on the pad or the keyboard. Hargrove's two men arrive in a Police Buffalo Classic, or on foot if there is no road, and stay with you: they follow you, open fire only once the raid has started, and cannot be killed. At most 3 calls per operation, 60 s apart.
- **Several bags.** The operation stays open after a hand-in: bring the other bags, then finish it from the app with **X**, or answer Hargrove that you are done. Only the bag on your shoulder is handed in: with a second one in your hand, swap them and hand in again. Pay and open operation are kept in the story save, so loading an older save brings both loot and pay back.
- **On the map.** The trailer has a police shield, the workshop a taxi.
- **Hideout memory.**
  - The script remembers the hideouts you cleared or found empty, and shows them greyed out with the days until the gang should return.
  - If you are inside the hideout and no gang member shows up within 20 s (60 s for PTT Youngin), it counts as empty.
  - Drug camps you drive past are added to the app on their own.
- **Contraband pays.** The game's own illegal items you pick up during a successful raid (drugs, cash bags, gold…) are handed in at the **old Impaler rusting in the Paradise Taxi workshop**: stand behind it with the bag on your shoulder, and the prompt shows what it is worth. Jason puts the bag in the trunk and shuts it, and the bag is gone. If a cab with contraband in its trunk is still there, its trunk is used instead. What you already carried when the operation started does not count, and nothing counts outside a cleared operation. At midnight (game time) they are collected and your share waits in cash in the **safe in the trailer** (Jason only): read the code on the green note under the workbench, type it in and take your cut. You never carry more than $20,000: the rest stays in the safe.
- **Ranks.** Your share grows with your rank, from 20% as a Recruit to 60% as a Commander. One operation pays at most $20,000.
- **Six languages:** English, Italian, Spanish, French, German and Brazilian Portuguese. The mod always uses the language set in the game (English if it is not one of these). Voices are in English.

## Requirements

- GTA VI on VODKA with **[VISE](https://github.com/letilav0/VISE)** 1.0.0 or later (last tested on 1.2.6), and its standard `scripts/lib` modules: `game_ui`, `menu_bridge`, `prompt_helpers` and `npc_director`.
- **[phone-kit](https://github.com/dazacode/phone-kit)** by dazacode (tested on 0.3.0), which draws the phone app. Recommended: without it the mod works, with a simpler app. It is a separate download: install it first, following its own page. It needs Windows 10 or 11 with the Microsoft Edge WebView2 runtime (part of Windows 11), and uses about 300-500 MB of memory once an app is open. If you already have a mod that uses it, such as Vice Business Empire, you have it.
- Optional: **Homestead** by seven, 0.6.0 or later, for the gun locker in the trailer. The page is opened by Homestead, through the function seven added for other mods: thank you! A script cannot call it, so the package has a small native plugin, `plugins/NorthFortLawArmadio.asi`: it only passes the request on. VISE loads it from the package; delete the file if you do not want it, and there is no gun locker. The plugin is not signed, so an antivirus may warn about it.
- Frame-generation safe mode is fine: the script never uses the ImGui overlay.

## Install

1. **Close the game.**
2. Install **phone-kit**, if you do not have it: the game folder must have `plugins/phone-kit.asi` and `plugins/PhoneKit/phone-kit-host.exe`. If your antivirus blocks the second one, you get the simpler app.
3. Download the zip from the **[latest release](https://github.com/Sn00kY89/north-fort-law/releases/latest)** (the file `north-fort-law-<version>.zip` under Assets), open it and copy the **`packages`** and **`scripts`** folders into the game folder, the one with `vodka.exe`:

   ```text
   game folder (vodka.exe)
   ├── packages
   │   └── north-fort-law            the whole mod: scripts, voices, icons, a small plugin
   └── scripts
       └── phone_kit
           └── apps
               └── north-fort-law    only the page of the phone app, for phone-kit
   ```

   Nothing goes loose into `scripts`, and no file of other mods is replaced. **Without phone-kit you only need `packages`.**
4. Load your story save and keep playing. After the story mission "Welcome to Vice City", **Lieutenant Hargrove texts Jason**: meet him at the place marked on the map, after 9 PM. The Paradise Taxi app appears on the phone with his first message.
5. When he orders the first raid, go to **Paradise Taxi**, across from the casino in Balsero, and meet the staff. Then go to the **trailer** (both are on the map) and press the prompt at the metal locker to put on the gear. The order is in the app: with Jason, open it and press Y.

To play the story again from the beginning: **F4 → CODENAME: NORTH FORT LAW - Advanced options → Start over**.

## Update

1. Take the gear off at the trailer and save.
2. **Close the game.**
3. Delete the folder `packages/north-fort-law`.
4. Copy the new `packages` and `scripts` folders into the game folder, as in the installation.

Your rank, story and uncollected pay are kept: they are in the story save. For the gun locker, also update **Homestead** to 0.6.0 or later.

## Uninstall

Take the gear off at the trailer first, or your own clothes will not come back by themselves. Then close the game and delete the folders `packages/north-fort-law` and `scripts/phone_kit/apps/north-fort-law`. You can leave phone-kit: other mods may use it. Settings are in `scripts/.data/north-fort-law.json`: delete that file too if you do not plan to come back.

Your rank, pay and story progress are inside the story save: if you install the mod again, you continue from there. To begin again, use **Start over**.

## Notes and limits

- The outfit is made of Jason's garments, so it is meant for **Jason**. The script remembers which character wears it: the police protection does not pass to the other one.
- If you **restart the game, load a save or reload the script while wearing the gear**, your own clothes can't be given back automatically: change at a wardrobe.
- The game has no verified "hideout done" flag, so the script works it out from what it sees. The 3 game days for a gang to return are an estimate.
- A bag you hand in **cannot be taken back**: the trunk stays locked. If the wreck is not there or the gesture fails, the contraband is taken out of your bag one piece at a time, without the gesture. If the game refuses a piece, it stays in the bag but is not paid twice.
- Contraband you add **during an operation from a car trunk or a stash** counts too: the script only knows what you carried when the operation started.
- Near the trailer and Paradise Taxi (from 25 m, until you are 35 m away) the **game's law detection is suppressed** for you, and the people around do not react on their own. It ends when you leave, in a fight at a hideout and in story missions.
- **WhatUp** shows Hargrove's latest messages, 16 at most, without the time. A dot can come back next to the chat after you restart the game or switch character, even if you had read it. If your VISE cannot put the messages in WhatUp, they stay in the Paradise Taxi app, on a chat page of their own.
- Replies show up only while they make sense: an order you have not started yet, pay still in the safe. "Find me another one" really turns the order down, so it asks you again first. There are no replies during a story mission, or when the messages stay in the Paradise Taxi app. If they stop showing up in a long conversation, put the phone away and open it again.
- The phone has room for 8 contacts added by mods, all mods together. If they are all taken, Hargrove's messages stay in the Paradise Taxi app.
- **The app is not on the phone's first page?** The first page has room for two apps added by mods. Go to the bottom row of icons and press **down** again: the others are on the next page.
- With phone-kit the pages answer about half a second after a key: that is the time it takes to draw them.
- The two places cannot be moved.
- The safe in the trailer, its code, and the cash and the gun you find inside belong to the game. The mod only looks at its door: your pay shows up as a second prompt once the safe is open: hold the button to take it. If the mod cannot see the door, the prompt appears anyway after about 20 seconds in front of it, or 90 if the door looks shut all the time.
- **Coming from 0.6?** The locker and the safe moved from the workshop to the trailer. Pay you had not collected yet is there.
- **To send the squad away**, aim at one of the two men with LT and press D-pad right (keyboard: right mouse button and H).
- Every log line in `vise.log` starts with `assalto:`.
