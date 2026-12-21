# Huddle Hop

[![Tests](https://github.com/sekka1/HuddleHop/actions/workflows/tests.yml/badge.svg)](https://github.com/sekka1/HuddleHop/actions/workflows/tests.yml)

A cute couch co-op platformer for **2 to 8 players** on one Windows PC or Mac
with Xbox controllers. Stack on each other's heads, pile onto buttons, push crates
together and get the whole team through the door. 27 levels that get a little
harder each time, with ice to slide on, six levels that scroll on their own
(each one faster than the last), and five puzzle levels at the end where the
hard part is working out what to do.

![The lobby with 8 players](docs/images/lobby.png)

![Level 8, Raft Ride](docs/images/gameplay.png)

## Get the game (Windows)

1. Download [HuddleHop-Windows.zip](https://github.com/sekka1/HuddleHop/releases/latest/download/HuddleHop-Windows.zip)
   from the latest release (all versions are on the
   [Releases page](https://github.com/sekka1/HuddleHop/releases)), or build it
   yourself (see [DEVELOPMENT.md](DEVELOPMENT.md)).
2. Unzip it anywhere, open the `HuddleHop` folder and double-click
   `HuddleHop.exe`. There's nothing to install.
3. If Windows SmartScreen warns you, click **More info**, then **Run anyway**.
   The game isn't code-signed, so Windows doesn't recognise it yet.

## Get the game (Mac)

1. Download [HuddleHop-macOS.zip](https://github.com/sekka1/HuddleHop/releases/latest/download/HuddleHop-macOS.zip)
   from the latest release. It runs on Intel and Apple Silicon Macs.
2. Open the zip and drag **Huddle Hop** into your Applications folder.
3. The first time, macOS blocks it because the app isn't from an identified
   developer (it isn't signed with an Apple Developer ID or notarized):
   - Double-click **Huddle Hop** and click **Done** on the warning.
   - Open **System Settings > Privacy & Security**, scroll down to the note
     that "Huddle Hop" was blocked, click **Open Anyway**, and confirm with
     your password or Touch ID.
   - On macOS 14 Sonoma or older you can instead Control-click the app, choose
     **Open**, then click **Open** again.

   After that it opens normally. Pair Xbox controllers in **System Settings >
   Bluetooth**.

On Linux, install [LÖVE 11.5](https://love2d.org) and run the game from
source (see [DEVELOPMENT.md](DEVELOPMENT.md)).

## Controllers

- Pair your Xbox controllers with Windows first: **Settings > Bluetooth &
  devices > Add device**. Wired controllers and the Xbox Wireless Adapter work
  too.
- The lobby shows how many controllers the game can see. Each player presses
  **A** to join.
- Windows usually handles **up to 4 Xbox controllers** the standard way, and a
  laptop's built-in Bluetooth can get unreliable past about 4. For 5 to 8
  players, the Xbox Wireless Adapter for Windows is the most dependable option.
- If some controllers don't show up, click the **right stick** (or press **H**)
  in the lobby to turn on *extended controller mode*. The game restarts and
  reads the controllers a different way. Do the same to turn it off.
- If a controller drops out mid-level, that player freezes in grey. Press
  **A** on any free controller to take over their spot.

## How to play

1. In the lobby, everyone presses **A** to join (**B** leaves).
   **X** (or the bumpers) changes your buddy and **Y** changes your colour.
2. Any player presses **START** once at least 2 players have joined, then picks
   a level and presses **A**.
3. Find the key, open the door, and get **everyone** inside to clear the level.

Too high to reach? Stand on a friend's head. Some buttons, crates and lifts
need a crowd, and the number needed grows with the size of your team.
Each new idea (buttons, crates, springs, lifts, moving platforms, ice,
scrolling, heavy crates and red gates) comes with a short tip the first time
it appears, and after that you're on your own.

- **Ice** is slippery: once you get going you keep sliding for a moment after
  you let go, so stop early.
- **Scrolling levels** (3, 7, 11, 14, 17 and 20) move the screen by themselves,
  and each one scrolls about 10% faster than the one before. Fall behind and
  you pop back next to a teammate; if the whole team falls behind, the level
  restarts.
- **Puzzle levels** (23 to 27) need thinking and teamwork rather than tricky
  jumps. A crate weighs as much as one buddy, so it can hold a button down or
  ride a lift as an extra passenger. Red gates work the other way round: they
  shut while their button is pressed. Matching coloured lamps show which
  button works which gate. If you get stuck, restart from the pause menu.

| | Controller | Keyboard player 1 | Keyboard player 2 |
|---|---|---|---|
| Join | A | W or Space | Up arrow |
| Move | Left stick or d-pad | A / D | Left / Right arrows |
| Jump | A | W or Space | Up arrow, Right Ctrl or Numpad 0 |
| Change buddy | X, LB, RB | Z | Comma |
| Change colour | Y | X | Period |
| Leave (lobby) | B | S | Down arrow |
| Start / pick level | START | Enter | Enter |
| Pause | START | Esc | Esc |
| Sound on/off | View (Back) | M | M |

Pause menu: **A** resume, **X** restart level, **Y** skip level, **B** back to
level select (keyboard: Enter, R, N, Backspace). **F11** toggles fullscreen.

## Saved progress

The game remembers which levels you've unlocked, the level you were on, and
each player number's buddy and colour. Levels unlock as you clear them.
On Windows the save is in `%APPDATA%\huddle_hop\progress.txt`, and on a Mac
in `~/Library/Application Support/huddle_hop/progress.txt`; delete that file
to start over.

## Credits

An original game made with [LÖVE](https://love2d.org). All art and sound are
drawn and generated in code. LÖVE's license is included with the Windows
build as `LOVE-license.txt`.
