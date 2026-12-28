# CODENAME: NORTH FORT LAW

A **VISE (VODKA) Luau script for GTA VI**: raid the game's gang hideouts with the police on your side.
Pure Luau: no plugins, no `.asi`, no `.dll`.

---

## What it does

- **A story.** Lieutenant Hargrove, SWAT, thinks somebody warns the gangs before his raids. He texts Jason, meets him in person at night and puts him to the test; then he orders one raid at a time and wants to see him again at every promotion. The meetings are voiced in English, with subtitles.
- **Your base: Paradise Taxi.** The locker room, the chest for the contraband and the safe with your pay are in the taxi firm's workshop, in Balsero. The cab and the people inside go away as you arrive, so you can drive in and shut the door.
- **Assault gear.** At the locker room you put on a SWAT-style outfit built on top of your own clothes. Taking it off later gives your clothes back.
- **Paradise Taxi app on the phone.** Outside it is the dull app of a taxi firm, and that is all Lucia ever sees. With Jason, **Y** opens the black side: the order, chat, rank, pay (Left / Right to change page, X twice to confirm, A to open a conversation, B back to the taxis).
- **42 hideouts of the game**, given out one by one by Hargrove. The whole list opens only at the highest rank, Commander:
  - the 15 criminal camps;
  - the 27 bases of the 8 gangs: Guardia Brothers, Final Chapter, Kingfishers, Kolt & Associates, Polilla Negra, M7, PTT Youngin and San4San.

  The list is sorted by distance, with drug hideouts first.
- **The police are on your side.** While you wear the gear the police ignore you and you get no stars. The shootout at the hideout (your shots or the gang's) brings the game's police, who go after the gang.
- **Call the squad.** Near the hideout (within 170 m) the order page shows a button, Squad: **Y** on the pad or the keyboard. Hargrove's two men arrive in a Police Buffalo Classic, or on foot if there is no road, and stay with you: they follow you, open fire only once the raid has started, and cannot be killed. At most 3 calls per operation, 60 s apart.
- **Several bags.** The operation stays open after a hand-in: bring the other bags, then finish it from the app with **X**. Only the bag on your shoulder is handed in: with a second one in your hand, swap them and hand in again. Pay and open operation are kept in the story save, so loading an older save brings both loot and pay back.
- **Base on the map.** The workshop has its own map icon. If a door is locked, stand at it and pick **F4 → CODENAME: NORTH FORT LAW → Unlock the door in front of me**: it opens whenever you are around. Choose it again to give the door back.
- **Hideout memory.**
  - The script remembers the hideouts you cleared or found empty, and shows them greyed out with the days until the gang should return.
  - If no gang member shows up within 20 s, the hideout counts as empty.
  - Drug camps you drive past are added to the app on their own.
- **Contraband pays.** The game's own illegal items you pick up during a successful raid (drugs, cash bags, gold…) are handed in at the **chest in the Paradise Taxi workshop**, with the bag on your shoulder. If a cab with contraband in its trunk is still there, its trunk is used instead. What you already carried when the operation started does not count, and nothing counts outside a cleared operation. At midnight (game time) they are collected and your share waits in cash in the **safe in the workshop's bathroom** (Jason only). You never carry more than $20,000: the rest stays in the safe.
- **Ranks.** Your share grows with your rank, from 20% as a Recruit to 60% as a Commander. One operation pays at most $20,000.
- **Six languages:** English, Italian, Spanish, French, German and Brazilian Portuguese. The mod always uses the language set in the game (English if it is not one of these). Voices are in English.

## Requirements

- GTA VI on VODKA with **VISE** (last tested on 1.0.1; the text on screen may say it is outdated), and its standard `scripts/lib` modules: `game_ui`, `menu_bridge`, `prompt_helpers` and `npc_director`.
- Frame-generation safe mode is fine: the script never uses the ImGui overlay.

## Install

1. **Close the game.**
2. Copy the contents of `scripts/` into the game's `scripts/` folder:
   - `assalto.luau`
   - `lib/assalto_tel.luau`
   - `lib/assalto_testi.luau`
   - `lib/assalto_cassone.luau`
   - `lib/assalto_rinforzi.luau`
   - `lib/assalto_scudo.luau`
   - `lib/assalto_stato.luau`
   - `lib/assalto_casa.luau`
   - `lib/assalto_messaggi.luau`
   - `lib/assalto_intro.luau`
   - `lib/assalto_incontro.luau`
   - `lib/assalto_prova.luau`
   - `lib/assalto_baule.luau`
   - `lib/assalto_arredo.luau`
   - `lib/assalto_busta.luau`
   - `lib/assalto_quota.luau`
   - `lib/assalto_ordine.luau`
   - `lib/assalto_veicoli.luau`
   - `lib/assalto_ritiro.luau`
   - `lib/assalto_fuori.luau`
   - `lib/assalto_nativi.luau`
   - `lib/assalto_incarichi.luau`
   - `lib/assalto_promozioni.luau`
   - `lib/assalto_brindisi.luau`
   - `lib/assalto_quiete.luau`
   - `lib/assalto_voce.luau`
   - `assalto/icon.png`, `assalto/taxi_icona.png`, `assalto/mappa.png`, `assalto/hargrove.png`
   - the folder `assalto/voci/` (the voices; without it the meetings only have subtitles)
3. Load your story save and keep playing. After the story mission "Welcome to Vice City", **Lieutenant Hargrove texts Jason**: meet him at the place marked on the map, after 9 PM. The Paradise Taxi app appears on the phone with his first message.
4. When he orders the first raid, go to the **Paradise Taxi** workshop, across from the casino in Balsero (the taxi icon on the map), and press the prompt at the locker room to put on the gear. The order is in the app: with Jason, open it and press Y.

To play the story again from the beginning: **F4 → CODENAME: NORTH FORT LAW - Advanced options → Start over**.

## Notes and limits

- The outfit is made of Jason's garments, so it is meant for **Jason**. The script remembers which character wears it: the police protection does not pass to the other one.
- If you **restart the game, load a save or reload the script while wearing the gear**, your own clothes can't be given back automatically: change at a wardrobe.
- The game has no verified "hideout done" flag, so the script works it out from what it sees. The 3 game days for a gang to return are an estimate.
- The contraband you hand in **is taken out** of your bag, one piece at a time. If the game refuses, it stays in the bag but is not paid twice.
- Contraband you add **during an operation from a car trunk or a stash** counts too: the script only knows what you carried when the operation started.
- Near the base (from 25 m, until you are 35 m away) the **game's law detection is suppressed** for you, and the people around do not react on their own. It ends when you leave, in a fight at a hideout and in story missions.
- Unlocked doors go back to the game during story missions.
- The base cannot be moved.
- **To send the squad away**, aim at one of the two men with LT and press D-pad right (keyboard: right mouse button and H).
- Every log line in `vise.log` starts with `assalto:`.
