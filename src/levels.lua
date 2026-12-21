-- Level definitions for Huddle Hop.
-- Coordinates are in tiles (1-based). Rows count from the top; a "row" on an
-- object means the cell it sits in, so its bottom rests on the top of row+1.
-- Every builder takes n = number of players so requirements scale 2..8.
--
-- Tiles: "." empty, "#" ground, "~" ice (solid and slippery), "^" spikes.
--
-- Levels 23 to 27 are puzzles: the hard part is working out what to do, not
-- the jumping. A crate weighs as much as one buddy on buttons and lifts, and
-- a red gate (red = true) is open until its button is pressed.
--
-- Each level is a little harder than the one before: faster scrolling and
-- platforms, wider gaps, more spikes and ice, and bigger crowds needed on
-- buttons and crates. A how-to tip (the hint banner and signs) only appears
-- on the level where its mechanic first shows up; `teaches` lists those.

local Levels = {}

local function new(W, H, name, hint, theme)
  local g = {}
  for y = 1, H do
    g[y] = {}
    for x = 1, W do g[y][x] = "." end
  end
  return {
    W = W, H = H, g = g, name = name, hint = hint, theme = theme or 1,
    plates = {}, gates = {}, crates = {}, lifts = {}, springs = {}, signs = {}, movers = {},
  }
end

local function fill(d, x1, y1, x2, y2, c)
  for y = y1, y2 do
    for x = x1, x2 do
      if d.g[y] and x >= 1 and x <= d.W then d.g[y][x] = c end
    end
  end
end

-- Shorthands for the usual 18-row levels, where the floor top is row 16.
local function floor(d, x1, x2) fill(d, x1, 16, x2, 18, "#") end
local function pit(d, x1, x2) fill(d, x1, 16, x2, 18, ".") end
local function spikes(d, x1, x2, row) fill(d, x1, row or 15, x2, row or 15, "^") end
local function ice(d, x1, x2, row) fill(d, x1, row or 16, x2, row or 16, "~") end

local function half(n) return math.max(2, math.ceil(n / 2)) end
local function most(n) return math.max(2, math.ceil(n * 2 / 3)) end
local function halfHold(n) return math.max(1, math.ceil(n / 2)) end

-- Auto-scroll speed in pixels a second: each scrolling level is 10% faster
-- than the scrolling level before it.
Levels.SCROLL_BASE = 75
function Levels.scrollSpeed(k) return math.floor(Levels.SCROLL_BASE * 1.1 ^ (k - 1) + 0.5) end
local scrollSpeed = Levels.scrollSpeed

-- Levels from here on are puzzle levels (shown with a PUZZLE badge).
Levels.PUZZLE_FROM = 23

-- The lobby: a small playground so joined players can test their controller.
function Levels.lobby()
  local d = new(32, 18, "Lobby", nil, 1)
  fill(d, 1, 16, 32, 18, "#")
  fill(d, 4, 15, 6, 15, "#")
  fill(d, 25, 14, 27, 15, "#")
  d.springs[#d.springs + 1] = { x = 30, row = 15 }
  d.spawn = { x = 9, row = 15 }
  return d
end

Levels.list = {
  -- 1 ----------------------------------------------------------------------
  {
    name = "Hello Huddle", theme = 1, teaches = { "jump", "stack", "key" },
    build = function(n)
      local d = new(46, 18, "Hello Huddle",
        "Grab the key, open the door, and get everyone inside!", 1)
      floor(d, 1, 46)
      fill(d, 13, 15, 14, 15, "#")
      fill(d, 17, 14, 18, 15, "#")
      pit(d, 21, 22)
      fill(d, 27, 13, 31, 13, "#")          -- key ledge: needs a stack of 2
      pit(d, 36, 37)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 29, row = 12 }
      d.door = { x = 43, row = 15 }
      d.signs = {
        { x = 10, row = 15, text = "Jump with A" },
        { x = 24, row = 15, text = "Too high? Stand on a friend's head!" },
      }
      return d
    end,
  },
  -- 2 ----------------------------------------------------------------------
  {
    name = "Button Buddies", theme = 2, teaches = { "button", "spikes" },
    build = function(n)
      local d = new(50, 18, "Button Buddies",
        "Buttons open gates when enough friends stand on them.", 2)
      floor(d, 1, 50)
      d.plates[#d.plates + 1] = { x = 10, row = 15, w = 2, id = "a", need = half(n), latch = true }
      fill(d, 15, 1, 15, 12, "#")
      d.gates[#d.gates + 1] = { x = 15, row = 13, h = 3, sources = { "a" }, latch = true }
      pit(d, 20, 22)
      fill(d, 26, 13, 29, 13, "#")          -- key ledge (stack)
      d.plates[#d.plates + 1] = { x = 31, row = 15, w = 2, id = "b", need = half(n), latch = true }
      fill(d, 36, 1, 36, 12, "#")
      d.gates[#d.gates + 1] = { x = 36, row = 13, h = 3, sources = { "b" }, latch = true }
      spikes(d, 42, 43)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 27, row = 12 }
      d.door = { x = 47, row = 15 }
      d.signs = {
        { x = 7, row = 15, text = "Pile onto the button!" },
        { x = 39, row = 15, text = "Spikes sting! Jump over" },
      }
      return d
    end,
  },
  -- 3: first auto-scroller ---------------------------------------------------
  {
    name = "Keep Up!", theme = 4, scroll = true, teaches = { "scroll" },
    build = function(n)
      local d = new(80, 18, "Keep Up!",
        "The screen moves by itself. Don't get left behind!", 4)
      d.scroll = scrollSpeed(1)
      d.scrollIntro = true
      floor(d, 1, 80)
      fill(d, 14, 14, 15, 15, "#")
      pit(d, 20, 21)
      fill(d, 26, 15, 28, 15, "#")
      pit(d, 32, 34)
      spikes(d, 38, 39)
      fill(d, 44, 14, 45, 15, "#")
      pit(d, 50, 52)
      fill(d, 56, 14, 58, 15, "#")
      fill(d, 59, 12, 61, 15, "#")
      pit(d, 66, 67)
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 76, row = 15 }
      return d
    end,
  },
  -- 4 ----------------------------------------------------------------------
  {
    name = "Crate Crew", theme = 2, teaches = { "crate" },
    build = function(n)
      local d = new(52, 18, "Crate Crew",
        "Crates are heavy. Push together to move them!", 2)
      floor(d, 1, 52)
      d.crates[#d.crates + 1] = { x = 12, row = 14, need = half(n), minX = 12 }
      fill(d, 20, 12, 27, 15, "#")          -- tall plateau: use the crate as a step
      fill(d, 23, 9, 25, 9, "#")            -- key ledge on the plateau (stack)
      spikes(d, 31, 32)
      pit(d, 36, 37)
      spikes(d, 42, 42)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 24, row = 8 }
      d.door = { x = 48, row = 15 }
      d.signs = { { x = 7, row = 15, text = "Push the crate to the wall" } }
      return d
    end,
  },
  -- 5 ----------------------------------------------------------------------
  {
    name = "Hold the Door", theme = 3, teaches = { "hold", "spring" },
    build = function(n)
      local d = new(54, 18, "Hold the Door",
        "Some hold the button while the rest go through. Then swap!", 3)
      floor(d, 1, 54)
      d.plates[#d.plates + 1] = { x = 9, row = 15, w = 2, id = "a", need = halfHold(n), latch = false }
      fill(d, 14, 1, 14, 12, "#")
      d.gates[#d.gates + 1] = { x = 14, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      d.plates[#d.plates + 1] = { x = 17, row = 15, w = 2, id = "b", need = 1, latch = false }
      d.springs[#d.springs + 1] = { x = 24, row = 15 }
      fill(d, 26, 9, 30, 9, "#")            -- key ledge (spring)
      spikes(d, 26, 29)
      pit(d, 34, 36)
      spikes(d, 41, 42)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 28, row = 8 }
      d.door = { x = 50, row = 15 }
      d.signs = {
        { x = 5, row = 15, text = "Hold to open the gate" },
        { x = 19, row = 15, text = "Then hold this one" },
        { x = 23, row = 15, text = "Springs go boing!" },
      }
      return d
    end,
  },
  -- 6 ----------------------------------------------------------------------
  {
    name = "All Aboard", theme = 4, teaches = { "lift" },
    build = function(n)
      local d = new(46, 18, "All Aboard",
        "The lift only moves when the WHOLE team is on it.", 4)
      fill(d, 1, 16, 13, 18, "#")
      fill(d, 20, 7, 46, 18, "#")           -- tall cliff
      spikes(d, 24, 25, 6)
      fill(d, 28, 4, 30, 4, "#")            -- key platform (stack)
      fill(d, 33, 7, 35, 18, ".")           -- a pit in the cliff top
      spikes(d, 38, 38, 6)
      d.lifts[#d.lifts + 1] = { x = 14, row = 16, w = 6, rise = 9, need = n }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 29, row = 3 }
      d.door = { x = 42, row = 6 }
      d.signs = { { x = 10, row = 15, text = "Everyone aboard!" } }
      return d
    end,
  },
  -- 7: auto-scroller #2 -------------------------------------------------------
  {
    name = "Scroll Hop", theme = 1, scroll = true,
    build = function(n)
      local d = new(88, 18, "Scroll Hop", nil, 1)
      d.scroll = scrollSpeed(2)
      floor(d, 1, 88)
      pit(d, 16, 17)
      spikes(d, 21, 22)
      d.springs[#d.springs + 1] = { x = 27, row = 15 }
      fill(d, 28, 9, 30, 15, "#")           -- tall wall: use the spring
      pit(d, 36, 38)
      spikes(d, 42, 43)
      fill(d, 46, 14, 47, 15, "#")
      pit(d, 51, 53)
      spikes(d, 56, 65)                     -- spike field...
      fill(d, 58, 14, 59, 14, "#")          -- ...with stepping blocks
      fill(d, 62, 14, 63, 14, "#")
      fill(d, 70, 14, 71, 15, "#")
      pit(d, 76, 78)
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 84, row = 15 }
      return d
    end,
  },
  -- 8 ----------------------------------------------------------------------
  {
    name = "Raft Ride", theme = 4, teaches = { "mover" },
    build = function(n)
      local d = new(60, 18, "Raft Ride",
        "Ride the moving platforms. Time your jumps!", 4)
      fill(d, 1, 16, 12, 18, "#")
      fill(d, 25, 14, 28, 18, "#")          -- island
      fill(d, 41, 13, 44, 18, "#")          -- second island
      fill(d, 42, 10, 43, 10, "#")          -- key ledge (stack)
      fill(d, 45, 16, 60, 18, "#")
      spikes(d, 50, 51)
      d.movers[#d.movers + 1] = { x = 13, row = 16, w = 3, dx = 8, dy = 0, speed = 110 }
      d.movers[#d.movers + 1] = { x = 29, row = 15, w = 3, dx = 8, dy = 0, speed = 115 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 42, row = 9 }
      d.door = { x = 57, row = 15 }
      d.signs = { { x = 9, row = 15, text = "Hop on the raft" } }
      return d
    end,
  },
  -- 9 ----------------------------------------------------------------------
  {
    name = "Slippery Slope", theme = 6, teaches = { "ice" },
    build = function(n)
      local d = new(56, 18, "Slippery Slope",
        "Ice! You keep sliding after you let go, so stop early.", 6)
      floor(d, 1, 56)
      ice(d, 12, 20)
      pit(d, 21, 22)
      ice(d, 23, 30)
      spikes(d, 31, 31)
      fill(d, 35, 13, 40, 13, "~")          -- icy key ledge (stack)
      pit(d, 41, 43)
      ice(d, 46, 50)
      spikes(d, 52, 52)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 38, row = 12 }
      d.door = { x = 54, row = 15 }
      d.signs = { { x = 9, row = 15, text = "Careful, it's slippery!" } }
      return d
    end,
  },
  -- 10 ---------------------------------------------------------------------
  {
    name = "Double Trouble", theme = 2,
    build = function(n)
      local d = new(60, 18, "Double Trouble", nil, 2)
      floor(d, 1, 60)
      d.plates[#d.plates + 1] = { x = 10, row = 15, w = 2, id = "a", need = half(n), latch = true }
      fill(d, 15, 1, 15, 12, "#")
      d.gates[#d.gates + 1] = { x = 15, row = 13, h = 3, sources = { "a" }, latch = true }
      d.crates[#d.crates + 1] = { x = 18, row = 14, need = half(n), minX = 18 }
      fill(d, 26, 12, 31, 15, "#")          -- plateau (crate step)
      pit(d, 34, 35)
      d.plates[#d.plates + 1] = { x = 38, row = 15, w = 2, id = "b", need = halfHold(n), latch = false }
      fill(d, 42, 1, 42, 12, "#")
      d.gates[#d.gates + 1] = { x = 42, row = 13, h = 3, sources = { "b", "c" }, latch = false }
      d.plates[#d.plates + 1] = { x = 45, row = 15, w = 2, id = "c", need = 1, latch = false }
      ice(d, 47, 53)
      fill(d, 49, 13, 51, 13, "#")          -- key ledge (stack, standing on ice!)
      spikes(d, 55, 56)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 50, row = 12 }
      d.door = { x = 58, row = 15 }
      return d
    end,
  },
  -- 11: auto-scroller #3 ------------------------------------------------------
  {
    name = "Hold & Hurry", theme = 3, scroll = true,
    build = function(n)
      local d = new(84, 18, "Hold & Hurry", nil, 3)
      d.scroll = scrollSpeed(3)
      floor(d, 1, 84)
      pit(d, 14, 16)
      d.plates[#d.plates + 1] = { x = 22, row = 15, w = 2, id = "a", need = 1, latch = false }
      fill(d, 27, 1, 27, 12, "#")
      d.gates[#d.gates + 1] = { x = 27, row = 13, h = 3, sources = { "a" }, latch = false }
      spikes(d, 34, 43)
      fill(d, 36, 14, 37, 14, "#")
      fill(d, 40, 14, 41, 14, "#")
      pit(d, 48, 50)
      ice(d, 54, 60)
      spikes(d, 61, 62)
      fill(d, 66, 14, 67, 15, "#")
      fill(d, 68, 12, 69, 15, "#")
      pit(d, 74, 76)
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 80, row = 15 }
      return d
    end,
  },
  -- 12 ---------------------------------------------------------------------
  {
    name = "Up and Over", theme = 4,
    build = function(n)
      local d = new(56, 18, "Up and Over", nil, 4)
      fill(d, 1, 16, 12, 18, "#")
      fill(d, 19, 10, 30, 18, "#")          -- shelf
      fill(d, 23, 7, 25, 7, "#")            -- key ledge (stack)
      spikes(d, 27, 28, 9)
      fill(d, 45, 8, 56, 18, "#")           -- far ledge
      spikes(d, 49, 50, 7)
      d.lifts[#d.lifts + 1] = { x = 13, row = 16, w = 6, rise = 6, need = n }
      d.movers[#d.movers + 1] = { x = 31, row = 10, w = 3, dx = 6, dy = 0, speed = 120 }
      d.movers[#d.movers + 1] = { x = 41, row = 13, w = 3, dx = 0, dy = -5, speed = 95 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 24, row = 6 }
      d.door = { x = 54, row = 7 }
      return d
    end,
  },
  -- 13 ---------------------------------------------------------------------
  {
    name = "Ice Rink", theme = 6,
    build = function(n)
      local d = new(60, 18, "Ice Rink", nil, 6)
      floor(d, 1, 60)
      ice(d, 10, 25)
      spikes(d, 18, 18)
      pit(d, 26, 28)
      ice(d, 29, 36)
      fill(d, 31, 13, 33, 13, "~")          -- icy key ledge (stack, on ice)
      pit(d, 37, 46)
      ice(d, 47, 53)
      spikes(d, 54, 55)
      d.movers[#d.movers + 1] = { x = 37, row = 16, w = 3, dx = 7, dy = 0, speed = 120 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 32, row = 12 }
      d.door = { x = 58, row = 15 }
      return d
    end,
  },
  -- 14: auto-scroller #4 ------------------------------------------------------
  {
    name = "Speedy Scroll", theme = 5, scroll = true,
    build = function(n)
      local d = new(96, 18, "Speedy Scroll", nil, 5)
      d.scroll = scrollSpeed(4)
      floor(d, 1, 96)
      pit(d, 14, 16)
      spikes(d, 21, 22)
      fill(d, 26, 14, 27, 15, "#")
      pit(d, 31, 33)
      d.springs[#d.springs + 1] = { x = 39, row = 15 }
      spikes(d, 41, 54)                     -- long spike floor...
      fill(d, 41, 9, 54, 9, "#")            -- ...with a high road above it
      pit(d, 60, 67)
      ice(d, 68, 75)
      spikes(d, 76, 77)
      fill(d, 80, 14, 81, 15, "#")
      fill(d, 82, 12, 83, 15, "#")
      pit(d, 88, 90)
      d.movers[#d.movers + 1] = { x = 60, row = 16, w = 3, dx = 5, dy = 0, speed = 120, wait = 0.2 }
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 94, row = 15 }
      return d
    end,
  },
  -- 15 ---------------------------------------------------------------------
  {
    name = "Everybody Now!", theme = 5,
    build = function(n)
      local d = new(62, 18, "Everybody Now!", nil, 5)
      floor(d, 1, 62)
      d.crates[#d.crates + 1] = { x = 12, row = 14, need = n, minX = 12 }
      fill(d, 19, 12, 25, 15, "#")          -- plateau (crate step)
      ice(d, 27, 33)
      d.plates[#d.plates + 1] = { x = 35, row = 15, w = 3, id = "a", need = n, latch = true }
      fill(d, 40, 1, 40, 12, "#")
      d.gates[#d.gates + 1] = { x = 40, row = 13, h = 3, sources = { "a" }, latch = true }
      d.springs[#d.springs + 1] = { x = 44, row = 15 }
      fill(d, 46, 9, 50, 9, "#")            -- key ledge (spring)
      spikes(d, 46, 49)
      ice(d, 52, 56)
      spikes(d, 58, 58)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 48, row = 8 }
      d.door = { x = 60, row = 15 }
      return d
    end,
  },
  -- 16 ---------------------------------------------------------------------
  {
    name = "Frozen Lift", theme = 6,
    build = function(n)
      local d = new(58, 18, "Frozen Lift", nil, 6)
      fill(d, 1, 16, 13, 18, "#")
      fill(d, 20, 8, 34, 18, "#")           -- shelf...
      fill(d, 20, 8, 34, 8, "~")            -- ...with an icy top
      fill(d, 26, 5, 28, 5, "#")            -- key ledge (stack, on ice)
      spikes(d, 31, 32, 7)
      fill(d, 45, 8, 58, 18, "#")           -- far ledge
      spikes(d, 50, 50, 7)
      d.lifts[#d.lifts + 1] = { x = 14, row = 16, w = 6, rise = 8, need = n }
      d.movers[#d.movers + 1] = { x = 35, row = 8, w = 3, dx = 7, dy = 0, speed = 125 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 27, row = 4 }
      d.door = { x = 55, row = 7 }
      return d
    end,
  },
  -- 17: auto-scroller #5 ------------------------------------------------------
  {
    name = "Ice Dash", theme = 6, scroll = true,
    build = function(n)
      local d = new(92, 18, "Ice Dash", nil, 6)
      d.scroll = scrollSpeed(5)
      floor(d, 1, 92)
      ice(d, 13, 30)
      pit(d, 20, 21)
      spikes(d, 27, 28)
      d.springs[#d.springs + 1] = { x = 37, row = 15 }
      fill(d, 38, 9, 40, 15, "#")           -- tall wall: use the spring
      ice(d, 41, 55)
      pit(d, 48, 50)
      spikes(d, 53, 54)
      spikes(d, 58, 67)
      fill(d, 60, 14, 61, 14, "#")
      fill(d, 64, 14, 65, 14, "#")
      ice(d, 68, 74)
      pit(d, 75, 77)
      fill(d, 80, 14, 81, 15, "#")
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 88, row = 15 }
      return d
    end,
  },
  -- 18 ---------------------------------------------------------------------
  {
    name = "Platform Panic", theme = 3,
    build = function(n)
      local d = new(64, 18, "Platform Panic", nil, 3)
      fill(d, 1, 16, 10, 18, "#")
      fill(d, 19, 14, 21, 18, "#")          -- island A
      fill(d, 25, 10, 27, 18, "#")          -- island B
      fill(d, 26, 7, 28, 7, "#")            -- key ledge above B (stack)
      fill(d, 38, 12, 40, 18, "#")          -- island C
      fill(d, 55, 16, 64, 18, "#")
      spikes(d, 58, 59)
      d.movers[#d.movers + 1] = { x = 11, row = 16, w = 3, dx = 5, dy = 0, speed = 125 }
      d.movers[#d.movers + 1] = { x = 22, row = 13, w = 2, dx = 0, dy = -3, speed = 100 }
      d.movers[#d.movers + 1] = { x = 28, row = 10, w = 3, dx = 7, dy = 0, speed = 130 }
      d.movers[#d.movers + 1] = { x = 41, row = 12, w = 3, dx = 9, dy = 0, speed = 140 }
      d.spawn = { x = 1, row = 15 }
      d.key = { x = 27, row = 6 }
      d.door = { x = 62, row = 15 }
      return d
    end,
  },
  -- 19: a tall level, climbing up -------------------------------------------
  {
    name = "Sky Climb", theme = 1,
    build = function(n)
      local d = new(40, 30, "Sky Climb", nil, 1)
      fill(d, 1, 28, 40, 30, "#")           -- ground (top is row 28)
      fill(d, 12, 26, 17, 26, "#")          -- 2 up
      fill(d, 20, 24, 25, 24, "#")          -- 2 up
      fill(d, 28, 22, 34, 22, "#")          -- 2 up, with a spring at its end
      d.springs[#d.springs + 1] = { x = 34, row = 21 }
      fill(d, 36, 15, 40, 15, "#")          -- the spring lands you here
      spikes(d, 38, 38, 14)
      d.movers[#d.movers + 1] = { x = 33, row = 15, w = 3, dx = 0, dy = -4, speed = 90 }
      fill(d, 21, 11, 32, 11, "~")          -- icy shelf at the top of the rising platform
      spikes(d, 26, 26, 10)
      fill(d, 22, 8, 23, 8, "#")            -- key ledge above the icy shelf (stack)
      fill(d, 9, 11, 18, 11, "#")           -- the goal shelf
      d.spawn = { x = 2, row = 27 }
      d.key = { x = 22, row = 7 }
      d.door = { x = 11, row = 10 }
      return d
    end,
  },
  -- 20: auto-scroller #6 ------------------------------------------------------
  {
    name = "Scroll Storm", theme = 5, scroll = true,
    build = function(n)
      local d = new(100, 18, "Scroll Storm", nil, 5)
      d.scroll = scrollSpeed(6)
      floor(d, 1, 100)
      pit(d, 12, 14)
      ice(d, 18, 26)
      spikes(d, 24, 25)
      pit(d, 30, 32)
      d.springs[#d.springs + 1] = { x = 36, row = 15 }
      fill(d, 37, 9, 39, 15, "#")
      pit(d, 46, 53)
      ice(d, 54, 60)
      spikes(d, 61, 62)
      spikes(d, 66, 73)
      fill(d, 68, 14, 69, 14, "#")
      fill(d, 72, 14, 73, 14, "#")
      pit(d, 78, 80)
      fill(d, 83, 14, 84, 15, "#")
      fill(d, 85, 12, 86, 15, "#")
      pit(d, 91, 93)
      d.movers[#d.movers + 1] = { x = 46, row = 16, w = 3, dx = 5, dy = 0, speed = 150, wait = 0.15 }
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 97, row = 15 }
      return d
    end,
  },
  -- 21 ---------------------------------------------------------------------
  {
    name = "The Gauntlet", theme = 3,
    build = function(n)
      local d = new(72, 18, "The Gauntlet", nil, 3)
      floor(d, 1, 72)
      d.plates[#d.plates + 1] = { x = 9, row = 15, w = 2, id = "a", need = halfHold(n), latch = false }
      fill(d, 14, 1, 14, 12, "#")
      d.gates[#d.gates + 1] = { x = 14, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      d.plates[#d.plates + 1] = { x = 16, row = 15, w = 2, id = "b", need = 1, latch = false }
      d.crates[#d.crates + 1] = { x = 24, row = 14, need = n, minX = 24 }
      fill(d, 31, 12, 36, 15, "#")          -- plateau (crate step)
      ice(d, 37, 44)
      spikes(d, 41, 41)
      pit(d, 45, 52)
      d.movers[#d.movers + 1] = { x = 45, row = 16, w = 3, dx = 5, dy = 0, speed = 130 }
      d.plates[#d.plates + 1] = { x = 55, row = 15, w = 3, id = "c", need = most(n), latch = true }
      fill(d, 60, 1, 60, 12, "#")
      d.gates[#d.gates + 1] = { x = 60, row = 13, h = 3, sources = { "c" }, latch = true }
      d.springs[#d.springs + 1] = { x = 63, row = 15 }
      fill(d, 65, 9, 69, 9, "#")            -- key ledge (spring)
      spikes(d, 65, 68)
      d.spawn = { x = 1, row = 15 }
      d.key = { x = 67, row = 8 }
      d.door = { x = 70, row = 15 }
      return d
    end,
  },
  -- 22: the finale ----------------------------------------------------------
  {
    name = "The Big Huddle", theme = 5,
    build = function(n)
      local d = new(80, 18, "The Big Huddle", nil, 5)
      fill(d, 1, 16, 27, 18, "#")
      d.crates[#d.crates + 1] = { x = 10, row = 14, need = n, minX = 10 }
      fill(d, 16, 12, 21, 15, "#")          -- plateau (crate step)
      d.lifts[#d.lifts + 1] = { x = 28, row = 16, w = 6, rise = 6, need = n }
      fill(d, 34, 10, 52, 18, "#")          -- shelf...
      fill(d, 34, 10, 46, 10, "~")          -- ...partly icy
      spikes(d, 39, 40, 9)
      d.plates[#d.plates + 1] = { x = 42, row = 9, w = 2, id = "a", need = halfHold(n), latch = false }
      fill(d, 47, 1, 47, 6, "#")
      d.gates[#d.gates + 1] = { x = 47, row = 7, h = 3, sources = { "a", "b" }, latch = false }
      d.plates[#d.plates + 1] = { x = 49, row = 9, w = 2, id = "b", need = 1, latch = false }
      d.movers[#d.movers + 1] = { x = 53, row = 10, w = 3, dx = 7, dy = 0, speed = 140 }
      fill(d, 63, 10, 80, 18, "#")          -- far side
      fill(d, 66, 7, 68, 7, "#")            -- key ledge (stack)
      spikes(d, 71, 72, 9)
      d.spawn = { x = 1, row = 15 }
      d.key = { x = 67, row = 6 }
      d.door = { x = 77, row = 9 }
      return d
    end,
  },
  -- 23: the puzzle levels start here. A crate weighs as much as a buddy. -----
  {
    name = "Doorstop", theme = 2, teaches = { "weight" },
    build = function(n)
      local d = new(50, 18, "Doorstop",
        "A crate weighs as much as a buddy, so it can hold a button down.", 2)
      d.crateWeight = true
      floor(d, 1, 50)
      d.plates[#d.plates + 1] = { x = 3, row = 15, w = 2, id = "a", need = 1, latch = false }
      fill(d, 5, 14, 9, 15, "#")            -- shelf above the button, behind the start
      d.crates[#d.crates + 1] = { x = 6, row = 12, need = 1, minX = 3, maxX = 6 }
      fill(d, 24, 1, 24, 12, "#")
      d.gates[#d.gates + 1] = { x = 24, row = 13, h = 3, sources = { "a" }, latch = false }
      fill(d, 30, 13, 33, 13, "#")          -- key ledge (stack)
      spikes(d, 38, 39)
      d.spawn = { x = 11, row = 15 }
      d.key = { x = 31, row = 12 }
      d.door = { x = 46, row = 15 }
      return d
    end,
  },
  -- 24: red gates shut while their button is pressed ----------------------
  {
    name = "Red Light", theme = 3, teaches = { "red" },
    build = function(n)
      local d = new(58, 18, "Red Light",
        "Red gates work the other way round: they shut while their button is pressed.", 3)
      floor(d, 1, 58)
      d.plates[#d.plates + 1] = { x = 12, row = 15, w = 2, id = "a", need = 1, latch = false }
      fill(d, 20, 1, 20, 12, "#")
      d.gates[#d.gates + 1] = { x = 20, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      fill(d, 25, 14, 27, 14, "#")          -- low ledge with the key
      fill(d, 33, 1, 33, 12, "#")
      d.gates[#d.gates + 1] = { x = 33, row = 13, h = 3, sources = { "a" }, red = true }
      d.plates[#d.plates + 1] = { x = 39, row = 15, w = 2, id = "b", need = 1, latch = false }
      spikes(d, 46, 47)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 26, row = 13 }
      d.door = { x = 54, row = 15 }
      return d
    end,
  },
  -- 25: one crate, two jobs. Use it as a step before it becomes a doorstop.
  {
    name = "Step or Stop?", theme = 4,
    build = function(n)
      local d = new(54, 18, "Step or Stop?", nil, 4)
      d.crateWeight = true
      floor(d, 1, 54)
      d.crates[#d.crates + 1] = { x = 10, row = 14, need = 1, minX = 3 }
      fill(d, 16, 11, 19, 11, "#")          -- key ledge, five tiles up: crate + stack
      fill(d, 30, 16, 32, 17, ".")          -- a dip with a button at the bottom
      d.plates[#d.plates + 1] = { x = 30, row = 17, w = 3, id = "a", need = 1, latch = false }
      fill(d, 37, 1, 37, 12, "#")
      d.gates[#d.gates + 1] = { x = 37, row = 13, h = 3, sources = { "a" }, latch = false }
      spikes(d, 43, 44)
      d.spawn = { x = 1, row = 15 }
      d.key = { x = 17, row = 10 }
      d.door = { x = 50, row = 15 }
      return d
    end,
  },
  -- 26: the lift wants one more rider than the team has ----------------------
  {
    name = "Extra Passenger", theme = 1,
    build = function(n)
      local d = new(52, 18, "Extra Passenger", nil, 1)
      d.crateWeight = true
      fill(d, 1, 16, 21, 18, "#")
      fill(d, 9, 13, 14, 15, "#")           -- high shelf with the crate (stack)
      d.crates[#d.crates + 1] = { x = 11, row = 11, need = 1, minX = 11 }
      d.lifts[#d.lifts + 1] = { x = 22, row = 16, w = 4, rise = 7, need = n + 1, stay = true }
      fill(d, 26, 9, 52, 18, "#")           -- cliff top
      fill(d, 31, 9, 33, 10, ".")           -- dip with a button
      d.plates[#d.plates + 1] = { x = 31, row = 10, w = 3, id = "a", need = 1, latch = false }
      fill(d, 38, 1, 38, 5, "#")
      d.gates[#d.gates + 1] = { x = 38, row = 6, h = 3, sources = { "a" }, latch = false }
      fill(d, 42, 6, 44, 6, "#")            -- key ledge (stack)
      d.spawn = { x = 1, row = 15 }
      d.key = { x = 43, row = 5 }
      d.door = { x = 49, row = 8 }
      return d
    end,
  },
  -- 27: everything at once ------------------------------------------------
  {
    name = "Think Tank", theme = 5,
    build = function(n)
      local d = new(45, 18, "Think Tank", nil, 5)
      d.crateWeight = true
      floor(d, 1, 45)
      fill(d, 1, 14, 4, 15, "#")            -- shelf with the crate, above the first button
      d.crates[#d.crates + 1] = { x = 2, row = 12, need = 1, minX = 2 }
      d.plates[#d.plates + 1] = { x = 5, row = 15, w = 2, id = "a", need = 1, latch = false }
      fill(d, 20, 1, 20, 12, "#")
      d.gates[#d.gates + 1] = { x = 20, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      fill(d, 21, 9, 34, 9, "#")            -- upper floor
      fill(d, 33, 10, 33, 12, "#")
      d.gates[#d.gates + 1] = { x = 33, row = 13, h = 3, sources = { "a" }, red = true }
      pit(d, 35, 38)
      d.lifts[#d.lifts + 1] = { x = 35, row = 16, w = 4, rise = 7, need = n + 1, stay = true }
      fill(d, 39, 1, 45, 8, "#")            -- roof over the far button
      d.plates[#d.plates + 1] = { x = 41, row = 15, w = 2, id = "b", need = 1, latch = false }
      fill(d, 24, 6, 26, 6, "#")            -- key ledge upstairs (stack)
      fill(d, 32, 8, 32, 8, "#")            -- a bump: hop it, but the crate can't block the door
      d.spawn = { x = 8, row = 15 }
      d.key = { x = 25, row = 5 }
      d.door = { x = 30, row = 8 }
      return d
    end,
  },
}

return Levels
