# Changelog

## 0.8.0

- **A gun locker in the trailer (optional).** Stand in front of it and press the button to open the game's own weapon page. It needs Homestead 0.6.0 or later. Without Homestead the locker is not there, and nothing else changes. The first time, the 3D weapon can take a few seconds to appear.
- Thanks to seven, who added the function to Homestead so that other mods can use it.
- The package now has a small native plugin, `plugins/NorthFortLawArmadio.asi`. It only passes the request on to Homestead: no hooks, no files, no network. If you do not want it, delete the file: only the gun locker goes away.

## 0.7.0

- **A trailer in Balsero is your new hideout.** The gear locker and your pay moved there from the workshop. The front door opens by itself when you come, and the trailer has its own map icon: the police shield. The workshop now has a taxi.
- **The pay is in a real safe:** the game's own one in the trailer. Read the code on the green note under the workbench, type it in, open the door and hold the button to take your cut. The code changes every time.
- **Paradise Taxi is only for the contraband** now, and there is more room for your car.
- **Quiet neighbours in both places:** the people around Paradise Taxi leave you alone from the day you accept Hargrove's offer, and so do those around the trailer.
- Pay you had not collected yet is waiting in the trailer. Nothing is lost from 0.6.
- Tested on VISE 1.2.1.

## 0.6.2

- **Prices as in the game:** every drug, jewel and marked bill is now worth what the game itself shows in the bag. Cocaine $1,600 (it was $1,200), Purple Drank $200, marked bills from $180 to $3,600.
- **The squad moves better:** your two officers follow you from further back, one on each side, stay put when you stop and step out of your way. They fight the gang on any side of you, first whoever they can see, then come back to you. If their car gets stuck far away, they reach you on foot.
- **PTT Youngin:** Hargrove's men and the raid now recognize them from the start, before they open fire.
- **New hideouts first:** Hargrove sends you to hideouts you have not raided yet before repeating one.

## 0.6.1

- **Shorter waits:** Hargrove sends the first test 6 in-game hours after you reach Paradise Taxi (it was 24), and the next order from 3 AM, three hours after the midnight pay (it was 9 AM).
- **Clearer app:** while you wait for an order it says that Hargrove will text you, instead of "Talk to Hargrove first".
- **Gear reminder:** if you still wear the gear a minute after a hand-in, Hargrove texts you to take it off. The police ignore you as long as you wear it.
- **Shrooms** are now worth $600 each, as in the game (it was $120).

## 0.6.0

First public version.

- **Story:** Lieutenant Hargrove contacts Jason, meets him at night and puts him to the test. Later meetings take place at every promotion, each time somewhere else. Voiced in English, with subtitles.
- **One raid at a time:** Hargrove orders the hideouts one by one, 42 in all. The whole list opens at the highest rank.
- **Paradise Taxi app** on the phone: a dull taxi firm outside; a police terminal inside, drawn with phone-kit: summary, orders, chat, rank and pay. Without phone-kit, a simpler version.
- **A file for each hideout**, with a map and a handwritten note by Hargrove.
- **Base at the Paradise Taxi workshop:** locker room, a rusty wreck whose trunk takes the contraband, safe with the pay. The cab and the people inside are cleared away.
- **The squad:** two men who follow Jason, open fire only once the raid has started and leave when told.
- **Pay:** contraband is really taken from the bag and paid by value, from 20% as a Recruit to 60% as a Commander.
- **Six languages:** English, Italian, Spanish, French, German and Brazilian Portuguese.
