# Developing Huddle Hop

Huddle Hop is written in Lua for [LÖVE 11.5](https://love2d.org). There are no
asset files: characters and levels are drawn in code and sounds are generated
when the game starts.

## Layout

| Path | What it is |
|---|---|
| `src/main.lua` | The game: players, physics, collisions, levels in play, menus, drawing, and the built-in self-test |
| `src/levels.lua` | The 22 levels and the lobby. Each level's `build(n)` makes its map for a team of `n` players |
| `src/util.lua` | Small pure helpers (rectangles, timers, colour cycling, the save format). No LÖVE calls |
| `src/audio.lua` | Generated sound effects and music |
| `src/conf.lua` | Window settings and the optional extended controller mode |
| `tests/unit/` | Unit tests (busted, plain Lua) |
| `tests/e2e/run.sh` | End-to-end test that runs the real game headless |
| `scripts/build.sh` | Builds `HuddleHop.love` and the Windows zip |
| `scripts/build-macos.sh` | Builds the Mac app zip (run on a Mac) |
| `packaging/windows/README.txt` | The readme that ships inside the Windows zip |
| `.github/workflows/tests.yml` | CI: runs both test suites on every push and pull request |
| `.github/workflows/release.yml` | Release: tests, builds and attaches the Windows and Mac zips to a GitHub release |

## Run the game

Install LÖVE 11.5 (Windows/macOS installers at love2d.org; on Ubuntu,
`sudo apt install love`), then from the repo root:

```sh
love src
```

With no controllers, two players can join from the keyboard (W/Space and the
Up arrow), which is enough to start a level.

## Tests

### Unit tests

Pure-Lua tests for `util.lua` and `levels.lua`, using
[busted](https://lunarmodules.github.io/busted/). The level tests build every
level for every team size from 1 to 8 and check that the map is well formed:
the spawn has room and floor for 8 players, the door and key are reachable
cells, every gate is wired to real buttons, moving platforms stay on the map,
and no button, crate or lift asks for more players than the team has.

```sh
# Ubuntu: sudo apt install lua5.1 lua-busted
# elsewhere: luarocks --lua-version 5.1 install busted
busted
```

Settings are in `.busted` (it adds `src/` to the Lua path).

### End-to-end tests

The game has a built-in self-test (`love src --selftest`, at the bottom of
`src/main.lua`). It runs the real game code and:

- spawns 2 to 8 bot players in every level and checks they land safely
- checks stacking, buttons and gates, crates that need enough pushers, the lift
  that needs everyone, springs, spikes and respawning, keys and doors
- plays the six scrolling levels start to finish with simple bots, with 2
  and 8 players
- checks every key ledge can be reached from a friend's head, every spring
  and moving-platform hop, every crate step and lift, and that ice keeps you
  sliding
- checks moving-platform hops, saving and loading progress, colour picking,
  controller disconnect and take-over, and the lobby / level select / pause
  menus driven by simulated key presses
- renders the lobby, level select, every level, the pause menu and the ending,
  and saves a screenshot of each

It prints a `PASS`/`FAIL` line per check and exits with code 1 if anything
fails. To run it the way CI does:

```sh
# Ubuntu: sudo apt install love xvfb
tests/e2e/run.sh
```

The script uses `xvfb-run` when there is no display, silences audio, fails on
any failed check, and copies the screenshots to `tests/e2e/screenshots/`.
`DEBUGBOTS=1 tests/e2e/run.sh` makes the bots print where they died, which
helps when a scrolling-level run fails.

### Level design rules

- Levels are listed in order of difficulty; each should be a little harder
  than the one before (faster scrolling and platforms, wider gaps, more spikes
  and ice, bigger crowds on buttons and crates).
- Scrolling speed comes from `Levels.scrollSpeed(k)`: 75 px/s for the first
  scrolling level, 10% faster for each one after. The unit tests check this.
- A how-to tip (the level's `hint` banner, its signs and the scrolling intro)
  only goes on the level that introduces a mechanic, listed in that level's
  `teaches`. The unit tests fail if a mechanic is taught twice, taught late, or
  if a level without `teaches` shows a tip.
- Ice is the `~` tile: solid, but with low grip, so players speed up slowly and
  keep sliding after they let go.

When you add a level, add it to `src/levels.lua`; the unit tests pick it up
automatically. If it needs teamwork the bots can't do, add a targeted check
to the self-test.

### CI

`.github/workflows/tests.yml` runs on every push and pull request (and can be
started by hand from the Actions tab):

- **Unit tests:** installs Lua 5.1 and busted, runs `busted`.
- **End-to-end tests:** installs LÖVE 11.5 and Xvfb, runs `tests/e2e/run.sh`,
  and uploads the screenshots as the `e2e-screenshots` artifact so you can
  see what each level looked like in that run.

## Build

```sh
scripts/build.sh
```

This makes:

- `build/HuddleHop.love`: a zip of `src/` that runs anywhere LÖVE 11.5 is
  installed (`love build/HuddleHop.love`).
- `build/HuddleHop-Windows.zip`: a `HuddleHop` folder with `HuddleHop.exe`
  (LÖVE's `love.exe` with the game appended), LÖVE's DLLs, its license and
  the player readme.

The script downloads the official LÖVE 11.5 Windows runtime once into
`build/cache/` and checks it against a pinned SHA-256. It needs `bash`, `zip`,
`unzip`, `curl` and `sha256sum` (on Windows, use WSL or Git Bash).
### Mac app

```sh
scripts/build-macos.sh   # on a Mac
```

This makes `build/HuddleHop-macOS.zip` holding `Huddle Hop.app`. It takes the
official LÖVE 11.5 macOS app (universal: Intel and Apple Silicon, checked
against a pinned SHA-256), puts `HuddleHop.love` in its `Contents/Resources`,
renames it and sets its bundle id (`io.github.sekka1.huddlehop`), signs it ad
hoc with `codesign --sign -` and zips it with `ditto`. It needs the macOS
tools `plutil`, `codesign` and `ditto`, so it doesn't run on Linux.

The app isn't signed with an Apple Developer ID or notarized, so players
have to allow it once in System Settings (see the README). Removing that
step needs a paid Apple Developer account: sign with a Developer ID
certificate and notarize with `xcrun notarytool`, with the certificate and
credentials stored as repository secrets.

The `build/` folder is ignored by git. To share a build, make a release
(below) rather than committing the zip.

## Releases

`.github/workflows/release.yml` runs the unit and end-to-end tests, builds
the Windows zip on Linux and the Mac app on a macOS runner, runs the game's
self-test inside the built Mac app, and attaches both to the release as
`HuddleHop-Windows.zip` and `HuddleHop-macOS.zip`. If any test or build
fails, nothing is attached. Start it either way:

- **On the website:** Releases > *Draft a new release* > *Choose a tag*, type a
  new tag such as `v1.0.0` > *Create new tag on publish* > *Publish release*.
  The zips appear on the release a few minutes later. (A saved draft doesn't
  start it; publishing does.)
- **From the command line:** push a tag that starts with `v`. The workflow
  creates the release, with notes generated from the commits, and attaches
  the zips.

  ```sh
  git tag v1.0.0
  git push origin v1.0.0
  ```

To check a build without releasing anything, open the Actions tab, pick
*Release*, and click *Run workflow*. That runs the tests and the build and
keeps both zips as downloadable artifacts of the run.

The README's download links always point at the newest release's zips.
Releases made before the Mac build was added only have the Windows zip.

## Controller notes

LÖVE reads controllers through SDL2. By default Windows reports Xbox
controllers through XInput, which allows at most 4. *Extended controller
mode* (right-stick click or H in the lobby) writes `extended_controllers.txt`
to the save folder and restarts; on the next start `conf.lua` asks SDL to read
Xbox controllers directly over HIDAPI before the joystick system starts.
Delete that file to reset it.
