# Credits

- **Hideout positions**: the 42 hideouts in `scripts/main.luau` (`COVI`) come from **GTAVIMap** by jeanropke
  (<https://jeanropke.github.io/GTAVIMap/>, files `data/gtavi/native-criminal-compounds.json` and
  `data/gtavi/native-operation-regions.json`, positions taken from the game files). District names are the nearest
  place in Kerosene's `locations.txt` (GTA VI Landmarks Data, CC BY 4.0, map.gtadb.org).
  Used with the author's permission.
- **VISE** (VODKA Integrated Scripting Environment): the `game_ui`, `menu_bridge`, `prompt_helpers` and
  `npc_director` modules the script uses ship with VISE and are not part of this project.
- **Outfit method**: building an outfit collection and putting it on in two steps
  (`VISE::_LOAD_OUTFIT_COLLECTION`, then `MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION` /
  `MISC::_HAS_OUTFIT_REQUEST_LOADED` / `INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED`) follows the VISE cookbook recipe
  "Dressing a Ped From an Outfit Collection", as used by Leonida Patrol. No code is copied.
- **phone-kit** by dazacode (<https://github.com/dazacode/phone-kit>, MIT or Apache-2.0) shows the page of the phone app
  (`scripts/phone_kit/apps/north-fort-law`). It is not included here. The page and `assalto_web.luau`, which talks to it, are written for this project.
- **Phone page without phone-kit**: drawn with the game's render-target natives and the font picture from `vise.gameui.game_atlas`.
  The drawing code in `scripts/lib/assalto_tel.luau` is written for this project.
- **Inventory record layout** (container, quantity, number of children) used to read a trunk: as documented in
  tv7/DeepPockets and Maxello1/gtavi-daypack (MIT). No code is copied.
- **Putting the bag in the trunk**: which game tasks do it, and the shape of the data they take, was learnt from SellYourWeapons by sej0bec
  (<https://github.com/sejobeciragic16-creator/SellYourWeapons>) and checked with ViceHook's call tracer. `assalto_rottame.luau` is written for this project. No code is copied.
- **Sitting in the armchair**: the game's sitting pose comes from ViceHook's list (MIT); how the game task is called, how the game lists its own seat markers and
  what to do when the chair gets in the way were learnt from the Sit Anywhere script, and which way
  the chair faces from Homestead's log. `assalto_poltrona.luau` is written for this project. No code is copied.
- **Garment names** (for the outfit comments): GarageDevBuild's outfit catalogue.
- **Voices** (`assets/voices`): generated with VoiceStudio (debpalash/VoiceStudio), mostly with the Breeze-TTS-2 model, from written descriptions of invented voices. No actor
  is cloned. The model allows **non-commercial use only**, so these files are **not under the MIT license**: do not sell them or use them commercially.
