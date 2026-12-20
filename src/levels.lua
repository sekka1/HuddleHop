-- Level definitions for Huddle Hop.
-- Coordinates are in tiles (1-based). Rows count from the top; a "row" on an
-- object means the cell it sits in, so its bottom rests on the top of row+1.
-- Every builder takes n = number of players so requirements scale 2..8.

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

local function half(n) return math.max(2, math.ceil(n / 2)) end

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
  {
    name = "Warm-Up Hop",
    build = function(n)
      local d = new(44, 18, "Warm-Up Hop",
        "Grab the key, open the door, and get everyone inside!", 1)
      fill(d, 1, 16, 44, 18, "#")
      fill(d, 19, 16, 21, 18, ".")          -- pit
      fill(d, 13, 14, 15, 15, "#")          -- small step
      fill(d, 26, 13, 30, 13, "#")          -- key ledge (needs a stack of 2)
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 28, row = 12 }
      d.door = { x = 41, row = 15 }
      d.signs = {
        { x = 10, row = 15, text = "Jump with A" },
        { x = 24, row = 15, text = "Too high? Stand on a friend's head!" },
      }
      return d
    end,
  },
  {
    name = "Push Together",
    build = function(n)
      local need = half(n)
      local d = new(48, 18, "Push Together",
        "Buttons and crates need a crowd. Work as a team!", 2)
      fill(d, 1, 16, 48, 18, "#")
      fill(d, 17, 1, 17, 12, "#")           -- wall above the gate
      fill(d, 30, 12, 37, 15, "#")          -- high plateau (needs the crate)
      fill(d, 41, 15, 42, 15, "^")          -- spikes
      d.plates[#d.plates + 1] = { x = 11, row = 15, w = 2, id = "a", need = need, latch = true }
      d.gates[#d.gates + 1] = { x = 17, row = 13, h = 3, sources = { "a" }, latch = true }
      d.crates[#d.crates + 1] = { x = 21, row = 14, need = need, minX = 21 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 34, row = 11 }
      d.door = { x = 45, row = 15 }
      d.signs = {
        { x = 7, row = 15, text = "Pile onto the button!" },
        { x = 25, row = 15, text = "Push the crate to the wall" },
      }
      return d
    end,
  },
  {
    name = "Hold the Door",
    build = function(n)
      local d = new(46, 18, "Hold the Door",
        "Some hold the button while the rest go through...", 3)
      fill(d, 1, 16, 46, 18, "#")
      fill(d, 15, 1, 15, 12, "#")           -- wall above the gate
      fill(d, 28, 9, 32, 9, "#")            -- high ledge with the key
      fill(d, 36, 15, 37, 15, "^")
      d.plates[#d.plates + 1] = { x = 10, row = 15, w = 2, id = "a", need = math.max(1, math.ceil(n / 2)), latch = false }
      d.plates[#d.plates + 1] = { x = 18, row = 15, w = 2, id = "b", need = 1, latch = false }
      d.gates[#d.gates + 1] = { x = 15, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      d.springs[#d.springs + 1] = { x = 26, row = 15 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 30, row = 8 }
      d.door = { x = 42, row = 15 }
      d.signs = {
        { x = 5, row = 15, text = "Hold to open the gate" },
        { x = 24, row = 15, text = "Now hold this one for friends!" },
      }
      return d
    end,
  },
  {
    name = "All Aboard",
    build = function(n)
      local d = new(40, 18, "All Aboard",
        "The lift only moves when the WHOLE team is on it.", 4)
      fill(d, 1, 16, 13, 18, "#")           -- lower floor
      fill(d, 20, 7, 40, 18, "#")           -- tall cliff
      fill(d, 25, 6, 26, 6, "^")            -- spikes on the top
      fill(d, 29, 4, 31, 4, "#")            -- key platform (needs a stack)
      d.lifts[#d.lifts + 1] = { x = 14, row = 16, w = 6, rise = 9, need = n }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 30, row = 3 }
      d.door = { x = 36, row = 6 }
      d.signs = {
        { x = 9, row = 15, text = "Everyone aboard!" },
        { x = 22, row = 6, text = "Mind the spikes" },
      }
      return d
    end,
  },
  {
    name = "Everybody Now!",
    build = function(n)
      local d = new(60, 18, "Everybody Now!",
        "Everything you've learned. Everyone pushes, everyone presses!", 5)
      fill(d, 1, 16, 60, 18, "#")
      fill(d, 20, 12, 27, 15, "#")          -- plateau
      fill(d, 36, 1, 36, 12, "#")           -- wall above gate
      fill(d, 42, 9, 46, 9, "#")            -- key ledge
      fill(d, 42, 15, 45, 15, "^")          -- spikes under the ledge
      fill(d, 50, 15, 51, 15, "^")
      d.crates[#d.crates + 1] = { x = 12, row = 14, need = n, minX = 12 }
      d.plates[#d.plates + 1] = { x = 30, row = 15, w = 3, id = "a", need = n, latch = true }
      d.gates[#d.gates + 1] = { x = 36, row = 13, h = 3, sources = { "a" }, latch = true }
      d.springs[#d.springs + 1] = { x = 40, row = 15 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 44, row = 8 }
      d.door = { x = 56, row = 15 }
      d.signs = {
        { x = 10, row = 15, text = "EVERYONE push!" },
        { x = 27, row = 15, text = "ALL on the button!" },
      }
      return d
    end,
  },
  -- 6: first auto-scroller. Keep up with the screen!
  {
    name = "Run, Huddle, Run!", scroll = true,
    build = function(n)
      local d = new(90, 18, "Run, Huddle, Run!",
        "The screen keeps moving. Don't get left behind!", 1)
      d.scroll = 75
      fill(d, 1, 16, 90, 18, "#")
      fill(d, 16, 14, 17, 15, "#")          -- step
      fill(d, 22, 16, 23, 18, ".")          -- gap
      fill(d, 28, 15, 30, 15, "#")          -- bump
      fill(d, 35, 16, 37, 18, ".")          -- wider gap
      fill(d, 44, 9, 46, 15, "#")           -- tall wall: use the spring
      fill(d, 52, 15, 53, 15, "^")
      fill(d, 60, 16, 62, 18, ".")
      fill(d, 66, 14, 68, 15, "#")          -- stairs up
      fill(d, 69, 12, 71, 15, "#")
      fill(d, 76, 16, 78, 18, ".")
      d.springs[#d.springs + 1] = { x = 43, row = 15 }
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 86, row = 15 }
      d.signs = { { x = 40, row = 15, text = "Boing!" } }
      return d
    end,
  },
  -- 7: moving platforms over a big pit
  {
    name = "Raft Ride",
    build = function(n)
      local d = new(56, 18, "Raft Ride",
        "Hop on the moving platforms. Time your jumps!", 4)
      fill(d, 1, 16, 12, 18, "#")
      fill(d, 25, 14, 28, 18, "#")          -- island
      fill(d, 41, 16, 56, 18, "#")
      fill(d, 45, 13, 47, 13, "#")          -- key ledge (stack)
      fill(d, 50, 15, 50, 15, "^")
      d.movers[#d.movers + 1] = { x = 13, row = 16, w = 3, dx = 8, dy = 0, speed = 120 }
      d.movers[#d.movers + 1] = { x = 29, row = 15, w = 3, dx = 8, dy = 0, speed = 120 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 46, row = 12 }
      d.door = { x = 53, row = 15 }
      d.signs = { { x = 9, row = 15, text = "Ride the rafts" } }
      return d
    end,
  },
  -- 8: two buttons, a crate and a hold-gate in one level
  {
    name = "Double Trouble",
    build = function(n)
      local need = half(n)
      local d = new(56, 18, "Double Trouble",
        "Two gates, one crate. Split up and help each other!", 2)
      fill(d, 1, 16, 56, 18, "#")
      fill(d, 16, 1, 16, 12, "#")
      fill(d, 27, 12, 32, 15, "#")          -- plateau (crate step)
      fill(d, 39, 1, 39, 12, "#")
      fill(d, 46, 13, 48, 13, "#")          -- key ledge (stack)
      fill(d, 50, 15, 51, 15, "^")
      d.plates[#d.plates + 1] = { x = 11, row = 15, w = 2, id = "a", need = need, latch = true }
      d.gates[#d.gates + 1] = { x = 16, row = 13, h = 3, sources = { "a" }, latch = true }
      d.crates[#d.crates + 1] = { x = 19, row = 14, need = need, minX = 19 }
      d.plates[#d.plates + 1] = { x = 35, row = 15, w = 2, id = "b", need = math.max(1, math.ceil(n / 2)), latch = false }
      d.plates[#d.plates + 1] = { x = 42, row = 15, w = 2, id = "c", need = 1, latch = false }
      d.gates[#d.gates + 1] = { x = 39, row = 13, h = 3, sources = { "b", "c" }, latch = false }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 47, row = 12 }
      d.door = { x = 54, row = 15 }
      return d
    end,
  },
  -- 9: auto-scroller with a gate someone has to hold
  {
    name = "Hold & Hurry", scroll = true,
    build = function(n)
      local d = new(80, 18, "Hold & Hurry",
        "Someone holds the button, the rest run. You'll catch up!", 3)
      d.scroll = 85
      fill(d, 1, 16, 80, 18, "#")
      fill(d, 18, 16, 20, 18, ".")
      fill(d, 30, 1, 30, 12, "#")           -- wall above the gate
      fill(d, 36, 14, 37, 15, "#")
      fill(d, 44, 15, 53, 15, "^")          -- spike field...
      fill(d, 46, 14, 47, 14, "#")          -- ...with stepping blocks
      fill(d, 50, 14, 51, 14, "#")
      fill(d, 58, 16, 60, 18, ".")
      fill(d, 65, 15, 66, 15, "^")
      fill(d, 70, 14, 71, 15, "#")
      d.plates[#d.plates + 1] = { x = 25, row = 15, w = 2, id = "a", need = 1, latch = false }
      d.gates[#d.gates + 1] = { x = 30, row = 13, h = 3, sources = { "a" }, latch = false }
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 76, row = 15 }
      d.signs = { { x = 22, row = 15, text = "Hold it open!" } }
      return d
    end,
  },
  -- 10: lift, a key up high, then rising and sliding platforms
  {
    name = "Up and Over",
    build = function(n)
      local d = new(52, 18, "Up and Over",
        "All aboard, then ride the platforms across.", 4)
      fill(d, 1, 16, 12, 18, "#")
      fill(d, 19, 10, 30, 18, "#")          -- shelf
      fill(d, 23, 7, 25, 7, "#")            -- key ledge (stack)
      fill(d, 28, 9, 29, 9, "^")
      fill(d, 45, 8, 52, 18, "#")           -- far ledge
      d.lifts[#d.lifts + 1] = { x = 13, row = 16, w = 6, rise = 6, need = n }
      d.movers[#d.movers + 1] = { x = 31, row = 10, w = 3, dx = 6, dy = 0, speed = 85 }
      d.movers[#d.movers + 1] = { x = 41, row = 13, w = 3, dx = 0, dy = -5, speed = 70 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 24, row = 6 }
      d.door = { x = 49, row = 7 }
      return d
    end,
  },
  -- 11: fast auto-scroller
  {
    name = "Speedy Scroll", scroll = true,
    build = function(n)
      local d = new(96, 18, "Speedy Scroll",
        "Faster now! Stick together and keep moving.", 5)
      d.scroll = 110
      fill(d, 1, 16, 96, 18, "#")
      fill(d, 14, 16, 16, 18, ".")
      fill(d, 21, 15, 22, 15, "^")
      fill(d, 26, 14, 27, 15, "#")
      fill(d, 31, 16, 33, 18, ".")
      fill(d, 41, 15, 54, 15, "^")          -- long spike floor...
      fill(d, 41, 9, 54, 9, "#")            -- ...with a high road above it
      fill(d, 62, 16, 69, 18, ".")          -- big pit with a platform
      fill(d, 74, 15, 75, 15, "^")
      fill(d, 79, 14, 80, 15, "#")
      fill(d, 81, 12, 82, 15, "#")
      fill(d, 86, 16, 88, 18, ".")
      d.springs[#d.springs + 1] = { x = 39, row = 15 }
      d.movers[#d.movers + 1] = { x = 62, row = 16, w = 3, dx = 5, dy = 0, speed = 110, wait = 0.2 }
      d.spawn = { x = 2, row = 15 }
      d.door = { x = 92, row = 15 }
      return d
    end,
  },
  -- 12: the big one
  {
    name = "The Big Huddle",
    build = function(n)
      local half2 = math.max(1, math.ceil(n / 2))
      local d = new(70, 18, "The Big Huddle",
        "The final test. Everything, all together!", 5)
      fill(d, 1, 16, 70, 18, "#")
      fill(d, 18, 12, 23, 15, "#")          -- plateau (crate step)
      fill(d, 30, 1, 30, 12, "#")
      fill(d, 36, 16, 45, 18, ".")          -- pit
      fill(d, 53, 1, 53, 12, "#")
      fill(d, 58, 9, 62, 9, "#")            -- key ledge
      fill(d, 58, 15, 61, 15, "^")
      fill(d, 64, 15, 64, 15, "^")
      d.crates[#d.crates + 1] = { x = 12, row = 14, need = n, minX = 12 }
      d.plates[#d.plates + 1] = { x = 25, row = 15, w = 2, id = "a", need = half2, latch = false }
      d.plates[#d.plates + 1] = { x = 33, row = 15, w = 2, id = "b", need = 1, latch = false }
      d.gates[#d.gates + 1] = { x = 30, row = 13, h = 3, sources = { "a", "b" }, latch = false }
      d.movers[#d.movers + 1] = { x = 36, row = 16, w = 3, dx = 7, dy = 0, speed = 90 }
      d.plates[#d.plates + 1] = { x = 48, row = 15, w = 3, id = "c", need = n, latch = true }
      d.gates[#d.gates + 1] = { x = 53, row = 13, h = 3, sources = { "c" }, latch = true }
      d.springs[#d.springs + 1] = { x = 56, row = 15 }
      d.spawn = { x = 2, row = 15 }
      d.key = { x = 60, row = 8 }
      d.door = { x = 67, row = 15 }
      d.signs = { { x = 10, row = 15, text = "EVERYONE push!" } }
      return d
    end,
  },
}

return Levels
