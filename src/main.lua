-- Huddle Hop: a local co-op platformer for 2 to 8 players.
local Levels = require("levels")
local Audio = require("audio")
local U = require("util")

---------------------------------------------------------------------------
-- Constants
---------------------------------------------------------------------------
local VW, VH = 1280, 720
local TS = 40
local PW, PH = 30, 34
local GRAV = 2300
local FALL_MAX = 950
local MOVE_SPEED = 270
local ACC_GROUND, ACC_AIR, FRICTION = 2600, 1700, 3200
local ICE_ACC, ICE_FRICTION = 520, 160 -- on ice you speed up slowly and keep sliding
local JUMP_V = 690
local SPRING_V = 1180
local CRATE_SPEED = 170
local LIFT_SPEED = 90
local COYOTE, JUMPBUF = 0.09, 0.12
local STEP = 1 / 120
local MAX_PLAYERS = 8

-- Body colours players can pick from (Y in the lobby). The first 8 are defaults.
local PALETTE = {
  { 1.00, 0.55, 0.58 }, -- strawberry
  { 0.45, 0.72, 1.00 }, -- sky
  { 1.00, 0.86, 0.38 }, -- lemon
  { 0.50, 0.88, 0.60 }, -- mint
  { 0.76, 0.62, 1.00 }, -- lilac
  { 1.00, 0.68, 0.40 }, -- peach
  { 1.00, 0.66, 0.86 }, -- bubblegum
  { 0.42, 0.88, 0.88 }, -- aqua
  { 0.98, 0.95, 0.88 }, -- marshmallow
  { 0.74, 0.55, 0.42 }, -- cocoa
  { 0.72, 0.92, 0.40 }, -- lime
  { 0.55, 0.58, 0.92 }, -- periwinkle
}
local COLOR_NAMES = { "Strawberry", "Sky", "Lemon", "Mint", "Lilac", "Peach", "Bubblegum", "Aqua",
  "Marshmallow", "Cocoa", "Lime", "Periwinkle" }
local COLORS = PALETTE
-- Original characters players can pick from (X in the lobby).
local CHARACTERS = {
  { id = "mochi", name = "Mochi" },
  { id = "bunny", name = "Hops" },
  { id = "kitty", name = "Whisk" },
  { id = "chick", name = "Peep" },
  { id = "bear", name = "Cubby" },
  { id = "frog", name = "Ribbit" },
  { id = "sprout", name = "Sprout" },
  { id = "sheep", name = "Puff" },
}
-- Each button has a lamp colour, and every gate it works shows the same lamp.
local WIRE = { { 1, 0.82, 0.2 }, { 0.35, 0.78, 1 }, { 1, 0.5, 0.82 }, { 0.5, 0.92, 0.42 } }

local THEMES = {
  { top = { 0.47, 0.74, 0.98 }, bot = { 0.80, 0.92, 1.00 }, hill = { 0.55, 0.80, 0.60 }, grass = { 0.40, 0.78, 0.36 }, dirt = { 0.58, 0.40, 0.27 } },
  { top = { 0.98, 0.70, 0.50 }, bot = { 1.00, 0.90, 0.72 }, hill = { 0.88, 0.62, 0.50 }, grass = { 0.55, 0.78, 0.30 }, dirt = { 0.62, 0.42, 0.30 } },
  { top = { 0.55, 0.50, 0.90 }, bot = { 0.90, 0.75, 0.95 }, hill = { 0.62, 0.55, 0.85 }, grass = { 0.42, 0.80, 0.62 }, dirt = { 0.45, 0.36, 0.42 } },
  { top = { 0.30, 0.70, 0.85 }, bot = { 0.75, 0.95, 0.92 }, hill = { 0.40, 0.72, 0.70 }, grass = { 0.50, 0.85, 0.40 }, dirt = { 0.50, 0.42, 0.36 } },
  { top = { 0.14, 0.16, 0.38 }, bot = { 0.55, 0.35, 0.60 }, hill = { 0.28, 0.25, 0.48 }, grass = { 0.95, 0.60, 0.35 }, dirt = { 0.35, 0.28, 0.40 } },
  { top = { 0.55, 0.78, 0.95 }, bot = { 0.92, 0.97, 1.00 }, hill = { 0.85, 0.92, 0.98 }, grass = { 0.92, 0.96, 1.00 }, dirt = { 0.48, 0.55, 0.68 } },
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local G = {
  state = "lobby", -- lobby | play | clear | finale
  paused = false,
  slots = {},
  world = nil,
  levelIndex = 1,
  startLevel = 1,
  toasts = {},
  connects = 0,
  disconnects = 0,
  time = 0,
  acc = 0,
  clearTimer = 0,
  runTime = 0,
  selftest = false,
}
local fonts = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local overlaps, clamp, approach = U.overlaps, U.clamp, U.approach
local function setc(c, a) love.graphics.setColor(c[1], c[2], c[3], a or 1) end
local function drawLamp(x, y, col)
  love.graphics.setColor(0.12, 0.12, 0.16)
  love.graphics.circle("fill", x, y, 8)
  setc(col)
  love.graphics.circle("fill", x, y, 6)
  love.graphics.setColor(1, 1, 1, 0.7)
  love.graphics.circle("fill", x - 2, y - 2, 2)
end
local function shade(c, f) return { c[1] * f, c[2] * f, c[3] * f } end
local function lighten(c, f) return { c[1] + (1 - c[1]) * f, c[2] + (1 - c[2]) * f, c[3] + (1 - c[3]) * f } end

local function toast(msg, color)
  table.insert(G.toasts, { msg = msg, t = 4.5, color = color })
  while #G.toasts > 5 do table.remove(G.toasts, 1) end
end

local fmtTime = U.fmtTime

---------------------------------------------------------------------------
-- Players and devices
---------------------------------------------------------------------------
local function newPlayer(slot, device)
  return {
    slot = slot, device = device, connected = true, w = PW, h = PH,
    x = 0, y = 0, vx = 0, vy = 0, face = 1, sqx = 1, sqy = 1,
    prevJump = true, jumpBuf = 0, coyote = 0, onGround = false,
    inMove = 0, inJump = false, dxStep = 0, inWorld = false,
    blink = math.random() * 3, walkT = 0,
    char = (slot - 1) % #CHARACTERS + 1, color = slot,
  }
end

local function pcol(p)
  if not p.connected then return { 0.62, 0.62, 0.66 } end
  return PALETTE[p.color] or PALETTE[1]
end

local function colorTaken(c, except)
  for i = 1, MAX_PLAYERS do
    local q = G.slots[i]
    if q and q ~= except and q.color == c then return true end
  end
  return false
end

-- next colour (dir = 1 or -1) that no other player is using
local function cycleColor(p, dir)
  p.color = U.nextFree(p.color, dir, #PALETTE, function(c) return colorTaken(c, p) end)
end

local function cycleChar(p, dir)
  p.char = (p.char - 1 + dir) % #CHARACTERS + 1
end

local function deviceLabel(p)
  local d = p.device
  if not p.connected then return "Disconnected" end
  if d.kind == "pad" then return "Controller #" .. d.joy:getID()
  elseif d.kind == "kb" then return d.set == 1 and "Keyboard (WASD)" or "Keyboard (arrows)"
  else return "Bot" end
end

local function slotForJoystick(j)
  for i = 1, MAX_PLAYERS do
    local p = G.slots[i]
    if p and p.device.kind == "pad" and p.device.joy == j then return p end
  end
end
local function slotForKb(set)
  for i = 1, MAX_PLAYERS do
    local p = G.slots[i]
    if p and p.device.kind == "kb" and p.device.set == set then return p end
  end
end
local function freeSlot()
  for i = 1, MAX_PLAYERS do if not G.slots[i] then return i end end
end
local function connectedCount()
  local n = 0
  for i = 1, MAX_PLAYERS do if G.slots[i] and G.slots[i].connected then n = n + 1 end end
  return n
end
local function gamepadCount()
  local n, other = 0, 0
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isConnected() then
      if j:isGamepad() then n = n + 1 else other = other + 1 end
    end
  end
  return n, other
end

local function readInput(p)
  if p.forceInput then return p.forceInput.move or 0, p.forceInput.jump or false end
  if not p.connected then return 0, false end
  local d = p.device
  if d.kind == "pad" then
    local j = d.joy
    if not j:isConnected() then return 0, false end
    local mx, jump = 0, false
    if j:isGamepad() then
      local ax = j:getGamepadAxis("leftx")
      if ax > 0.35 then mx = 1 elseif ax < -0.35 then mx = -1 end
      if j:isGamepadDown("dpleft") then mx = -1 elseif j:isGamepadDown("dpright") then mx = 1 end
      jump = j:isGamepadDown("a")
    else
      if j:getAxisCount() >= 1 then
        local ax = j:getAxis(1)
        if ax > 0.35 then mx = 1 elseif ax < -0.35 then mx = -1 end
      end
      if j:getHatCount() >= 1 then
        local h = j:getHat(1)
        if h:find("l") then mx = -1 elseif h:find("r") then mx = 1 end
      end
      jump = j:getButtonCount() >= 1 and j:isDown(1)
    end
    return mx, jump
  elseif d.kind == "kb" then
    local kd = love.keyboard.isDown
    local mx = 0
    if d.set == 1 then
      if kd("a") then mx = mx - 1 end
      if kd("d") then mx = mx + 1 end
      return mx, kd("w") or kd("space")
    else
      if kd("left") then mx = mx - 1 end
      if kd("right") then mx = mx + 1 end
      return mx, kd("up") or kd("rctrl") or kd("kp0")
    end
  end
  return 0, false
end

---------------------------------------------------------------------------
-- Particles
---------------------------------------------------------------------------
local function burst(w, x, y, color, count, speed, life, size, up)
  if not w then return end
  for _ = 1, count do
    local a = math.random() * math.pi * 2
    local s = speed * (0.3 + math.random() * 0.7)
    table.insert(w.particles, {
      x = x, y = y, vx = math.cos(a) * s, vy = math.sin(a) * s - (up or 0),
      life = life * (0.6 + math.random() * 0.4), max = life, color = color,
      size = size * (0.6 + math.random() * 0.6), g = 600,
    })
  end
end

local function confetti(w, x, y, n)
  for _ = 1, n do
    table.insert(w.particles, {
      x = x + (math.random() - 0.5) * 200, y = y, vx = (math.random() - 0.5) * 500,
      vy = -300 - math.random() * 500, life = 2.5, max = 2.5,
      color = COLORS[math.random(1, 8)], size = 4 + math.random() * 4, g = 500, spin = math.random() * 6,
    })
  end
end

---------------------------------------------------------------------------
-- World construction
---------------------------------------------------------------------------
local function playersInSlotOrder()
  local list = {}
  for i = 1, MAX_PLAYERS do if G.slots[i] then list[#list + 1] = G.slots[i] end end
  return list
end

local function makeWorld(def, plist)
  local w = {
    def = def, W = def.W, H = def.H, g = def.g, pw = def.W * TS, ph = def.H * TS,
    plates = {}, gates = {}, crates = {}, lifts = {}, springs = {}, players = {},
    particles = {}, time = 0, theme = THEMES[def.theme or 1], plateById = {},
    cam = { x = 0, y = 0, z = 1 },
  }
  for _, d in ipairs(def.plates) do
    local o = { kind = "plate", x = (d.x - 1) * TS + 3, y = d.row * TS - 10, w = d.w * TS - 6, h = 10,
      id = d.id, need = d.need, latch = d.latch, active = false, latched = false, count = 0 }
    w.plates[#w.plates + 1] = o
    w.plateById[d.id] = o
    o.wire = WIRE[(#w.plates - 1) % #WIRE + 1]
  end
  for _, d in ipairs(def.gates) do
    local o = { kind = "gate", x = (d.x - 1) * TS + 5, y0 = (d.row - 1) * TS, w = TS - 10, fullH = d.h * TS,
      open = d.red and 1 or 0, sources = d.sources, latch = d.latch, latched = false, red = d.red }
    o.y = o.y0; o.h = o.fullH * (1 - o.open)
    w.gates[#w.gates + 1] = o
  end
  for _, d in ipairs(def.crates) do
    w.crates[#w.crates + 1] = { kind = "crate", x = (d.x - 1) * TS, y = (d.row - 1) * TS, w = 2 * TS, h = 2 * TS,
      vx = 0, vy = 0, need = d.need, minX = d.minX and (d.minX - 1) * TS, maxX = d.maxX and (d.maxX - 1) * TS,
      dxStep = 0, pushers = 0, sx = (d.x - 1) * TS, sy = (d.row - 1) * TS }
  end
  for _, d in ipairs(def.lifts) do
    local y0 = (d.row - 1) * TS
    w.lifts[#w.lifts + 1] = { kind = "lift", x = (d.x - 1) * TS, y = y0, w = d.w * TS, h = 20,
      y0 = y0, y1 = y0 - d.rise * TS, need = d.need, count = 0, dxStep = 0, stay = d.stay }
  end
  for _, d in ipairs(def.springs) do
    w.springs[#w.springs + 1] = { kind = "spring", x = (d.x - 1) * TS + 4, y = d.row * TS - 16, w = TS - 8, h = 16, squash = 0 }
  end
  w.movers = {}
  for _, d in ipairs(def.movers or {}) do
    local x0, y0 = (d.x - 1) * TS, (d.row - 1) * TS
    w.movers[#w.movers + 1] = { kind = "mover", oneway = true, x = x0, y = y0, w = d.w * TS, h = 14,
      x0 = x0, y0 = y0, x1 = x0 + (d.dx or 0) * TS, y1 = y0 + (d.dy or 0) * TS, speed = d.speed or 80,
      wait = d.wait or 0.5, pos = 0, dir = 1, pause = 0, dxStep = 0 }
  end
  if def.scroll then
    w.scroll = { speed = def.scroll, x = VW / 2, countdown = 3 }
  end
  if def.key then
    local kx, ky = (def.key.x - 0.5) * TS, (def.key.row - 0.5) * TS
    w.key = { x = kx, y = ky, hx = kx, hy = ky, carrier = nil, used = false }
  end
  if def.door then
    w.door = { x = (def.door.x - 1) * TS, y = (def.door.row - 2) * TS, w = 60, h = 80, open = false, anim = 0 }
    if not def.key then w.door.open = true end -- scrolling levels: just reach the door
  end
  for i, p in ipairs(plist) do
    p.x = (def.spawn.x - 1) * TS + 8 + (i - 1) * 38
    p.y = def.spawn.row * TS - PH
    p.vx, p.vy = 0, 0
    p.home, p.dead, p.supportRef, p.onGround = false, nil, nil, false
    p.inWorld = p.connected
    p.waiting = not p.connected
    p.jumpBuf, p.coyote, p.prevJump = 0, 0, true
    w.players[#w.players + 1] = p
  end
  -- camera starts centred on the spawn
  w.cam.x = clamp((def.spawn.x - 1) * TS + 160, VW / 2, math.max(VW / 2, w.pw - VW / 2))
  w.cam.y = w.ph - VH / 2
  w.cam.z = 1
  return w
end

---------------------------------------------------------------------------
-- Collision
---------------------------------------------------------------------------
local obsBuf, tilePool = {}, {}

local function isSolidCell(w, cx, cy)
  if cx < 1 or cx > w.W then return true end
  if cy < 1 or cy > w.H then return false end
  local c = w.g[cy][cx]
  return c == "#" or c == "~"
end

local function collect(w, e, x, y, ww, hh)
  local out = obsBuf
  local n = 0
  local x1, x2 = math.floor(x / TS) + 1, math.floor((x + ww - 0.0001) / TS) + 1
  local y1, y2 = math.floor(y / TS) + 1, math.floor((y + hh - 0.0001) / TS) + 1
  local ti = 0
  for cy = y1, y2 do
    for cx = x1, x2 do
      if isSolidCell(w, cx, cy) then
        ti = ti + 1
        local r = tilePool[ti]
        if not r then r = { ref = "tile" }; tilePool[ti] = r end
        r.x, r.y, r.w, r.h = (cx - 1) * TS, (cy - 1) * TS, TS, TS
        n = n + 1; out[n] = r
      end
    end
  end
  for _, o in ipairs(w.plates) do if o ~= e then n = n + 1; out[n] = o end end
  for _, o in ipairs(w.gates) do if o.h > 0.5 then n = n + 1; out[n] = o end end
  for _, o in ipairs(w.crates) do if o ~= e then n = n + 1; out[n] = o end end
  for _, o in ipairs(w.lifts) do n = n + 1; out[n] = o end
  for _, o in ipairs(w.springs) do n = n + 1; out[n] = o end
  for _, o in ipairs(w.movers) do n = n + 1; out[n] = o end
  for _, o in ipairs(w.players) do if o ~= e and o.inWorld then n = n + 1; out[n] = o end end
  return out, n
end

local function isFree(w, e, x, y)
  local obs, n = collect(w, e, x, y, e.w, e.h)
  for i = 1, n do
    local o = obs[i]
    if not o.oneway and overlaps(x, y, e.w, e.h, o.x, o.y, o.w, o.h) then return false end
  end
  return true
end

-- Moves e along one axis; obstacles already overlapping at the start are
-- ignored so things can always separate. Returns the obstacle hit.
local function moveAxis(w, e, d, axis)
  if d == 0 then return nil end
  local ox, oy = e.x, e.y
  local hit = nil
  if axis == "x" then
    local nx = ox + d
    local obs, n = collect(w, e, math.min(ox, nx), oy, e.w + math.abs(d), e.h)
    local best = nx
    for i = 1, n do
      local o = obs[i]
      if not o.oneway and not overlaps(ox, oy, e.w, e.h, o.x, o.y, o.w, o.h) and overlaps(nx, oy, e.w, e.h, o.x, o.y, o.w, o.h) then
        if d > 0 then
          local lim = o.x - e.w
          if lim < best then best = lim; hit = o end
        else
          local lim = o.x + o.w
          if lim > best then best = lim; hit = o end
        end
      end
    end
    if d > 0 and best < ox then best = ox elseif d < 0 and best > ox then best = ox end
    e.x = best
  else
    local ny = oy + d
    local obs, n = collect(w, e, ox, math.min(oy, ny), e.w, e.h + math.abs(d))
    local best = ny
    for i = 1, n do
      local o = obs[i]
      local ok = true
      if o.oneway then ok = d > 0 and oy + e.h <= o.y + 0.5 end
      if ok and not overlaps(ox, oy, e.w, e.h, o.x, o.y, o.w, o.h) and overlaps(ox, ny, e.w, e.h, o.x, o.y, o.w, o.h) then
        if d > 0 then
          local lim = o.y - e.h
          if lim < best then best = lim; hit = o end
        else
          local lim = o.y + o.h
          if lim > best then best = lim; hit = o end
        end
      end
    end
    if d > 0 and best < oy then best = oy elseif d < 0 and best > oy then best = oy end
    e.y = best
  end
  if hit then
    if hit.ref == "tile" then return "tile" end
    return hit
  end
  return nil
end

-- Crates resting on top of obj.
local function cratesOn(w, obj)
  local out = {}
  for _, c in ipairs(w.crates) do
    if c ~= obj and math.abs((c.y + c.h) - obj.y) < 1.5 and c.x < obj.x + obj.w - 4 and c.x + c.w > obj.x + 4 then
      out[#out + 1] = c
    end
  end
  return out
end

-- Players standing on obj, directly or on top of other riders. With
-- withCrates, crates resting on obj count too (a crate weighs as much as a
-- buddy), and so does anyone standing on those crates.
local function ridersOn(w, obj, withCrates)
  local set, n = {}, 0
  if withCrates then
    for _, c in ipairs(cratesOn(w, obj)) do set[c] = true; n = n + 1 end
  end
  local changed = true
  while changed do
    changed = false
    for _, p in ipairs(w.players) do
      local s = p.supportRef
      if not set[p] and p.inWorld and s and (s == obj or set[s]) then
        set[p] = true; n = n + 1; changed = true
      end
    end
  end
  return n, set
end

-- Players pushing the crate in direction dir, including chains of players.
local function pushersOf(w, c, dir)
  local counted, list, n = {}, { c }, 0
  local changed = true
  while changed do
    changed = false
    for _, p in ipairs(w.players) do
      if not counted[p] and p.inWorld and p.connected and p.inMove == dir then
        for _, f in ipairs(list) do
          local adj
          if dir == 1 then adj = math.abs((p.x + p.w) - f.x) <= 2.5
          else adj = math.abs(p.x - (f.x + f.w)) <= 2.5 end
          if adj and p.y + 4 < f.y + f.h and p.y + p.h - 4 > f.y then
            counted[p] = true; n = n + 1; list[#list + 1] = p; changed = true
            break
          end
        end
      end
    end
  end
  return n
end

---------------------------------------------------------------------------
-- Gameplay
---------------------------------------------------------------------------
local function viewEdges(w)
  return w.scroll.x - VW / 2, w.scroll.x + VW / 2
end

local function findRespawn(w, p)
  local cands = {}
  local vl, vr = -math.huge, math.huge
  if w.scroll then vl, vr = viewEdges(w); vl, vr = vl + 80, vr - 60 end
  for pass = 1, (w.scroll and 2 or 1) do
    for _, q in ipairs(w.players) do
      if q ~= p and q.inWorld and q.connected and (q.onGround or pass == 2) and q.x > vl and q.x < vr then
        cands[#cands + 1] = q
      end
    end
    if #cands > 0 then break end
  end
  for i = #cands, 2, -1 do
    local j = math.random(1, i); cands[i], cands[j] = cands[j], cands[i]
  end
  for _, q in ipairs(cands) do
    for _, up in ipairs({ 50, 90, 140 }) do
      local x, y = q.x, q.y - PH - up
      if y > -200 and isFree(w, p, x, y) then return x, y end
    end
  end
  if w.scroll then
    -- nobody to land on (e.g. everyone else is already home): find safe ground on screen
    local vl0, vr0 = viewEdges(w)
    for cx = math.floor((vl0 + 200) / TS) + 1, math.min(w.W, math.floor(vr0 / TS)) do
      for cy = 2, w.H do
        if isSolidCell(w, cx, cy) then
          if w.g[cy - 1][cx] == "." then
            local x, y = (cx - 1) * TS + 5, (cy - 1) * TS - PH - 2
            if isFree(w, p, x, y) then return x, y end
          end
          break
        end
      end
    end
    return nil
  end
  local def = w.def
  local sx = (def.spawn.x - 1) * TS + 8
  for k = 0, 9 do
    local x, y = sx + k * 38, def.spawn.row * TS - PH - 20
    if isFree(w, p, x, y) then return x, y end
  end
  return sx, -60
end

local function respawn(w, p)
  local x, y = findRespawn(w, p)
  if not x then p.dead = 0.25; return end
  p.x, p.y = x, y
  p.vx, p.vy = 0, 0
  p.inWorld, p.dead, p.supportRef, p.onGround = true, nil, nil, false
  p.waiting = false
  p.sqx, p.sqy = 0.6, 1.4
  burst(w, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 14, 220, 0.5, 5)
end

local function kill(w, p)
  if not p.inWorld then return end
  p.inWorld = false
  p.dead = 0.8
  burst(w, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 22, 380, 0.7, 6, 120)
  Audio.play("die")
  if w.key and w.key.carrier == p then
    w.key.carrier = nil
    w.key.returning = true
  end
end

-- Standing on ice? (only when every tile under your feet is ice)
local function onIce(w, p)
  if not p.onGround or p.supportRef ~= "tile" then return false end
  local cy = math.floor((p.y + p.h + 1) / TS) + 1
  local any = false
  for _, x in ipairs({ p.x + 2, p.x + p.w - 2 }) do
    local c = w.g[cy] and w.g[cy][math.floor(x / TS) + 1]
    if c == "#" then return false elseif c == "~" then any = true end
  end
  return any
end

local function stepPlayer(w, p, dt)
  if not p.inWorld then return end
  local mv, held = p.inMove, p.inJump
  if not p.connected then mv, held = 0, false end
  local target = mv * MOVE_SPEED
  local acc
  p.onIce = onIce(w, p)
  if p.onIce then acc = (mv ~= 0) and ICE_ACC or ICE_FRICTION
  elseif mv ~= 0 then acc = p.onGround and ACC_GROUND or ACC_AIR
  else acc = p.onGround and FRICTION or ACC_AIR * 0.6 end
  p.vx = approach(p.vx, target, acc * dt)
  if mv ~= 0 then p.face = mv end

  if p.onGround then p.coyote = COYOTE else p.coyote = p.coyote - dt end
  p.jumpBuf = p.jumpBuf - dt
  if p.jumpBuf > 0 and p.coyote > 0 then
    p.vy = -JUMP_V
    p.jumpBuf, p.coyote = 0, 0
    p.onGround = false
    p.noCut = false
    p.sqx, p.sqy = 0.7, 1.35
    Audio.play("jump", 0.9 + p.slot * 0.03)
    burst(w, p.x + p.w / 2, p.y + p.h, { 1, 1, 1 }, 5, 90, 0.3, 4)
  end
  local g = GRAV
  if p.vy < 0 and not held and not p.noCut then g = g * 2.4 end
  if p.vy >= 0 then p.noCut = false end
  p.vy = math.min(p.vy + g * dt, FALL_MAX)

  -- springs and buttons are low pads: walking into one steps you up onto it
  if p.onGround and p.vx ~= 0 then
    local nx = p.x + p.vx * dt
    for _, list in ipairs({ w.springs, w.plates }) do
      for _, sp in ipairs(list) do
        if overlaps(nx, p.y, p.w, p.h, sp.x, sp.y, sp.w, sp.h) and p.y + p.h > sp.y and p.y + p.h <= sp.y + sp.h + 0.5
          and isFree(w, p, p.x, sp.y - p.h) then
          p.y = sp.y - p.h
        end
      end
    end
  end

  local carry = 0
  local s = p.supportRef
  if p.onGround and type(s) == "table" and s.dxStep then carry = s.dxStep end
  local ox = p.x
  moveAxis(w, p, p.vx * dt + carry, "x")
  p.dxStep = p.x - ox

  local wasGround = p.onGround
  local fallSpeed = p.vy
  local hit = moveAxis(w, p, p.vy * dt, "y")
  p.onGround = false
  if hit then
    if p.vy > 0 then
      p.onGround = true
      p.supportRef = hit
      p.vy = 0
      if not wasGround and fallSpeed > 350 then
        p.sqx, p.sqy = 1.3, 0.72
        burst(w, p.x + p.w / 2, p.y + p.h, { 1, 1, 1 }, 4, 70, 0.25, 3)
      end
      if hit ~= "tile" and hit.kind == "spring" then
        p.vy = -SPRING_V
        p.onGround = false
        p.noCut = true
        p.coyote = 0
        hit.squash = 1
        p.sqx, p.sqy = 0.6, 1.5
        Audio.play("spring")
      end
    else
      p.vy = 0
    end
  end
  if not p.onGround then p.supportRef = nil end

  -- hazards
  local x1, x2 = math.floor(p.x / TS) + 1, math.floor((p.x + p.w - 0.01) / TS) + 1
  local y1, y2 = math.floor(p.y / TS) + 1, math.floor((p.y + p.h - 0.01) / TS) + 1
  for cy = y1, y2 do
    for cx = x1, x2 do
      if w.g[cy] and w.g[cy][cx] == "^" then
        if overlaps(p.x, p.y, p.w, p.h, (cx - 1) * TS + 7, (cy - 1) * TS + 20, TS - 14, 20) then
          kill(w, p); return
        end
      end
    end
  end
  if p.y > w.ph + 80 then kill(w, p); return end
  -- auto-scroll: the right edge of the screen is a wall, the left edge sweeps you away
  if w.scroll then
    local vl, vr = viewEdges(w)
    if p.x + p.w > vr then p.x = vr - p.w end
    if p.x + p.w < vl + 4 then kill(w, p) end
  end
end

local function worldStep(w, dt)
  w.time = w.time + dt
  for _, p in ipairs(w.players) do p.dxStep = 0 end

  -- lifts
  for _, L in ipairs(w.lifts) do
    local cnt, set = ridersOn(w, L, true)
    L.count = cnt
    if L.stay and L.y <= L.y1 + 0.01 then L.parked = true end -- some lifts stay up once they get there
    local dy = 0
    if L.parked then
    elseif cnt >= L.need and L.y > L.y1 then dy = -math.min(LIFT_SPEED * dt, L.y - L.y1)
    elseif cnt == 0 and L.y < L.y0 then dy = math.min(LIFT_SPEED * dt, L.y0 - L.y) end
    L.moving = dy ~= 0
    if dy ~= 0 then
      L.y = L.y + dy
      for p in pairs(set) do p.y = p.y + dy end
    end
  end

  -- auto-scroll
  local sc = w.scroll
  if sc then
    if sc.countdown > -1 then
      local before = math.ceil(sc.countdown)
      sc.countdown = sc.countdown - dt
      if before > 0 and math.ceil(sc.countdown) ~= before then Audio.play("plate", sc.countdown <= 0 and 1.5 or 1) end
    end
    if sc.countdown <= 0 then
      -- scroll at a steady pace, a little faster if the leader gets near the right edge
      local lead = -math.huge
      for _, p in ipairs(w.players) do if p.inWorld then lead = math.max(lead, p.x + p.w) end end
      local nx = sc.x + sc.speed * dt
      nx = math.max(nx, math.min(lead - VW * 0.22, sc.x + sc.speed * 2.5 * dt))
      sc.x = math.min(nx, w.pw - VW / 2)
    end
  end

  -- moving platforms (one-way, carry their riders)
  for _, m in ipairs(w.movers) do
    local _, set = ridersOn(w, m)
    local len = math.sqrt((m.x1 - m.x0) ^ 2 + (m.y1 - m.y0) ^ 2)
    if m.pause > 0 then
      m.pause = m.pause - dt
    elseif len > 0 then
      m.pos = m.pos + m.dir * m.speed * dt
      if m.pos >= len then m.pos = len; m.dir = -1; m.pause = m.wait
      elseif m.pos <= 0 then m.pos = 0; m.dir = 1; m.pause = m.wait end
    end
    local u = len > 0 and m.pos / len or 0
    local nx, ny = m.x0 + (m.x1 - m.x0) * u, m.y0 + (m.y1 - m.y0) * u
    m.dxStep = nx - m.x
    local dy = ny - m.y
    m.x, m.y = nx, ny
    if dy ~= 0 then for p in pairs(set) do p.y = p.y + dy end end
  end

  -- pressure plates
  for _, pl in ipairs(w.plates) do
    local cnt = ridersOn(w, pl, true)
    pl.count = cnt
    local was = pl.active
    pl.active = pl.latched or cnt >= pl.need
    if pl.active and pl.latch then pl.latched = true end
    if pl.active and not was then Audio.play("plate") end
  end

  -- gates
  for _, gt in ipairs(w.gates) do
    local pressed = false
    for _, id in ipairs(gt.sources) do
      local pl = w.plateById[id]
      if pl and pl.active then pressed = true end
    end
    local want
    if gt.red then want = not pressed -- red gates shut while their button is pressed
    else want = gt.latched or pressed end
    if want and gt.latch then gt.latched = true end
    if want then
      gt.open = math.min(1, gt.open + dt * 2.5)
    else
      local newOpen = math.max(0, gt.open - dt * 2.5)
      local h = gt.fullH * (1 - newOpen)
      local blocked = false
      -- a closing gate nudges players out of the doorway, so nobody can hold
      -- it open by standing in it; crates do hold it open
      for _, p in ipairs(w.players) do
        if p.inWorld and overlaps(gt.x, gt.y0, gt.w, h, p.x, p.y, p.w, p.h) then
          local left = (p.x + p.w / 2) < (gt.x + gt.w / 2)
          local tx = left and (gt.x - p.w) or (gt.x + gt.w)
          local alt = left and (gt.x + gt.w) or (gt.x - p.w)
          if isFree(w, p, tx, p.y) then p.x = tx
          elseif isFree(w, p, alt, p.y) then p.x = alt
          else blocked = true end
        end
      end
      for _, c in ipairs(w.crates) do
        if overlaps(gt.x, gt.y0, gt.w, h, c.x, c.y, c.w, c.h) then blocked = true end
      end
      if not blocked then gt.open = newOpen end
    end
    gt.y = gt.y0
    gt.h = gt.fullH * (1 - gt.open)
  end

  -- crates
  for _, c in ipairs(w.crates) do
    c.dxStep = 0
    local pr, pl = pushersOf(w, c, 1), pushersOf(w, c, -1)
    c.pushers = math.max(pr, pl)
    c.pushDir = (pr >= pl) and 1 or -1
    local dir = 0
    if pr >= c.need then dir = 1 elseif pl >= c.need then dir = -1 end
    local ox = c.x
    if dir ~= 0 then
      moveAxis(w, c, dir * CRATE_SPEED * dt, "x")
      if c.minX and c.x < c.minX then c.x = c.minX end
      if c.maxX and c.x > c.maxX then c.x = c.maxX end
    end
    c.dxStep = c.x - ox
    c.moving = math.abs(c.dxStep) > 0.01
    c.vy = math.min(c.vy + GRAV * dt, FALL_MAX)
    local hit = moveAxis(w, c, c.vy * dt, "y")
    if hit and c.vy > 0 then c.vy = 0 end
    if c.y > w.ph + 200 then c.x, c.y, c.vy = c.sx, c.sy, 0 end
  end

  -- players: lowest first so riders follow their base
  local order = {}
  for _, p in ipairs(w.players) do if p.inWorld then order[#order + 1] = p end end
  table.sort(order, function(a, b) return a.y > b.y end)
  for _, p in ipairs(order) do stepPlayer(w, p, dt) end

  -- respawns
  for _, p in ipairs(w.players) do
    if p.dead then
      p.dead = p.dead - dt
      if p.dead <= 0 and p.connected then respawn(w, p) end
    end
  end
  -- whole team swept away in a scrolling level: start it again
  if w.scroll and not w.wiped then
    local alive, any = false, false
    for _, p in ipairs(w.players) do
      if p.connected then
        any = true
        if p.inWorld or p.home then alive = true end
      end
    end
    if any and not alive then w.wiped = true end
  end

  -- key and door
  local key, door = w.key, w.door
  if key and not key.used then
    if key.carrier then
      local p = key.carrier
      key.x = key.x + ((p.x + p.w / 2) - key.x) * math.min(1, dt * 14)
      key.y = key.y + ((p.y - 24) - key.y) * math.min(1, dt * 14)
    else
      if key.returning then
        key.x = key.x + (key.hx - key.x) * math.min(1, dt * 5)
        key.y = key.y + (key.hy - key.y) * math.min(1, dt * 5)
        if math.abs(key.x - key.hx) + math.abs(key.y - key.hy) < 4 then key.returning = false end
      else
        for _, p in ipairs(w.players) do
          if p.inWorld and p.connected and overlaps(p.x, p.y, p.w, p.h, key.x - 14, key.y - 14, 28, 28) then
            key.carrier = p
            Audio.play("key")
            burst(w, key.x, key.y, { 1, 0.9, 0.3 }, 18, 260, 0.6, 5)
            toast(("P%d has the key!"):format(p.slot), pcol(p))
            break
          end
        end
      end
    end
    if key.carrier and door and not door.open then
      local p = key.carrier
      if overlaps(p.x, p.y, p.w, p.h, door.x, door.y, door.w, door.h) then
        door.open = true
        key.used = true
        key.carrier = nil
        Audio.play("door")
        burst(w, door.x + door.w / 2, door.y + 20, { 1, 0.9, 0.3 }, 30, 300, 0.8, 6)
      end
    end
  end
  if door and door.open then
    for _, p in ipairs(w.players) do
      if p.inWorld and p.connected and overlaps(p.x + 8, p.y, p.w - 16, p.h, door.x, door.y, door.w, door.h) then
        p.inWorld = false
        p.home = true
        Audio.play("home", 0.9 + p.slot * 0.05)
        burst(w, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 12, 160, 0.5, 5)
      end
    end
  end
  for _, s in ipairs(w.springs) do s.squash = math.max(0, s.squash - dt * 4) end
end

local function allHome(w)
  if not w.door then return false end
  local any = false
  for _, p in ipairs(w.players) do
    if p.connected then
      any = true
      if not p.home then return false end
    end
  end
  return any
end

---------------------------------------------------------------------------
-- Scene control
---------------------------------------------------------------------------
local function enterLobby()
  G.state = "lobby"
  G.paused = false
  -- keep connected players, drop ones whose controller left
  for i = 1, MAX_PLAYERS do
    local p = G.slots[i]
    if p and not p.connected then G.slots[i] = nil end
  end
  G.world = makeWorld(Levels.lobby(), {})
  for _, p in ipairs(playersInSlotOrder()) do
    p.x = (G.world.def.spawn.x - 1) * TS + (p.slot - 1) * 38
    p.y = G.world.def.spawn.row * TS - PH
    p.vx, p.vy, p.home, p.dead, p.supportRef = 0, 0, false, nil, nil
    p.inWorld = true
    table.insert(G.world.players, p)
  end
end

local function lobbyAdd(p)
  local w = G.world
  p.x = (w.def.spawn.x - 1) * TS + (p.slot - 1) * 38
  p.y = w.def.spawn.row * TS - PH - 100
  if not isFree(w, p, p.x, p.y) then p.x, p.y = findRespawn(w, p) end
  p.vx, p.vy, p.home, p.dead, p.supportRef = 0, 0, false, nil, nil
  p.inWorld = true
  p.sqx, p.sqy = 0.5, 1.5
  table.insert(w.players, p)
  burst(w, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 16, 240, 0.6, 5)
end

local function lobbyRemove(p)
  local w = G.world
  for i, q in ipairs(w.players) do if q == p then table.remove(w.players, i) break end end
  burst(w, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 16, 240, 0.6, 5)
  G.slots[p.slot] = nil
end

---------------------------------------------------------------------------
-- Saved progress: unlocked levels, the level you were on, and each player
-- slot's character and colour. Stored as progress.txt in the save folder.
---------------------------------------------------------------------------
local Save = { unlocked = 1, last = 1, allclear = 0, chars = {}, colors = {} }
G.saveFile = "progress.txt"

local function loadSave()
  local s = U.decodeSave(love.filesystem.read(G.saveFile), #Levels.list)
  Save.unlocked, Save.last, Save.allclear, Save.chars, Save.colors = s.unlocked, s.last, s.allclear, s.chars, s.colors
end

local function writeSave()
  love.filesystem.write(G.saveFile, U.encodeSave(Save, MAX_PLAYERS))
end

local function rememberLook(p)
  Save.chars[p.slot] = p.char
  Save.colors[p.slot] = p.color
  writeSave()
end

local function startLevel(i)
  G.levelIndex = i
  local n = connectedCount()
  local entry = Levels.list[i]
  local def = entry.build(n)
  G.world = makeWorld(def, playersInSlotOrder())
  G.world.n = n
  G.state = "play"
  G.paused = false
  G.clearTimer = 0
  G.levelTime = 0
  Save.last = i
  writeSave()
end

local function levelCleared(i)
  Save.unlocked, Save.last, Save.allclear = U.afterClear(i, Save.unlocked, Save.allclear, #Levels.list)
  writeSave()
end

local function enterLevelSelect()
  for i = 1, MAX_PLAYERS do
    local p = G.slots[i]
    if p and not p.connected then G.slots[i] = nil end
  end
  if connectedCount() < 2 then
    toast("Need at least 2 players to start (keyboard counts too)", { 1, 0.6, 0.5 })
    return
  end
  if G.state ~= "lobby" then enterLobby() end
  G.state = "levels"
  G.paused = false
  G.cursor = clamp(Save.last, 1, Save.unlocked)
  Audio.play("plate")
end

local LS_COLS = 7 -- cards per row on the level-select screen
local function moveCursor(dx, dy)
  local nl = #Levels.list
  local c = G.cursor + dx + dy * LS_COLS
  if c < 1 or c > nl then return end
  G.cursor = c
  Audio.play("plate", 0.8)
end

local function chooseLevel()
  if G.cursor > Save.unlocked then
    toast(("Level %d is locked. Clear level %d first!"):format(G.cursor, G.cursor - 1), { 1, 0.75, 0.5 })
    return
  end
  G.runTime = 0
  startLevel(G.cursor)
end

local function addPlayer(device)
  -- someone with a dropped controller gets their slot back first
  for i = 1, MAX_PLAYERS do
    local p = G.slots[i]
    if p and not p.connected then
      p.device = device
      p.connected = true
      p.prevJump = true
      toast(("P%d is back!"):format(i), pcol(p))
      Audio.play("join", 1 + (i - 1) * 0.06)
      if G.world and not p.inWorld and not p.home then
        if G.state == "lobby" or G.state == "levels" then lobbyAdd(p) else respawn(G.world, p) end
      end
      return p
    end
  end
  if G.state ~= "lobby" then
    toast("New players can join from the lobby")
    return nil
  end
  local s = freeSlot()
  if not s then toast("All 8 player slots are full"); return nil end
  local p = newPlayer(s, device)
  if Save.chars[s] then p.char = clamp(Save.chars[s], 1, #CHARACTERS) end
  if Save.colors[s] then p.color = clamp(Save.colors[s], 1, #PALETTE) end
  G.slots[s] = p
  if colorTaken(p.color, p) then cycleColor(p, 1) end
  lobbyAdd(p)
  Audio.play("join", 1 + (s - 1) * 0.06)
  return p
end

local function changeLook(p, what, dir)
  if not p then return end
  if what == "char" then cycleChar(p, dir) else cycleColor(p, dir) end
  p.sqx, p.sqy = 1.4, 0.7
  burst(G.world, p.x + p.w / 2, p.y + p.h / 2, pcol(p), 10, 160, 0.4, 4)
  Audio.play("join", 1.2)
  rememberLook(p)
end

---------------------------------------------------------------------------
-- LÖVE callbacks: setup and input events
---------------------------------------------------------------------------
local runSelftest -- defined at the bottom

function love.load(args)
  love.graphics.setDefaultFilter("linear", "linear")
  fonts.tiny = love.graphics.newFont(13)
  fonts.small = love.graphics.newFont(16)
  fonts.med = love.graphics.newFont(22)
  fonts.big = love.graphics.newFont(34)
  fonts.huge = love.graphics.newFont(64)
  fonts.title = love.graphics.newFont(84)
  love.keyboard.setKeyRepeat(false)
  Audio.load()
  for _, a in ipairs(args or {}) do if a == "--selftest" then G.selftest = true end end
  if G.selftest then G.saveFile = "selftest_progress.txt"; love.filesystem.remove(G.saveFile) end
  loadSave()
  enterLobby()
  if G.selftest then
    Audio.muted = true
    runSelftest()
  else
    Audio.startMusic()
  end
end

function love.joystickadded(j)
  G.connects = G.connects + 1
  if G.selftest then return end
  toast("Controller connected: " .. j:getName(), { 0.6, 1, 0.6 })
end

function love.joystickremoved(j)
  local p = slotForJoystick(j)
  if p then
    p.connected = false
    p.device = { kind = "none" }
    G.disconnects = G.disconnects + 1
    Audio.play("disc")
    toast(("P%d's controller disconnected! Press A on any free controller to take over P%d."):format(p.slot, p.slot), { 1, 0.55, 0.5 })
  else
    toast("A controller disconnected: " .. j:getName(), { 1, 0.75, 0.5 })
  end
end

local function togglePause()
  if G.state == "play" or G.state == "clear" then
    G.paused = not G.paused
  end
end

local function pauseAction(a)
  if a == "resume" then G.paused = false
  elseif a == "restart" then startLevel(G.levelIndex)
  elseif a == "skip" then
    -- skipping counts as a clear so the next level unlocks
    levelCleared(G.levelIndex)
    if G.levelIndex < #Levels.list then startLevel(G.levelIndex + 1) else enterLobby(); G.state = "finale" end
  elseif a == "levels" then enterLobby(); enterLevelSelect() end
end

-- Extended controller mode asks SDL to read Xbox controllers directly
-- (HIDAPI). It is applied in conf.lua, so the game restarts to switch.
function toggleExtendedMode()
  if love.filesystem.getInfo("extended_controllers.txt") then
    love.filesystem.remove("extended_controllers.txt")
  else
    love.filesystem.write("extended_controllers.txt", "on")
  end
  love.event.quit("restart")
end

local function padButton(j, button)
  local p = slotForJoystick(j)
  if button == "back" then
    local m = Audio.toggleMute()
    toast(m and "Sound off" or "Sound on")
    return
  end
  if G.paused then
    if button == "a" or button == "start" then pauseAction("resume")
    elseif button == "x" then pauseAction("restart")
    elseif button == "y" then pauseAction("skip")
    elseif button == "b" then pauseAction("levels") end
    return
  end
  if G.state == "lobby" then
    if button == "a" and not p then addPlayer({ kind = "pad", joy = j })
    elseif button == "b" and p then Audio.play("leave"); lobbyRemove(p)
    elseif button == "x" or button == "rightshoulder" then changeLook(p, "char", 1)
    elseif button == "leftshoulder" then changeLook(p, "char", -1)
    elseif button == "y" then changeLook(p, "color", 1)
    elseif button == "start" then
      if not p then addPlayer({ kind = "pad", joy = j }) end
      enterLevelSelect()
    elseif button == "rightstick" then toggleExtendedMode() end
  elseif G.state == "levels" then
    if button == "dpleft" then moveCursor(-1, 0)
    elseif button == "dpright" then moveCursor(1, 0)
    elseif button == "dpup" then moveCursor(0, -1)
    elseif button == "dpdown" then moveCursor(0, 1)
    elseif button == "a" or button == "start" then chooseLevel()
    elseif button == "b" then G.state = "lobby" end
  elseif G.state == "play" or G.state == "clear" then
    if button == "start" then togglePause()
    elseif button == "a" and not p then addPlayer({ kind = "pad", joy = j }) end
  elseif G.state == "finale" then
    if button == "a" or button == "start" then enterLobby() end
  end
end

function love.gamepadpressed(j, button)
  padButton(j, button)
end

function love.joystickpressed(j, button)
  if j:isGamepad() then return end
  -- non-gamepad joysticks: button 1 acts as A, button 8 as start
  if button == 1 then padButton(j, "a") elseif button == 2 then padButton(j, "b")
  elseif button == 8 then padButton(j, "start") end
end

function love.keypressed(key)
  if key == "f11" or (key == "return" and love.keyboard.isDown("lalt", "ralt")) then
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
    return
  end
  if key == "m" then
    local m = Audio.toggleMute()
    toast(m and "Sound off" or "Sound on")
    return
  end
  if G.paused then
    if key == "return" or key == "escape" then pauseAction("resume")
    elseif key == "r" then pauseAction("restart")
    elseif key == "n" then pauseAction("skip")
    elseif key == "backspace" then pauseAction("levels") end
    return
  end
  if G.state == "lobby" then
    local k1, k2 = slotForKb(1), slotForKb(2)
    if (key == "w" or key == "space") and not k1 then addPlayer({ kind = "kb", set = 1 })
    elseif key == "up" and not k2 then addPlayer({ kind = "kb", set = 2 })
    elseif key == "s" and k1 then Audio.play("leave"); lobbyRemove(k1)
    elseif key == "down" and k2 then Audio.play("leave"); lobbyRemove(k2)
    elseif key == "z" then changeLook(k1, "char", 1)
    elseif key == "x" then changeLook(k1, "color", 1)
    elseif key == "," then changeLook(k2, "char", 1)
    elseif key == "." then changeLook(k2, "color", 1)
    elseif key == "return" then enterLevelSelect()
    elseif key == "h" then toggleExtendedMode()
    elseif key == "escape" then love.event.quit() end
  elseif G.state == "levels" then
    if key == "left" or key == "a" then moveCursor(-1, 0)
    elseif key == "right" or key == "d" then moveCursor(1, 0)
    elseif key == "up" or key == "w" then moveCursor(0, -1)
    elseif key == "down" or key == "s" then moveCursor(0, 1)
    elseif key == "return" or key == "space" then chooseLevel()
    elseif key == "escape" or key == "backspace" then G.state = "lobby" end
  elseif G.state == "play" or G.state == "clear" then
    if key == "escape" then togglePause() end
  elseif G.state == "finale" then
    if key == "return" or key == "escape" or key == "space" then enterLobby() end
  end
end

-- Analog sticks also move the level-select cursor (one step per push).
local function pollStickMenus()
  if G.state ~= "levels" then return end
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isConnected() and j:isGamepad() then
      local ax, ay = j:getGamepadAxis("leftx"), j:getGamepadAxis("lefty")
      local dir = nil
      if ax > 0.6 then dir = "r" elseif ax < -0.6 then dir = "l"
      elseif ay > 0.6 then dir = "d" elseif ay < -0.6 then dir = "u" end
      G.stickLatch = G.stickLatch or {}
      local id = j:getID()
      if dir ~= G.stickLatch[id] then
        G.stickLatch[id] = dir
        if dir == "r" then moveCursor(1, 0) elseif dir == "l" then moveCursor(-1, 0)
        elseif dir == "d" then moveCursor(0, 1) elseif dir == "u" then moveCursor(0, -1) end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------
local function readAllInputs(w)
  for _, p in ipairs(w.players) do
    local mv, jump = readInput(p)
    p.inMove, p.inJump = mv, jump
    if jump and not p.prevJump then p.jumpBuf = JUMPBUF end
    p.prevJump = jump
  end
end

local function updateCamera(w, dt, instant)
  if w.scroll then
    w.cam.x, w.cam.y, w.cam.z = w.scroll.x, w.ph / 2, 1
    return
  end
  local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
  local any = false
  for _, p in ipairs(w.players) do
    if p.inWorld then
      any = true
      minx = math.min(minx, p.x); maxx = math.max(maxx, p.x + p.w)
      miny = math.min(miny, p.y); maxy = math.max(maxy, p.y + p.h)
    end
  end
  if not any then
    local d = w.door or { x = w.pw / 2, y = w.ph / 2, w = 0, h = 0 }
    minx, maxx, miny, maxy = d.x, d.x + d.w, d.y, d.y + d.h
  end
  local bw = (maxx - minx) + 420
  local bh = (maxy - miny) + 360
  local zfit = math.min(VW / w.pw, VH / w.ph, 1)
  local z = math.min(VW / bw, VH / bh, 1)
  z = math.max(z, zfit)
  local vw, vh = VW / z, VH / z
  local cx, cy = (minx + maxx) / 2, (miny + maxy) / 2 - 40
  if vw >= w.pw then cx = w.pw / 2 else cx = clamp(cx, vw / 2, w.pw - vw / 2) end
  if vh >= w.ph then cy = w.ph + math.min(30, vh - w.ph) - vh / 2 else cy = clamp(cy, vh / 2, w.ph - vh / 2) end
  local c = w.cam
  if instant then c.x, c.y, c.z = cx, cy, z return end
  local k = math.min(1, dt * 4)
  c.z = c.z + (z - c.z) * math.min(1, dt * 2.5)
  c.x = c.x + (cx - c.x) * k
  c.y = c.y + (cy - c.y) * k
end

local function updateParticles(w, dt)
  local ps = w.particles
  for i = #ps, 1, -1 do
    local q = ps[i]
    q.life = q.life - dt
    if q.life <= 0 then table.remove(ps, i)
    else
      q.vy = q.vy + q.g * dt
      q.x = q.x + q.vx * dt
      q.y = q.y + q.vy * dt
    end
  end
end

local function simulate(w, dt)
  readAllInputs(w)
  G.acc = G.acc + dt
  local steps = 0
  while G.acc >= STEP and steps < 12 do
    worldStep(w, STEP)
    G.acc = G.acc - STEP
    steps = steps + 1
  end
  if steps >= 12 then G.acc = 0 end
  for _, p in ipairs(w.players) do
    p.sqx = p.sqx + (1 - p.sqx) * math.min(1, dt * 10)
    p.sqy = p.sqy + (1 - p.sqy) * math.min(1, dt * 10)
    if p.onGround and p.vx ~= 0 then p.walkT = p.walkT + dt * math.abs(p.vx) / 25 end
    p.blink = p.blink - dt
    if p.blink < -0.12 then p.blink = 2 + math.random() * 3 end
  end
  updateParticles(w, dt)
end

function love.update(dt)
  dt = math.min(dt, 1 / 20)
  G.time = G.time + dt
  for i = #G.toasts, 1, -1 do
    local t = G.toasts[i]
    t.t = t.t - dt
    if t.t <= 0 then table.remove(G.toasts, i) end
  end
  local w = G.world
  if not w then return end
  if G.paused then return end
  pollStickMenus()
  if G.state == "levels" then
    updateParticles(w, dt)
    return
  end
  simulate(w, dt)
  if G.state == "play" and w.wiped then
    toast("Oops, the whole team got left behind! Try again.", { 1, 0.8, 0.5 })
    Audio.play("die", 0.7)
    startLevel(G.levelIndex)
    return
  end
  if G.state == "play" then
    G.levelTime = (G.levelTime or 0) + dt
    G.runTime = G.runTime + dt
    if allHome(w) then
      G.state = "clear"
      G.clearTimer = 3.2
      levelCleared(G.levelIndex)
      Audio.play("clear")
      confetti(w, w.door.x + 30, w.door.y, 120)
    end
  elseif G.state == "clear" then
    G.clearTimer = G.clearTimer - dt
    if G.clearTimer <= 0 then
      if G.levelIndex < #Levels.list then startLevel(G.levelIndex + 1)
      else
        G.state = "finale"
        enterLobby()
        G.state = "finale"
      end
    end
  elseif G.state == "finale" then
    if math.random() < dt * 4 then
      local cx = math.random() * VW
      for _ = 1, 25 do
        table.insert(w.particles, { x = cx + (math.random() - 0.5) * 300, y = -20 - math.random() * 60,
          vx = (math.random() - 0.5) * 120, vy = 60 + math.random() * 120, life = 6, max = 6,
          color = COLORS[math.random(1, 8)], size = 5 + math.random() * 4, g = 40, spin = math.random() * 6 })
      end
    end
  end
  if G.state ~= "lobby" and G.state ~= "finale" then updateCamera(w, dt) else updateCamera(w, dt, true) end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function rrect(mode, x, y, w, h, r) love.graphics.rectangle(mode, x, y, w, h, r, r) end

local function shadowText(text, font, x, y, color, align, width)
  love.graphics.setFont(font)
  love.graphics.setColor(0, 0, 0, 0.45)
  if align then love.graphics.printf(text, x + 2, y + 3, width, align) else love.graphics.print(text, x + 2, y + 3) end
  setc(color or { 1, 1, 1 })
  if align then love.graphics.printf(text, x, y, width, align) else love.graphics.print(text, x, y) end
end

local function drawBackground(w)
  local th = w.theme
  local steps = 24
  for i = 0, steps - 1 do
    local u = i / (steps - 1)
    love.graphics.setColor(th.top[1] + (th.bot[1] - th.top[1]) * u, th.top[2] + (th.bot[2] - th.top[2]) * u,
      th.top[3] + (th.bot[3] - th.top[3]) * u)
    love.graphics.rectangle("fill", 0, i * VH / steps, VW, VH / steps + 1)
  end
  local cx = w.cam.x
  -- clouds
  love.graphics.setColor(1, 1, 1, 0.55)
  for i = 0, 7 do
    local x = (i * 310 - cx * 0.15 + G.time * 8) % (VW + 300) - 150
    local y = 60 + (i * 97) % 220
    love.graphics.ellipse("fill", x, y, 70, 22)
    love.graphics.ellipse("fill", x + 40, y - 12, 45, 22)
    love.graphics.ellipse("fill", x - 35, y - 6, 40, 18)
  end
  -- distant hills
  local hc = th.hill
  for layer = 1, 2 do
    local par = layer == 1 and 0.2 or 0.4
    local base = layer == 1 and 470 or 540
    local amp = layer == 1 and 70 or 50
    love.graphics.setColor(hc[1] * (layer == 1 and 1.05 or 0.9), hc[2] * (layer == 1 and 1.05 or 0.9), hc[3] * (layer == 1 and 1.05 or 0.9), 1)
    for x = 0, VW, 8 do
      local wx = x + cx * par
      local h = math.sin(wx * 0.004 + layer) * amp + math.sin(wx * 0.011) * amp * 0.4
      love.graphics.rectangle("fill", x, base - h, 8, VH)
    end
  end
end

local function drawTiles(w, vx1, vy1, vx2, vy2)
  local th = w.theme
  local x1, x2 = math.floor(vx1 / TS), math.floor(vx2 / TS) + 2
  local y1, y2 = math.max(1, math.floor(vy1 / TS)), math.min(w.H, math.floor(vy2 / TS) + 2)
  for cy = y1, y2 do
    for cx = x1, x2 do
      local solid = isSolidCell(w, cx, cy)
      local px, py = (cx - 1) * TS, (cy - 1) * TS
      local isIce = solid and cy >= 1 and cy <= w.H and cx >= 1 and cx <= w.W and w.g[cy][cx] == "~"
      if isIce then
        love.graphics.setColor(0.70, 0.88, 0.98)
        love.graphics.rectangle("fill", px, py, TS, TS)
        love.graphics.setColor(0.86, 0.96, 1.00)
        love.graphics.polygon("fill", px + 6, py + TS - 6, px + 16, py + 8, px + 22, py + 8, px + 12, py + TS - 6)
        love.graphics.setColor(0.55, 0.75, 0.90)
        love.graphics.rectangle("line", px + 0.5, py + 0.5, TS - 1, TS - 1)
        if not (cy > 1 and isSolidCell(w, cx, cy - 1)) then
          love.graphics.setColor(1, 1, 1, 0.9)
          love.graphics.rectangle("fill", px, py, TS, 4)
        end
      elseif solid then
        local outside = cx < 1 or cx > w.W
        local checker = ((cx + cy) % 2 == 0) and 1 or 0.93
        local dc = shade(th.dirt, checker * (outside and 0.8 or 1))
        setc(dc)
        love.graphics.rectangle("fill", px, py, TS, TS)
        local above = cy > 1 and isSolidCell(w, cx, cy - 1)
        if not above and not outside then
          setc(th.grass)
          love.graphics.rectangle("fill", px, py, TS, 10)
          setc(lighten(th.grass, 0.3))
          love.graphics.rectangle("fill", px, py, TS, 3)
          setc(shade(th.grass, 0.8))
          for k = 0, 3 do love.graphics.rectangle("fill", px + 4 + k * 10, py + 10, 4, 4) end
        end
        setc(shade(th.dirt, 0.8))
        love.graphics.rectangle("fill", px + 8, py + 22, 4, 4)
        love.graphics.rectangle("fill", px + 26, py + 30, 5, 3)
      elseif cy >= 1 and cy <= w.H and cx >= 1 and cx <= w.W and w.g[cy][cx] == "^" then
        love.graphics.setColor(0.78, 0.80, 0.86)
        for k = 0, 2 do
          local sx = px + 2 + k * 12
          love.graphics.polygon("fill", sx, py + TS, sx + 6, py + 18, sx + 12, py + TS)
        end
        love.graphics.setColor(0.5, 0.52, 0.6)
        for k = 0, 2 do
          local sx = px + 2 + k * 12
          love.graphics.polygon("line", sx, py + TS, sx + 6, py + 18, sx + 12, py + TS)
        end
      end
    end
  end
  -- abyss below the level
  love.graphics.setColor(0.08, 0.06, 0.12, 1)
  love.graphics.rectangle("fill", vx1 - 50, w.ph, vx2 - vx1 + 100, 2000)
end

-- Draws one of the cute characters. cx, by = bottom centre; w, h = body size
-- (30x34 in game, bigger in the lobby). o: face, blink, walk, jump, alpha.
local function drawCritter(ch, c, cx, by, w, h, o)
  local lg = love.graphics
  local k = w / 30
  local a = o.alpha or 1
  local face = o.face or 1
  local id = CHARACTERS[ch] and CHARACTERS[ch].id or "mochi"
  local dark, light = shade(c, 0.55), lighten(c, 0.45)
  local x, y = cx - w / 2, by - h
  local step = o.walk or 0
  lg.setLineWidth(2 * k)

  -- things behind the head
  if id == "bunny" then
    for s = -1, 1, 2 do
      local ex = cx + s * 7 * k
      setc(c, a); lg.ellipse("fill", ex, y - 6 * k, 4.5 * k, 11 * k)
      setc(dark, a); lg.ellipse("line", ex, y - 6 * k, 4.5 * k, 11 * k)
      lg.setColor(1, 0.72, 0.8, a); lg.ellipse("fill", ex, y - 5 * k, 2.2 * k, 7.5 * k)
    end
  elseif id == "kitty" then
    for s = -1, 1, 2 do
      local ex = cx + s * 8 * k
      local pts = { ex - 6 * k * s, y + 6 * k, ex + 1 * k * s, y - 7 * k, ex + 6 * k * s, y + 6 * k }
      setc(c, a); lg.polygon("fill", pts)
      setc(dark, a); lg.polygon("line", pts)
      lg.setColor(1, 0.72, 0.8, a)
      lg.polygon("fill", ex - 3 * k * s, y + 5 * k, ex + 1 * k * s, y - 2 * k, ex + 3.5 * k * s, y + 5 * k)
    end
  elseif id == "bear" then
    for s = -1, 1, 2 do
      local ex = cx + s * 10 * k
      setc(c, a); lg.circle("fill", ex, y + 2 * k, 5.5 * k)
      setc(dark, a); lg.circle("line", ex, y + 2 * k, 5.5 * k)
      setc(light, a); lg.circle("fill", ex, y + 2 * k, 2.8 * k)
    end
  elseif id == "frog" then
    for s = -1, 1, 2 do
      local ex = cx + s * 7.5 * k
      setc(c, a); lg.circle("fill", ex, y + 2 * k, 7 * k)
      setc(dark, a); lg.circle("line", ex, y + 2 * k, 7 * k)
    end
  elseif id == "chick" then
    setc(c, a)
    lg.ellipse("fill", cx - 2 * k, y - 2 * k, 2.2 * k, 5 * k)
    lg.ellipse("fill", cx + 2.5 * k, y - 1 * k, 2 * k, 4.2 * k)
  elseif id == "sprout" then
    lg.setColor(0.35, 0.7, 0.3, a)
    lg.rectangle("fill", cx - 1 * k, y - 7 * k, 2 * k, 9 * k)
    lg.setColor(0.45, 0.85, 0.4, a)
    lg.ellipse("fill", cx + 5 * k, y - 8 * k, 6 * k, 3.2 * k)
    lg.ellipse("fill", cx - 4.5 * k, y - 6 * k, 4.5 * k, 2.6 * k)
  end

  -- feet
  setc(dark, a)
  lg.ellipse("fill", cx - 7 * k + step, by - 1.5 * k, 6 * k, 3.5 * k)
  lg.ellipse("fill", cx + 7 * k - step, by - 1.5 * k, 6 * k, 3.5 * k)

  -- body: a soft round blob
  local r = math.min(w, h) * 0.48
  if id == "sheep" then
    -- fluffy wool all around the edge
    lg.setColor(1, 1, 1, a)
    for i = 0, 11 do
      local ang = i / 12 * math.pi * 2
      lg.circle("fill", cx + math.cos(ang) * w * 0.43, by - h / 2 - 1 * k + math.sin(ang) * h * 0.42, 6 * k)
    end
    lg.setColor(0.8, 0.8, 0.85, a)
    for i = 0, 11 do
      local ang = i / 12 * math.pi * 2
      lg.circle("line", cx + math.cos(ang) * w * 0.43, by - h / 2 - 1 * k + math.sin(ang) * h * 0.42, 6 * k)
    end
    lg.setColor(1, 1, 1, a)
    lg.ellipse("fill", cx, by - h / 2 - 1 * k, w * 0.45, h * 0.44)
    setc(c, a)
    lg.ellipse("fill", cx + face * 1 * k, by - h * 0.44, w * 0.33, h * 0.3)
  else
    setc(c, a)
    rrect("fill", x, y, w, h - 2 * k, r)
    setc(dark, a)
    rrect("line", x, y, w, h - 2 * k, r)
    -- belly
    if id == "bear" or id == "chick" or id == "bunny" or id == "frog" then
      setc(light, a)
      lg.ellipse("fill", cx, by - h * 0.25, w * 0.28, h * 0.2)
    end
    -- shine
    lg.setColor(1, 1, 1, 0.45 * a)
    lg.ellipse("fill", x + w * 0.27, y + h * 0.17, w * 0.13, h * 0.07)
  end

  -- face
  local ey = y + h * (id == "frog" and 0.12 or 0.42)
  local ex = cx + face * 1.5 * k
  local gap = (id == "frog") and 7.5 * k or 6.5 * k
  if o.blink then
    lg.setColor(0.15, 0.1, 0.12, a)
    lg.setLineWidth(1.6 * k)
    for s = -1, 1, 2 do lg.arc("line", "open", ex + s * gap, ey, 3 * k, 0.15, math.pi - 0.15) end
  else
    for s = -1, 1, 2 do
      local px = ex + s * gap
      lg.setColor(0.12, 0.09, 0.12, a)
      lg.ellipse("fill", px, ey, 3.6 * k, 4.4 * k)
      lg.setColor(1, 1, 1, a)
      lg.circle("fill", px - 1.2 * k, ey - 1.6 * k, 1.5 * k)
      lg.circle("fill", px + 1.4 * k, ey + 1.6 * k, 0.7 * k)
    end
  end
  -- blush
  lg.setColor(1, 0.45, 0.55, 0.55 * a)
  local bly = ey + 5 * k
  lg.ellipse("fill", ex - gap - 2.5 * k, bly, 3.2 * k, 1.9 * k)
  lg.ellipse("fill", ex + gap + 2.5 * k, bly, 3.2 * k, 1.9 * k)
  -- mouth / beak / snout
  local my = ey + 5.5 * k
  lg.setLineWidth(1.5 * k)
  if id == "chick" then
    lg.setColor(1, 0.6, 0.2, a)
    lg.polygon("fill", ex - 2.5 * k, my - 1.5 * k, ex + 2.5 * k, my - 1.5 * k, ex, my + 2 * k)
  elseif id == "bear" then
    setc(light, a); lg.ellipse("fill", ex, my, 4.5 * k, 3.2 * k)
    lg.setColor(0.2, 0.12, 0.1, a); lg.ellipse("fill", ex, my - 1 * k, 1.6 * k, 1.1 * k)
  elseif o.jump then
    lg.setColor(0.45, 0.15, 0.2, a); lg.ellipse("fill", ex, my, 2 * k, 2.4 * k)
  elseif id == "kitty" then
    lg.setColor(0.25, 0.12, 0.15, a)
    lg.arc("line", "open", ex - 1.5 * k, my - 1 * k, 1.6 * k, 0.2, math.pi - 0.2)
    lg.arc("line", "open", ex + 1.5 * k, my - 1 * k, 1.6 * k, 0.2, math.pi - 0.2)
  elseif id == "frog" then
    lg.setColor(0.25, 0.12, 0.15, a)
    lg.arc("line", "open", ex, my + 1 * k, 6 * k, 0.35, math.pi - 0.35)
  else
    lg.setColor(0.25, 0.12, 0.15, a)
    lg.arc("line", "open", ex, my - 1 * k, 2.2 * k, 0.3, math.pi - 0.3)
  end
  if id == "kitty" then
    lg.setColor(0.25, 0.12, 0.15, 0.7 * a)
    lg.setLineWidth(1 * k)
    for s = -1, 1, 2 do
      lg.line(cx + s * 9 * k, my - 1 * k, cx + s * 16 * k, my - 3 * k)
      lg.line(cx + s * 9 * k, my + 1 * k, cx + s * 16 * k, my + 2 * k)
    end
  end
  if id == "mochi" then
    -- a little bow
    lg.setColor(1, 0.4, 0.55, a)
    local bx, byy = cx + 7 * k, y + 2 * k
    lg.polygon("fill", bx, byy, bx - 6 * k, byy - 4 * k, bx - 6 * k, byy + 4 * k)
    lg.polygon("fill", bx, byy, bx + 6 * k, byy - 4 * k, bx + 6 * k, byy + 4 * k)
    lg.setColor(1, 0.75, 0.82, a); lg.circle("fill", bx, byy, 2 * k)
  end
  lg.setLineWidth(2)
end

local function drawPlayer(p, ghost)
  local c = pcol(p)
  local cx, by = p.x + p.w / 2, p.y + p.h
  local dw, dh = p.w * p.sqx, p.h * p.sqy
  local y = by - dh
  local a = ghost and 0.5 or 1
  local bob = 0
  if p.onGround and p.vx == 0 then bob = math.sin(G.time * 3 + p.slot) * 0.6 end
  drawCritter(p.char or 1, c, cx, by, dw, dh + bob, {
    face = p.face, blink = (p.blink <= 0) or not p.connected, alpha = a, jump = p.vy < -150,
    walk = (p.onGround and p.vx ~= 0) and math.sin(p.walkT) * 3 or 0,
  })
  -- number tag above the head, in the player's colour
  local tag = "P" .. p.slot
  love.graphics.setFont(fonts.tiny)
  local tw = fonts.tiny:getWidth(tag) + 8
  local ty = y - 22
  if CHARACTERS[p.char] and (CHARACTERS[p.char].id == "bunny" or CHARACTERS[p.char].id == "sprout") then ty = ty - 10 end
  setc(shade(c, 0.6), 0.9 * a)
  rrect("fill", cx - tw / 2, ty, tw, 16, 5)
  love.graphics.setColor(1, 1, 1, a)
  love.graphics.print(tag, cx - tw / 2 + 4, ty + 1)
  if not p.connected then
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.setFont(fonts.small)
    love.graphics.print("?", cx - 4, ty - 20 + math.sin(G.time * 4) * 3)
  end
end

local function drawKey(x, y, t)
  local bob = math.sin(t * 3) * 3
  y = y + bob
  love.graphics.setColor(1, 0.95, 0.5, 0.25 + 0.15 * math.sin(t * 5))
  love.graphics.circle("fill", x, y, 22)
  love.graphics.setColor(0.98, 0.78, 0.15)
  love.graphics.setLineWidth(4)
  love.graphics.circle("line", x - 6, y, 7)
  love.graphics.rectangle("fill", x, y - 2, 16, 5)
  love.graphics.rectangle("fill", x + 10, y + 2, 3, 6)
  love.graphics.rectangle("fill", x + 4, y + 2, 3, 5)
  love.graphics.setColor(1, 1, 0.8)
  love.graphics.circle("fill", x - 9, y - 3, 1.5)
end

local function drawWorldObjects(w)
  local th = w.theme
  -- signs
  for _, s in ipairs(w.def.signs or {}) do
    local px, py = (s.x - 0.5) * TS, s.row * TS
    love.graphics.setColor(0.45, 0.3, 0.18)
    love.graphics.rectangle("fill", px - 3, py - 46, 6, 46)
    love.graphics.setFont(fonts.small)
    local tw = math.min(fonts.small:getWidth(s.text), 300) + 20
    local _, lines = fonts.small:getWrap(s.text, tw - 20)
    local bh = #lines * fonts.small:getHeight() + 12
    love.graphics.setColor(0.98, 0.94, 0.82)
    rrect("fill", px - tw / 2, py - 46 - bh, tw, bh, 6)
    love.graphics.setColor(0.55, 0.38, 0.22)
    love.graphics.setLineWidth(2)
    rrect("line", px - tw / 2, py - 46 - bh, tw, bh, 6)
    love.graphics.setColor(0.25, 0.18, 0.12)
    love.graphics.printf(s.text, px - tw / 2 + 10, py - 46 - bh + 6, tw - 20, "center")
  end
  -- door
  local d = w.door
  if d then
    love.graphics.setColor(0.42, 0.27, 0.15)
    rrect("fill", d.x - 6, d.y - 8, d.w + 12, d.h + 8, 14)
    if d.open then
      love.graphics.setColor(0.08, 0.06, 0.1)
      rrect("fill", d.x, d.y, d.w, d.h, 10)
      love.graphics.setColor(1, 0.9, 0.5, 0.3 + 0.1 * math.sin(G.time * 4))
      rrect("fill", d.x, d.y, d.w, d.h, 10)
      -- faces of players already home
      local k = 0
      for _, p in ipairs(w.players) do
        if p.home then
          local hx = d.x + 10 + (k % 3) * 18
          local hy = d.y + 18 + math.floor(k / 3) * 18
          setc(pcol(p))
          love.graphics.circle("fill", hx, hy, 7)
          love.graphics.setColor(1, 1, 1)
          love.graphics.circle("fill", hx - 2, hy - 1, 2)
          love.graphics.circle("fill", hx + 3, hy - 1, 2)
          k = k + 1
        end
      end
    else
      love.graphics.setColor(0.72, 0.48, 0.26)
      rrect("fill", d.x, d.y, d.w, d.h, 10)
      love.graphics.setColor(0.6, 0.38, 0.2)
      love.graphics.rectangle("fill", d.x + 8, d.y + 10, d.w - 16, 3)
      love.graphics.rectangle("fill", d.x + 8, d.y + 40, d.w - 16, 3)
      -- padlock
      love.graphics.setColor(0.95, 0.78, 0.2)
      love.graphics.setLineWidth(3)
      love.graphics.arc("line", "open", d.x + d.w / 2, d.y + 44, 7, math.pi, math.pi * 2)
      rrect("fill", d.x + d.w / 2 - 10, d.y + 44, 20, 16, 3)
      love.graphics.setColor(0.4, 0.3, 0.1)
      love.graphics.circle("fill", d.x + d.w / 2, d.y + 51, 2.5)
    end
  end
  -- plates
  for _, pl in ipairs(w.plates) do
    local col = pl.active and { 0.35, 0.9, 0.45 } or { 0.95, 0.45, 0.35 }
    love.graphics.setColor(0.3, 0.3, 0.35)
    rrect("fill", pl.x - 4, pl.y + 4, pl.w + 8, pl.h - 2, 3)
    setc(col)
    rrect("fill", pl.x, pl.y, pl.w, pl.h - 2, 3)
    local label
    if pl.latched then label = "OPEN" else label = pl.count .. "/" .. pl.need end
    love.graphics.setFont(fonts.med)
    local tw = fonts.med:getWidth(label) + 14
    setc(shade(col, 0.6), 0.85)
    rrect("fill", pl.x + pl.w / 2 - tw / 2, pl.y - 74, tw, 28, 8)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf(label, pl.x + pl.w / 2 - tw / 2, pl.y - 71, tw, "center")
    if #w.plates > 1 or #w.gates > 1 then drawLamp(pl.x + pl.w / 2 - tw / 2 - 10, pl.y - 60, pl.wire) end
  end
  -- gates
  for _, gt in ipairs(w.gates) do
    if gt.h > 0.5 then
      if gt.red then love.graphics.setColor(0.55, 0.16, 0.2) else love.graphics.setColor(0.35, 0.38, 0.45) end
      love.graphics.rectangle("fill", gt.x, gt.y, gt.w, gt.h)
      if gt.red then love.graphics.setColor(0.9, 0.35, 0.38) else love.graphics.setColor(0.6, 0.64, 0.72) end
      for k = 0, 2 do love.graphics.rectangle("fill", gt.x + 4 + k * 10, gt.y, 4, gt.h) end
      if gt.red then love.graphics.setColor(1, 0.92, 0.92) else love.graphics.setColor(0.95, 0.75, 0.2) end
      for yy = gt.y + gt.h - 12, gt.y, -24 do love.graphics.rectangle("fill", gt.x, yy, gt.w, 4) end
    end
    if gt.red then -- a red frame round the doorway, so it reads as red even when open
      love.graphics.setColor(0.9, 0.25, 0.3, 0.8)
      love.graphics.setLineWidth(3)
      love.graphics.rectangle("line", gt.x - 4, gt.y0, gt.w + 8, gt.fullH)
    end
    if #w.plates > 1 or #w.gates > 1 then
      local k = #gt.sources
      for i, id in ipairs(gt.sources) do
        local pl = w.plateById[id]
        if pl then drawLamp(gt.x + gt.w / 2 + (i - (k + 1) / 2) * 18, gt.y0 - 14, pl.wire) end
      end
    end
  end
  -- lifts
  for _, L in ipairs(w.lifts) do
    -- guide rails
    love.graphics.setColor(0.3, 0.3, 0.36, 0.6)
    love.graphics.rectangle("fill", L.x + 6, L.y1, 4, L.y0 - L.y1 + 40)
    love.graphics.rectangle("fill", L.x + L.w - 10, L.y1, 4, L.y0 - L.y1 + 40)
    love.graphics.setColor(0.45, 0.48, 0.55)
    love.graphics.rectangle("fill", L.x, L.y, L.w, L.h)
    love.graphics.setColor(0.95, 0.75, 0.2)
    for k = 0, L.w / 20 - 1, 2 do love.graphics.rectangle("fill", L.x + k * 20, L.y + 4, 20, 6) end
    local done = L.y <= L.y1 + 0.5
    local label = done and "UP!" or ("ALL ABOARD " .. L.count .. "/" .. L.need)
    love.graphics.setFont(fonts.med)
    local tw = fonts.med:getWidth(label) + 16
    love.graphics.setColor(0.1, 0.12, 0.2, 0.75)
    rrect("fill", L.x + L.w / 2 - tw / 2, L.y + 30, tw, 30, 8)
    if L.count >= L.need then love.graphics.setColor(0.5, 1, 0.55) else love.graphics.setColor(1, 1, 1) end
    love.graphics.printf(label, L.x + L.w / 2 - tw / 2, L.y + 34, tw, "center")
  end
  -- moving platforms
  for _, m in ipairs(w.movers) do
    love.graphics.setColor(1, 1, 1, 0.35)
    local ax, ay, bx, by = m.x0 + m.w / 2, m.y0 + 7, m.x1 + m.w / 2, m.y1 + 7
    local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    for d = 0, len, 16 do
      local u = len > 0 and d / len or 0
      love.graphics.circle("fill", ax + (bx - ax) * u, ay + (by - ay) * u, 2.5)
    end
    love.graphics.setColor(0.98, 0.62, 0.75)
    rrect("fill", m.x, m.y, m.w, m.h, 7)
    love.graphics.setColor(1, 0.85, 0.9)
    rrect("fill", m.x + 4, m.y + 2, m.w - 8, 4, 2)
    love.graphics.setColor(0.75, 0.38, 0.52)
    love.graphics.setLineWidth(2)
    rrect("line", m.x, m.y, m.w, m.h, 7)
    for k = 1, 3 do love.graphics.circle("fill", m.x + m.w * k / 4, m.y + 9, 1.8) end
  end
  -- crates
  for _, c in ipairs(w.crates) do
    love.graphics.setColor(0.75, 0.52, 0.28)
    rrect("fill", c.x, c.y, c.w, c.h, 4)
    love.graphics.setColor(0.55, 0.36, 0.18)
    love.graphics.setLineWidth(5)
    rrect("line", c.x + 3, c.y + 3, c.w - 6, c.h - 6, 3)
    love.graphics.line(c.x + 8, c.y + 8, c.x + c.w - 8, c.y + c.h - 8)
    love.graphics.line(c.x + c.w - 8, c.y + 8, c.x + 8, c.y + c.h - 8)
    local label = c.pushers .. "/" .. c.need
    love.graphics.setFont(fonts.med)
    local tw = fonts.med:getWidth("PUSH " .. label) + 14
    local ok = c.pushers >= c.need
    if ok then love.graphics.setColor(0.2, 0.55, 0.25, 0.9) else love.graphics.setColor(0.15, 0.12, 0.1, 0.75) end
    rrect("fill", c.x + c.w / 2 - tw / 2, c.y - 36, tw, 28, 8)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf("PUSH " .. label, c.x + c.w / 2 - tw / 2, c.y - 33, tw, "center")
  end
  -- springs
  for _, s in ipairs(w.springs) do
    local sq = s.squash * 6
    love.graphics.setColor(0.4, 0.4, 0.45)
    love.graphics.rectangle("fill", s.x + 2, s.y + 10, s.w - 4, 6)
    love.graphics.setColor(0.7, 0.7, 0.75)
    love.graphics.setLineWidth(3)
    for k = 0, 2 do
      local yy = s.y + 2 + k * 3 + sq * 0.3
      love.graphics.line(s.x + 6, yy + 3, s.x + s.w - 6, yy)
    end
    love.graphics.setColor(0.95, 0.3, 0.3)
    rrect("fill", s.x - 2, s.y - 6 + sq + math.sin(G.time * 6) * 1, s.w + 4, 8, 3)
  end
  -- key
  local k = w.key
  if k and not k.used then drawKey(k.x, k.y, w.time) end
end

local function drawWorld(w)
  local c = w.cam
  drawBackground(w)
  love.graphics.push()
  love.graphics.translate(VW / 2, VH / 2)
  love.graphics.scale(c.z)
  love.graphics.translate(-c.x, -c.y)
  local vw, vh = VW / c.z, VH / c.z
  drawTiles(w, c.x - vw / 2, c.y - vh / 2, c.x + vw / 2, c.y + vh / 2)
  drawWorldObjects(w)
  for _, p in ipairs(w.players) do if p.inWorld then drawPlayer(p) end end
  -- key drawn on top of its carrier
  if w.key and w.key.carrier then drawKey(w.key.x, w.key.y, w.time) end
  for _, q in ipairs(w.particles) do
    local a = math.max(0, q.life / q.max)
    setc(q.color, a)
    if q.spin then
      love.graphics.push()
      love.graphics.translate(q.x, q.y)
      love.graphics.rotate(q.spin * q.life)
      love.graphics.rectangle("fill", -q.size / 2, -q.size / 4, q.size, q.size / 2)
      love.graphics.pop()
    else
      love.graphics.circle("fill", q.x, q.y, q.size * a)
    end
  end
  love.graphics.pop()
end

local function drawToasts()
  local y = 70
  local first = 1
  if G.state == "lobby" or G.state == "levels" then y = 612; first = math.max(1, #G.toasts - 2) end
  for i = #G.toasts, first, -1 do
    local t = G.toasts[i]
    local a = math.min(1, t.t * 2)
    love.graphics.setFont(fonts.small)
    local tw = fonts.small:getWidth(t.msg) + 30
    love.graphics.setColor(0.08, 0.08, 0.14, 0.8 * a)
    rrect("fill", VW / 2 - tw / 2, y, tw, 30, 10)
    setc(t.color or { 1, 1, 1 }, a)
    love.graphics.printf(t.msg, VW / 2 - tw / 2, y + 6, tw, "center")
    y = y + 36
  end
end

local function controllerBadge(x, y, align)
  local n, other = gamepadCount()
  local label = "Controllers detected: " .. n
  if other > 0 then label = label .. "  (+" .. other .. " other)" end
  love.graphics.setFont(fonts.small)
  local tw = fonts.small:getWidth(label) + 24
  if align == "right" then x = x - tw end
  love.graphics.setColor(0.08, 0.08, 0.14, 0.65)
  rrect("fill", x, y, tw, 28, 8)
  if n > 0 then love.graphics.setColor(0.6, 1, 0.65) else love.graphics.setColor(1, 0.75, 0.6) end
  love.graphics.print(label, x + 12, y + 5)
end

local function drawLobby()
  local w = G.world
  drawWorld(w)
  -- title
  local title = "HUDDLE HOP"
  love.graphics.setFont(fonts.title)
  local total = fonts.title:getWidth(title)
  local x = VW / 2 - total / 2
  for i = 1, #title do
    local ch = title:sub(i, i)
    local cw = fonts.title:getWidth(ch)
    local yy = 16 + math.sin(G.time * 3 + i * 0.6) * 6
    love.graphics.setColor(0, 0, 0, 0.35)
    love.graphics.print(ch, x + 4, yy + 5)
    setc(COLORS[(i - 1) % 8 + 1])
    love.graphics.print(ch, x, yy)
    x = x + cw
  end
  shadowText("Co-op for 2 to 8 players  ·  test build", fonts.small, 0, 112, { 1, 1, 1 }, "center", VW)

  -- controllers panel
  local px, py, pw, ph = 30, 146, 520, 300
  love.graphics.setColor(0.08, 0.08, 0.16, 0.72)
  rrect("fill", px, py, pw, ph, 14)
  local n, other = gamepadCount()
  love.graphics.setFont(fonts.big)
  if n > 0 then love.graphics.setColor(0.6, 1, 0.65) else love.graphics.setColor(1, 0.75, 0.6) end
  love.graphics.print("Controllers detected: " .. n, px + 18, py + 12)
  love.graphics.setFont(fonts.small)
  local ly = py + 60
  local joys = love.joystick.getJoysticks()
  if #joys == 0 then
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("No controllers found yet. Pair your Xbox controllers in Windows Bluetooth settings; they'll appear here as soon as they connect.", px + 18, ly, pw - 36)
  end
  for i, j in ipairs(joys) do
    if i > 9 then
      love.graphics.setColor(1, 1, 1, 0.7)
      love.graphics.print("...and " .. (#joys - 9) .. " more", px + 18, ly)
      break
    end
    local p = slotForJoystick(j)
    local name = j:getName()
    if #name > 30 then name = name:sub(1, 29) .. "…" end
    local status
    if p then
      setc(pcol(p))
      love.graphics.circle("fill", px + 26, ly + 10, 7)
      status = "joined as P" .. p.slot
    else
      love.graphics.setColor(0.6, 0.6, 0.65)
      love.graphics.circle("line", px + 26, ly + 10, 7)
      status = j:isGamepad() and "press A to join" or "not recognised as a gamepad"
    end
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("#" .. j:getID() .. "  " .. name, px + 42, ly)
    if p then setc(lighten(pcol(p), 0.3)) else love.graphics.setColor(0.8, 0.8, 0.85) end
    love.graphics.printf(status, px + 18, ly, pw - 36, "right")
    ly = ly + 24
  end
  love.graphics.setColor(0.85, 0.85, 0.9)
  love.graphics.setFont(fonts.tiny)
  love.graphics.print(("Connections this session: %d    Disconnects this session: %d"):format(G.connects, G.disconnects), px + 18, py + ph - 26)
  if G.disconnects > 0 then
    love.graphics.setColor(1, 0.6, 0.5)
    love.graphics.print(("Disconnects this session: %d"):format(G.disconnects), px + 18 + fonts.tiny:getWidth(("Connections this session: %d    "):format(G.connects)), py + ph - 26)
  end

  -- player slots: each joined player sees their buddy and colour
  local sx, sy = 570, 146
  love.graphics.setColor(0.08, 0.08, 0.16, 0.72)
  rrect("fill", sx, sy, 680, 300, 14)
  shadowText(("Players: %d / 8"):format(connectedCount()), fonts.med, sx + 18, sy + 10, { 1, 1, 1 })
  shadowText("X: change buddy   Y: change colour", fonts.small, sx + 330, sy + 14, { 1, 0.92, 0.6 })
  for i = 1, MAX_PLAYERS do
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    local cx, cy = sx + 18 + col * 164, sy + 50 + row * 122
    local p = G.slots[i]
    if p then
      local c = pcol(p)
      setc(shade(c, 0.55), 0.95)
      rrect("fill", cx, cy, 152, 110, 12)
      setc(lighten(c, 0.15), 0.35)
      rrect("fill", cx + 82, cy + 6, 64, 98, 10)
      love.graphics.setColor(1, 1, 1)
      love.graphics.setFont(fonts.big)
      love.graphics.print("P" .. i, cx + 10, cy + 4)
      love.graphics.setFont(fonts.small)
      love.graphics.print(CHARACTERS[p.char].name, cx + 10, cy + 46)
      love.graphics.setFont(fonts.tiny)
      love.graphics.setColor(1, 1, 1, 0.85)
      love.graphics.print(COLOR_NAMES[p.color] or "", cx + 10, cy + 66)
      love.graphics.print(p.connected and deviceLabel(p) or "Press A to rejoin", cx + 10, cy + 86)
      -- the buddy, live: hops when A is pressed, looks where the stick points
      local mv, jp = readInput(p)
      if mv ~= 0 then p.previewFace = mv end
      local hop = jp and 8 or math.abs(math.sin(G.time * 2.5 + i)) * 2
      drawCritter(p.char, c, cx + 114, cy + 96 - hop, 45, 51, {
        face = p.previewFace or 1, blink = (p.blink or 1) <= 0, jump = jp,
      })
    else
      love.graphics.setColor(1, 1, 1, 0.08)
      rrect("fill", cx, cy, 152, 110, 12)
      setc(PALETTE[i], 0.5)
      love.graphics.setLineWidth(2)
      rrect("line", cx, cy, 152, 110, 12)
      love.graphics.setFont(fonts.med)
      setc(PALETTE[i], 0.8)
      love.graphics.print("P" .. i, cx + 12, cy + 10)
      drawCritter((i - 1) % #CHARACTERS + 1, PALETTE[i], cx + 114, cy + 96, 45, 51, { alpha = 0.25, blink = true })
      love.graphics.setFont(fonts.tiny)
      love.graphics.setColor(1, 1, 1, 0.6 + 0.3 * math.sin(G.time * 3 + i))
      love.graphics.printf("Press A to join", cx + 10, cy + 80, 136, "left")
    end
  end

  -- instructions
  love.graphics.setColor(0.08, 0.08, 0.16, 0.72)
  rrect("fill", 30, 456, 1220, 82, 14)
  local prog = Save.allclear == 1 and "every level cleared!"
    or (Save.unlocked == 1 and "level 1 unlocked" or ("levels 1 to %d unlocked"):format(Save.unlocked))
  shadowText(("A: join    B: leave    START: choose a level (2+ players)    Saved progress: %s"):format(prog),
    fonts.small, 0, 463, { 1, 1, 1 }, "center", VW)
  local ext = love.filesystem.getInfo("extended_controllers.txt") ~= nil
  shadowText(("Right stick click / H: extended controller mode is %s (try it if some controllers don't show up; the game restarts)")
    :format(ext and "ON" or "OFF"), fonts.tiny, 0, 514, ext and { 0.6, 1, 0.65 } or { 1, 0.9, 0.6 }, "center", VW)
  shadowText("Keyboard: W/Space joins (A/D, W jump, Z buddy, X colour) · Up joins (arrows, comma buddy, period colour) · Enter starts · M sound · F11 fullscreen",
    fonts.tiny, 0, 494, { 0.85, 0.88, 0.95 }, "center", VW)
end

local function drawLevelSelect()
  drawWorld(G.world)
  love.graphics.setColor(0.05, 0.05, 0.12, 0.55)
  love.graphics.rectangle("fill", 0, 0, VW, VH)
  shadowText("Choose a level", fonts.big, 0, 24, { 1, 1, 1 }, "center", VW)
  shadowText("Stick / D-pad to choose · A to play · B back to the lobby   (keyboard: arrows, Enter, Esc)",
    fonts.small, 0, 70, { 0.9, 0.92, 1 }, "center", VW)
  local nl = #Levels.list
  local cw, ch = 162, 128
  for i = 1, nl do
    local col, row = (i - 1) % LS_COLS, math.floor((i - 1) / LS_COLS)
    local x, y = 40 + col * 172, 106 + row * 142
    local locked = i > Save.unlocked
    local done = (i < Save.unlocked) or (i == nl and Save.allclear == 1)
    local sel = (i == G.cursor)
    local th = THEMES[Levels.list[i].theme or 1] or THEMES[1]
    if sel then
      local pulse = 4 + math.sin(G.time * 6) * 2
      love.graphics.setColor(1, 0.9, 0.4)
      rrect("fill", x - pulse, y - pulse, cw + pulse * 2, ch + pulse * 2, 18)
    end
    setc(locked and { 0.3, 0.3, 0.36 } or th.top)
    rrect("fill", x, y, cw, ch, 14)
    setc(locked and { 0.22, 0.22, 0.27 } or th.grass)
    rrect("fill", x, y + ch - 28, cw, 28, 14)
    local dark = (th.top[1] + th.top[2] + th.top[3]) < 1.2
    if dark or locked then love.graphics.setColor(1, 1, 1, locked and 0.5 or 1) else love.graphics.setColor(0.12, 0.12, 0.2) end
    love.graphics.setFont(fonts.big)
    love.graphics.print(tostring(i), x + 12, y + 6)
    love.graphics.setFont(fonts.small)
    love.graphics.printf(Levels.list[i].name, x + 12, y + ch - 54, cw - 24, "left")
    local badge = Levels.list[i].scroll and "SCROLL" or (i >= Levels.PUZZLE_FROM and "PUZZLE" or nil)
    if badge then
      love.graphics.setColor(0.1, 0.1, 0.2, 0.7)
      rrect("fill", x + cw - 78, y + 10, 68, 22, 7)
      love.graphics.setColor(1, 0.85, 0.4)
      love.graphics.setFont(fonts.tiny)
      love.graphics.printf(badge, x + cw - 78, y + 13, 68, "center")
    end
    if locked then
      love.graphics.setColor(0.9, 0.9, 0.95)
      love.graphics.setLineWidth(4)
      love.graphics.arc("line", "open", x + cw - 36, y + 56, 10, math.pi, math.pi * 2)
      rrect("fill", x + cw - 50, y + 56, 28, 22, 5)
    elseif done then
      love.graphics.setColor(0.3, 0.85, 0.4)
      love.graphics.setLineWidth(5)
      love.graphics.line(x + cw - 50, y + 62, x + cw - 40, y + 72, x + cw - 20, y + 46)
    end
    if sel and not locked then
      -- the team's buddies cheer on the chosen card
      local k = 0
      for _, p in ipairs(playersInSlotOrder()) do
        drawCritter(p.char, pcol(p), x + cw - 20 - k * 22, y + ch - 2 - math.abs(math.sin(G.time * 5 + k)) * 5, 21, 24,
          { face = -1 })
        k = k + 1
      end
    end
  end
end

local function drawHUD()
  local w = G.world
  local entry = Levels.list[G.levelIndex]
  shadowText(("Level %d of %d  ·  %s"):format(G.levelIndex, #Levels.list, entry.name), fonts.med, 20, 14, { 1, 1, 1 })
  controllerBadge(VW - 20, 14, "right")
  love.graphics.setFont(fonts.tiny)
  shadowText("START / Esc: pause", fonts.tiny, VW - 220, 48, { 1, 1, 1 }, "right", 200)
  -- hint
  local ht = G.levelTime or 0
  if ht < 8 and w.def.hint then
    local a = math.min(1, (8 - ht))
    love.graphics.setFont(fonts.med)
    local tw = fonts.med:getWidth(w.def.hint) + 40
    love.graphics.setColor(0.08, 0.08, 0.14, 0.7 * a)
    rrect("fill", VW / 2 - tw / 2, VH - 84, tw, 40, 12)
    love.graphics.setColor(1, 1, 1, a)
    love.graphics.printf(w.def.hint, VW / 2 - tw / 2, VH - 76, tw, "center")
  end
  -- auto-scroll: countdown and a warning edge on the left
  if w.scroll then
    local sc = w.scroll
    local pulse = 0.25 + 0.15 * math.sin(G.time * 8)
    for k = 0, 5 do
      love.graphics.setColor(1, 0.3, 0.35, pulse * (1 - k / 6))
      love.graphics.rectangle("fill", k * 6, 0, 6, VH)
    end
    if sc.countdown > 0 then
      local num = math.ceil(sc.countdown)
      local f = sc.countdown - math.floor(sc.countdown)
      love.graphics.push()
      love.graphics.translate(VW / 2, 300)
      love.graphics.scale(1 + f * 0.6)
      shadowText(tostring(num), fonts.title, -VW / 2, -50, { 1, 0.95, 0.4 }, "center", VW)
      love.graphics.pop()
      if w.def.scrollIntro then
        shadowText("The screen will start moving. Keep up!", fonts.med, 0, 380, { 1, 1, 1 }, "center", VW)
      end
    elseif sc.countdown > -1 then
      shadowText("GO!", fonts.title, 0, 250, { 0.5, 1, 0.6 }, "center", VW)
    end
  end
  -- roster
  local x = 20
  local y = VH - 36
  for _, p in ipairs(w.players) do
    local c = p.connected and pcol(p) or { 0.5, 0.5, 0.55 }
    love.graphics.setColor(0.08, 0.08, 0.14, 0.6)
    rrect("fill", x, y, 62, 26, 8)
    setc(c)
    love.graphics.circle("fill", x + 13, y + 13, 8)
    love.graphics.setFont(fonts.tiny)
    love.graphics.setColor(1, 1, 1)
    local st = p.home and "in" or (not p.connected and "??" or (p.dead and "..." or ""))
    love.graphics.print("P" .. p.slot .. " " .. st, x + 25, y + 5)
    x = x + 68
  end
  -- key status
  if w.key then
    local txt
    if w.key.used then txt = "Door open! Everyone inside!"
    elseif w.key.carrier then txt = ("P%d has the key - get to the door!"):format(w.key.carrier.slot)
    else txt = "Find the key" end
    local home, tot = 0, 0
    for _, p in ipairs(w.players) do if p.connected then tot = tot + 1; if p.home then home = home + 1 end end end
    if w.key.used then txt = txt .. ("  %d/%d"):format(home, tot) end
    shadowText(txt, fonts.small, 20, 46, { 1, 0.92, 0.5 })
  end
  -- disconnect banner
  for _, p in ipairs(w.players) do
    if not p.connected then
      love.graphics.setFont(fonts.small)
      local msg = ("P%d's controller dropped. Press A on any unused controller to take over P%d."):format(p.slot, p.slot)
      local tw = fonts.small:getWidth(msg) + 30
      love.graphics.setColor(0.6, 0.15, 0.15, 0.85)
      rrect("fill", VW / 2 - tw / 2, VH - 130, tw, 32, 10)
      love.graphics.setColor(1, 1, 1)
      love.graphics.printf(msg, VW / 2 - tw / 2, VH - 123, tw, "center")
      break
    end
  end
end

local function drawPause()
  love.graphics.setColor(0, 0, 0, 0.6)
  love.graphics.rectangle("fill", 0, 0, VW, VH)
  shadowText("PAUSED", fonts.huge, 0, 180, { 1, 1, 1 }, "center", VW)
  local lines = {
    "A  /  Enter:  Resume",
    "X  /  R:  Restart this level",
    "Y  /  N:  Skip to the next level",
    "B  /  Backspace:  Back to level select",
    "View button  /  M:  Sound on or off",
  }
  for i, l in ipairs(lines) do shadowText(l, fonts.med, 0, 280 + i * 38, { 1, 1, 1 }, "center", VW) end
  controllerBadge(VW / 2 - 110, 520)
end

local function drawClear()
  local t = 3.2 - G.clearTimer
  local s = 1 + math.max(0, 0.6 - t) * 1.5
  love.graphics.push()
  love.graphics.translate(VW / 2, 250)
  love.graphics.scale(s)
  shadowText("LEVEL CLEAR!", fonts.huge, -VW / 2, -40, { 1, 0.95, 0.4 }, "center", VW)
  love.graphics.pop()
  shadowText("Time " .. fmtTime(G.levelTime or 0), fonts.med, 0, 320, { 1, 1, 1 }, "center", VW)
  local nextName = Levels.list[G.levelIndex + 1] and ("Next: " .. Levels.list[G.levelIndex + 1].name) or "That was the last one!"
  shadowText(nextName, fonts.small, 0, 356, { 1, 1, 1 }, "center", VW)
end

local function drawFinale()
  love.graphics.setColor(0, 0, 0, 0.35)
  love.graphics.rectangle("fill", 0, 0, VW, VH)
  local s = 1 + math.sin(G.time * 4) * 0.04
  love.graphics.push()
  love.graphics.translate(VW / 2, 200)
  love.graphics.scale(s)
  shadowText("YOU DID IT!", fonts.title, -VW / 2, -50, { 1, 0.9, 0.35 }, "center", VW)
  love.graphics.pop()
  shadowText(("All %d levels cleared! This run took %s"):format(#Levels.list, fmtTime(G.runTime)), fonts.med, 0, 280, { 1, 1, 1 }, "center", VW)
  shadowText(("Controllers detected: %d   ·   Disconnects this session: %d"):format(gamepadCount(), G.disconnects), fonts.small, 0, 320, { 1, 1, 1 }, "center", VW)
  shadowText("Press A or Enter to go back to the lobby", fonts.small, 0, 360, { 1, 1, 1 }, "center", VW)
end

function love.draw()
  local ww, wh = love.graphics.getDimensions()
  local s = math.min(ww / VW, wh / VH)
  local ox, oy = (ww - VW * s) / 2, (wh - VH * s) / 2
  love.graphics.clear(0, 0, 0)
  love.graphics.push()
  love.graphics.translate(ox, oy)
  love.graphics.scale(s)
  love.graphics.setScissor(ox, oy, VW * s, VH * s)
  if G.state == "lobby" then
    drawLobby()
  elseif G.state == "levels" then
    drawLevelSelect()
  elseif G.state == "finale" then
    drawWorld(G.world)
    drawFinale()
  else
    drawWorld(G.world)
    drawHUD()
    if G.state == "clear" then drawClear() end
  end
  if G.paused then drawPause() end
  drawToasts()
  love.graphics.setScissor()
  love.graphics.pop()
end

---------------------------------------------------------------------------
-- Self test (run with: love . --selftest). Simulates the levels with bot
-- players and saves screenshots, then quits. Used for development only.
---------------------------------------------------------------------------
runSelftest = function()
  io.stdout:setvbuf("no")
  math.randomseed(20261220) -- same bot runs every time
  local results, failures = {}, 0
  local function check(name, ok, info)
    results[#results + 1] = (ok and "PASS " or "FAIL ") .. name .. (info and ("  [" .. info .. "]") or "")
    if not ok then failures = failures + 1 end
  end
  local function bots(n)
    for i = 1, MAX_PLAYERS do G.slots[i] = nil end
    for i = 1, n do
      local p = newPlayer(i, { kind = "fake" })
      p.forceInput = { move = 0, jump = false }
      G.slots[i] = p
    end
    return playersInSlotOrder()
  end
  local function run(w, secs, each)
    local t = 0
    while t < secs do
      if each then each(t) end
      readAllInputs(w)
      worldStep(w, STEP)
      t = t + STEP
    end
  end
  local function onTileTop(p, row) return math.abs((p.y + p.h) - row * TS) < 1 end

  -- 1. every level, every team size: everyone lands safely at the spawn
  for li, entry in ipairs(Levels.list) do
    for n = 2, 8 do
      local list = bots(n)
      local w = makeWorld(entry.build(n), list)
      run(w, 1.5)
      local ok = true
      for _, p in ipairs(list) do if not (p.inWorld and p.onGround) then ok = false end end
      check(("L%d n=%d spawn settles"):format(li, n), ok)
    end
  end

  -- 2. stacking: a player dropped on another rests on their head
  do
    local list = bots(2)
    local w = makeWorld(Levels.list[1].build(2), list)
    run(w, 0.5)
    list[2].x, list[2].y = list[1].x, list[1].y - 80
    run(w, 1)
    check("stacking rests on head", list[2].supportRef == list[1], tostring(list[2].supportRef))
    -- base walks, rider is carried
    local rx = list[2].x
    list[1].forceInput.move = 1
    run(w, 0.4)
    list[1].forceInput.move = 0
    check("rider carried by base", list[2].x - rx > 60 and list[2].supportRef == list[1], ("moved %.1f"):format(list[2].x - rx))
  end

  -- 3. key ledges: out of reach alone, reachable from a friend's head
  do
    local list = bots(2)
    local w = makeWorld(Levels.list[1].build(2), list)
    run(w, 0.3)
    list[1].x = 26 * TS - PW - 60; list[1].y = 15 * TS - PH
    list[2].x = 3 * TS
    run(w, 0.3)
    list[1].forceInput = { move = 1, jump = true }
    local reached = false
    run(w, 1.0, function() if list[1].onGround and onTileTop(list[1], 12) then reached = true end end)
    check("L1 key ledge not reachable alone", not reached, ("feet %.0f"):format(list[1].y + list[1].h))
  end
  -- { level, ledge's first column, ledge row, row the bottom player stands in }
  for _, case in ipairs({ { 1, 27, 13, 15 }, { 2, 26, 13, 15 }, { 4, 23, 9, 11 }, { 6, 28, 4, 6 }, { 8, 42, 10, 12 },
    { 9, 35, 13, 15 }, { 10, 49, 13, 15 }, { 12, 23, 7, 9 }, { 13, 31, 13, 15 }, { 16, 26, 5, 7 }, { 18, 26, 7, 9 },
    { 19, 22, 8, 10 }, { 22, 66, 7, 9 }, { 23, 30, 13, 15 }, { 26, 9, 13, 15 }, { 26, 42, 6, 8 },
    { 27, 24, 6, 8 } }) do
    local li, col, row, standRow = case[1], case[2], case[3], case[4]
    local list = bots(2)
    local w = makeWorld(Levels.list[li].build(2), list)
    w.gates, w.lifts = {}, {}
    list[1].x = (col - 1) * TS - PW - 4; list[1].y = standRow * TS - PH
    list[2].x = list[1].x; list[2].y = list[1].y - PH - 10
    run(w, 0.6)
    list[2].forceInput = { move = 1, jump = true }
    local landed = false
    run(w, 1.2, function(t)
      if t > 0.5 then list[2].forceInput.move = 0 end
      if list[2].onGround and onTileTop(list[2], row - 1) then landed = true end
    end)
    check(("L%d key ledge reachable from a stack"):format(li), landed, ("feet %.0f want %d"):format(list[2].y + list[2].h, (row - 1) * TS))
  end

  -- 4. buttons and gates (level 2)
  for _, n in ipairs({ 2, 5, 8 }) do
    local list = bots(n)
    local w = makeWorld(Levels.list[2].build(n), list)
    run(w, 0.5)
    local pl = w.plates[1]
    local need = pl.need
    for i = 1, need - 1 do list[i].x = pl.x + 2; list[i].y = pl.y - PH * i - 4 * i end
    run(w, 1.5)
    check(("L2 n=%d button below need stays shut"):format(n), not pl.active and w.gates[1].open == 0, ("count %d need %d"):format(pl.count, need))
    list[need].x = pl.x + pl.w - PW - 1; list[need].y = pl.y - PH - 2
    run(w, 1.5)
    check(("L2 n=%d button at need opens gate"):format(n), pl.active and w.gates[1].open == 1, ("count %d need %d"):format(pl.count, need))
  end

  -- 5. crates need enough pushers
  for _, case in ipairs({ { 4, 2 }, { 4, 8 }, { 15, 3 }, { 15, 8 }, { 21, 8 }, { 22, 8 } }) do
    local li, n = case[1], case[2]
    local list = bots(n)
    local w = makeWorld(Levels.list[li].build(n), list)
    w.gates = {} -- ignore the gates for this test
    w.plates = {}
    local c = w.crates[1]
    for i, p in ipairs(list) do p.x = c.x - i * (PW + 1); p.y = c.y + c.h - PH end
    run(w, 0.5)
    local cx0 = c.x
    for i, p in ipairs(list) do p.forceInput = { move = (i < c.need) and 1 or 0, jump = false } end
    run(w, 1.5)
    check(("L%d n=%d crate holds with %d pushers"):format(li, n, c.need - 1), math.abs(c.x - cx0) < 1, ("moved %.1f"):format(c.x - cx0))
    for _, p in ipairs(list) do p.forceInput = { move = 1, jump = false } end
    run(w, 4)
    check(("L%d n=%d crate moves with %d pushers"):format(li, n, c.need), c.x - cx0 > 150, ("moved %.1f, pushers %d"):format(c.x - cx0, c.pushers))
  end

  -- 6. from the pushed crate, everyone can climb onto the plateau
  for _, case in ipairs({ { 4, 20 }, { 10, 26 }, { 15, 19 }, { 21, 31 }, { 22, 16 } }) do
    local li, plateauCol = case[1], case[2]
    local list = bots(2)
    local w = makeWorld(Levels.list[li].build(2), list)
    w.gates = {}
    local c = w.crates[1]
    c.x = (plateauCol - 1) * TS - c.w
    run(w, 0.2)
    list[1].x = c.x + 10; list[1].y = c.y - PH - 2
    run(w, 0.4)
    list[1].forceInput = { move = 1, jump = true }
    local landed = false
    run(w, 1.0, function() if list[1].onGround and onTileTop(list[1], 11) then landed = true end end)
    check(("L%d crate step reaches the plateau"):format(li), landed, ("feet %.0f"):format(list[1].y + list[1].h))
  end

  -- 7. the lift needs everyone (level 6), and every lift reaches its shelf
  for _, n in ipairs({ 2, 6, 8 }) do
    local list = bots(n)
    local w = makeWorld(Levels.list[6].build(n), list)
    local L = w.lifts[1]
    run(w, 0.3)
    for i = 1, n do
      local p = list[i]
      local col = (i - 1) % 7
      local layer = math.floor((i - 1) / 7)
      p.x = L.x + 2 + col * 33; p.y = L.y - PH * (layer + 1) - 2 - layer * 4
    end
    list[n].x = 2 * TS; list[n].y = 15 * TS - PH
    run(w, 1.5)
    check(("L6 n=%d lift waits for all"):format(n), math.abs(L.y - L.y0) < 0.5, ("count %d need %d"):format(L.count, L.need))
    list[n].x = list[1].x; list[n].y = list[1].y - PH - 6
    run(w, 6)
    local allUp = true
    for _, p in ipairs(list) do if not p.inWorld or p.y > L.y1 then allUp = false end end
    check(("L6 n=%d lift rises with everyone"):format(n), L.y <= L.y1 + 0.5 and allUp, ("lift y %.0f count %d"):format(L.y, L.count))
    w.g[6][24], w.g[6][25] = ".", "." -- spikes out of the way for this check
    for _, p in ipairs(list) do p.forceInput = { move = 1, jump = false } end
    run(w, 1.5)
    local off = true
    for _, p in ipairs(list) do if p.x < 20 * TS - 5 then off = false end end
    check(("L6 n=%d team walks off the lift at the top"):format(n), off)
  end
  for _, li in ipairs({ 12, 16, 22 }) do
    local list = bots(2)
    local w = makeWorld(Levels.list[li].build(2), list)
    local L = w.lifts[1]
    for i, p in ipairs(list) do p.x = L.x + 10 + (i - 1) * 40; p.y = L.y - PH - 2 end
    run(w, 8)
    -- the lift top lines up with the shelf next to it
    local shelfTop = nil
    local cx = math.floor((L.x + L.w + 5) / TS) + 1
    for cy = 1, w.H do if isSolidCell(w, cx, cy) then shelfTop = (cy - 1) * TS; break end end
    check(("L%d lift carries the team up to the shelf"):format(li), math.abs(L.y - L.y1) < 0.5 and shelfTop == L.y1 and list[1].y + PH <= L.y1 + 1,
      ("lift %.0f shelf %s"):format(L.y, tostring(shelfTop)))
  end

  -- 8. springs reach the key ledges
  for _, li in ipairs({ 5, 15, 21 }) do
    local list = bots(2)
    local w = makeWorld(Levels.list[li].build(2), list)
    w.gates = {}
    local s = w.springs[1]
    run(w, 0.2)
    list[1].x = s.x + 1; list[1].y = s.y - PH - 30
    list[1].forceInput = { move = 0, jump = false }
    local tx = w.key.hx - 10
    run(w, 2.0, function(t) list[1].forceInput.move = (t > 0.2 and list[1].x < tx) and 1 or 0 end)
    local landed = onTileTop(list[1], 8) and list[1].onGround
    check(("L%d spring reaches the key ledge"):format(li), landed and w.key.carrier == list[1], ("feet %.0f"):format(list[1].y + list[1].h))
  end

  -- 9. hold-gate (level 5) closes when nobody holds it and reopens from the far side
  do
    local list = bots(3)
    local w = makeWorld(Levels.list[5].build(3), list)
    local a, b, gt = w.plateById.a, w.plateById.b, w.gates[1]
    run(w, 0.3)
    list[1].x = a.x + 2; list[1].y = a.y - PH - 2
    list[2].x = a.x + 40; list[2].y = a.y - PH - 2
    run(w, 1.0)
    check("L5 button A opens the gate", gt.open == 1, ("A %d/%d"):format(a.count, a.need))
    list[1].x = 4 * TS; list[2].x = 5 * TS
    run(w, 1.0)
    check("L5 gate closes when released", gt.open == 0)
    list[3].x = b.x + 4; list[3].y = b.y - PH - 2
    run(w, 1.0)
    check("L5 button B reopens the gate", gt.open == 1)
  end

  -- 10. spikes kill and respawn near a teammate; door and level clear
  do
    local list = bots(2)
    local w = makeWorld(Levels.list[2].build(2), list)
    run(w, 0.3)
    list[1].x = 41 * TS + 5; list[1].y = 14 * TS
    run(w, 0.3)
    check("spikes kill", list[1].dead ~= nil or not list[1].inWorld)
    run(w, 1.2)
    check("respawn after death", list[1].inWorld)
    w.key.carrier = list[1]
    list[1].x = w.door.x + 10; list[1].y = w.door.y + w.door.h - PH
    run(w, 0.3)
    check("key opens door", w.door.open)
    list[2].x = w.door.x + 15; list[2].y = w.door.y + w.door.h - PH - 2
    run(w, 0.3)
    check("everyone home clears level", allHome(w))
  end

  -- 12. ice: you keep sliding after letting go; on ground you stop at once
  do
    local function slide(li, x)
      local list = bots(1)
      local w = makeWorld(Levels.list[li].build(1), list)
      local p = list[1]
      p.x, p.y = x, 15 * TS - PH
      run(w, 0.2)
      p.forceInput = { move = 1, jump = false }
      run(w, 0.5)
      p.forceInput = { move = 0, jump = false }
      local x0 = p.x
      run(w, 2.5)
      return p.x - x0, p.inWorld
    end
    local onIce = slide(9, 12 * TS)
    local onGround = slide(1, 2 * TS)
    check("ice keeps you sliding", onIce > 100, ("slid %.0f px"):format(onIce))
    check("normal ground stops you quickly", onGround < 25, ("slid %.0f px"):format(onGround))
  end

  -- 13. one-way moving platform: land on it and get carried
  do
    local list = bots(2)
    local w = makeWorld(Levels.list[8].build(2), list)
    local m = w.movers[1]
    run(w, 0.3)
    list[1].x = m.x + 40; list[1].y = m.y - PH - 2
    list[2].x = 3 * TS
    run(w, 0.5)
    check("moving platform holds a rider", list[1].supportRef == m)
    local x0 = list[1].x
    run(w, 1.0)
    check("moving platform carries its rider", math.abs(list[1].x - x0) > 40 and list[1].supportRef == m, ("moved %.0f"):format(list[1].x - x0))
  end

  -- 14. save and load progress
  do
    Save.unlocked, Save.last, Save.chars[3], Save.colors[3] = 7, 6, 5, 11
    writeSave()
    Save.unlocked, Save.last, Save.chars, Save.colors = 1, 1, {}, {}
    loadSave()
    check("progress saves and loads", Save.unlocked == 7 and Save.last == 6 and Save.chars[3] == 5 and Save.colors[3] == 11,
      ("unlocked %d last %d"):format(Save.unlocked, Save.last))
    levelCleared(7)
    loadSave()
    check("clearing a level unlocks the next", Save.unlocked == 8 and Save.last == 8)
    love.filesystem.remove(G.saveFile)
    loadSave()
  end

  -- 15. colours stay unique when cycling
  do
    local list = bots(3)
    list[1].color, list[2].color, list[3].color = 1, 2, 3
    cycleColor(list[1], 1)
    check("colour cycling skips colours in use", list[1].color == 4)
  end

  -- 16. scrolling: falling behind sends you back to the team; whole-team wipe is caught
  do
    local list = bots(2)
    local w = makeWorld(Levels.list[3].build(2), list)
    w.scroll.countdown = 0
    w.scroll.x = 1000
    list[1].x = 200; list[2].x = 1100
    run(w, 0.2)
    check("left behind by the scroll = poof", not list[1].inWorld)
    run(w, 1.2)
    check("...and back next to a teammate", list[1].inWorld and math.abs(list[1].x - list[2].x) < 60)
    list[2].x = w.scroll.x + 700
    run(w, 0.1)
    check("right screen edge is a wall", list[2].x + list[2].w <= w.scroll.x + VW / 2 + 0.01)
    list[1].x, list[2].x = 300, 320
    run(w, 1.5)
    check("whole team swept away restarts the level", w.wiped == true)
  end

  -- 17. play-throughs with simple bots on every scrolling level
  local function groundAt(w, x, feet, staticOnly)
    local cx, cy = math.floor(x / TS) + 1, math.floor((feet + 4) / TS) + 1
    if isSolidCell(w, cx, cy) then return true end
    if staticOnly then return false end
    for _, m in ipairs(w.movers) do
      if x >= m.x and x <= m.x + m.w and math.abs(m.y - feet) < 45 then return true end
    end
    for _, o in ipairs(w.springs) do if x >= o.x and x <= o.x + o.w and math.abs(o.y - feet) < 20 then return true end end
    for _, o in ipairs(w.lifts) do if x >= o.x and x <= o.x + o.w and math.abs(o.y - feet) < 20 then return true end end
    return false
  end
  local function spikeAt(w, x, y)
    local cx, cy = math.floor(x / TS) + 1, math.floor(y / TS) + 1
    return w.g[cy] and w.g[cy][cx] == "^"
  end
  G.debugBots = os.getenv("DEBUGBOTS") ~= nil
  local function bot(w, p, dt)
    if not p.inWorld then p.botHold = nil; return end
    local fi = p.forceInput
    if p.role == "hold" and w.plates[1] and p.x > w.plates[1].x - 120 then
      local pl = w.plates[1]
      local target = pl.x + pl.w / 2 - p.w / 2
      if math.abs(p.x - target) > 6 then fi.move = (p.x < target) and 1 or -1 else fi.move = 0 end
      fi.jump = false
      return
    end
    local feet, fx = p.y + p.h, p.x + p.w
    local move, jump = 1, false
    local blocked = false
    do
      local obs, n = collect(w, p, p.x + 6, p.y - 1, p.w, p.h)
      for i = 1, n do
        local o = obs[i]
        if o.slot or o.kind == "plate" or o.kind == "spring" or o.oneway then -- walk on / keep pushing
        elseif overlaps(p.x + 6, p.y - 1, p.w, p.h, o.x, o.y, o.w, o.h) then blocked = true end
      end
    end
    local sp = spikeAt(w, fx + 18, feet - 6) or spikeAt(w, fx + 34, feet - 6)
    local dropOK = false
    for dd = 20, 400, 20 do
      if groundAt(w, fx + 10, feet + dd, true) then dropOK = not spikeAt(w, fx + 10, feet + dd - 10); break end
    end
    local look = (type(p.supportRef) == "table" and p.supportRef.kind == "mover") and 26 or 10
    if p.onGround and not groundAt(w, fx + look, feet) and not dropOK then
      local found, gw, limit = false, 0, 130
      for d = 10, 200, 10 do
        local st = d > 60 -- only jump to a moving platform when it's close
        if groundAt(w, fx + d, feet, st) then found = true; limit = 120; break end
        if groundAt(w, fx + d, feet - 80, st) then found = true; limit = 70; break end
        if groundAt(w, fx + d, feet + 80, st) then found = true; limit = 150; break end
        gw = d
      end
      if found and gw <= limit then jump = true else move = 0 end
    end
    if blocked or sp then jump = true end
    if w.door and w.door.open and p.x > w.door.x + 20 then move, jump = -1, false end -- ran past the door
    if p.botHold then
      p.botHold = p.botHold - dt
      if p.botHold < -0.05 then p.botHold = nil end
    elseif jump and p.onGround then
      p.botHold = 0.32
    end
    fi.move = move
    fi.jump = p.botHold ~= nil and p.botHold > 0
  end
  local function playthrough(li, n, secs, setup)
    local list = bots(n)
    local w = makeWorld(Levels.list[li].build(n), list)
    if setup then setup(w, list) end
    local deaths = 0
    for _, p in ipairs(list) do p.dieCount = 0 end
    local t = 0
    while t < secs and not allHome(w) and not w.wiped do
      for _, p in ipairs(list) do
        local was = p.inWorld
        bot(w, p, STEP)
        if p.role == "hold" and p.dead then p.role = nil end
      end
      readAllInputs(w)
      worldStep(w, STEP)
      for _, p in ipairs(list) do if p.dead and not p.counted then p.counted = true; deaths = deaths + 1
          if G.debugBots then print(("  L%d t=%.1f P%d died at x=%.0f y=%.0f scroll=%.0f"):format(li, t, p.slot, p.x, p.y, w.scroll and w.scroll.x or 0)) end end
        if not p.dead then p.counted = false end end
      t = t + STEP
    end
    if G.debugBots and not allHome(w) then
      for _, p in ipairs(list) do
        print(("  L%d end: P%d home=%s inWorld=%s dead=%s x=%.0f y=%.0f sup=%s scroll=%.0f"):format(li, p.slot, tostring(p.home),
          tostring(p.inWorld), tostring(p.dead), p.x, p.y, type(p.supportRef) == "table" and (p.supportRef.kind or "player") or tostring(p.supportRef),
          w.scroll and w.scroll.x or 0))
      end
    end
    return allHome(w), deaths, t, w
  end
  for li, entry in ipairs(Levels.list) do
    if entry.scroll then
      for _, n in ipairs({ 2, 8 }) do
        local ok, deaths, t, w = playthrough(li, n, 70, function(w, list)
          if #w.plates > 0 then list[1].role = "hold" end
        end)
        check(("L%d n=%d bots finish the scroller (speed %d)"):format(li, n, entry.build(n).scroll), ok,
          ("%s after %.0fs, %d deaths, wiped=%s"):format(ok and "done" or "not done", t, deaths, tostring(w.wiped)))
      end
    end
  end

  -- 17b. puzzle levels (23 to 27): each one solved step by step with real
  -- physics for the crates, buttons, gates and lifts, plus the tempting wrong
  -- moves that must not work. Climbs that need a stack are covered by the
  -- key-ledge checks above, so here a climber is just placed on top.
  local function place(p, x, y) p.x, p.y, p.vx, p.vy, p.supportRef, p.onGround = x, y, 0, 0, nil, false end
  local function stand(p, col, topRow) place(p, (col - 1) * TS + 5, (topRow - 1) * TS - PH) end
  local function hold(p, pl) place(p, pl.x + pl.w / 2 - PW / 2, pl.y - PH - 1) end
  local function walk(w, p, dir, secs, stopWhen)
    p.forceInput.move = dir
    run(w, secs, function() if stopWhen and stopWhen() then p.forceInput.move = 0 end end)
    p.forceInput.move = 0
  end
  local function grabKey(w, p) place(p, w.key.hx - PW / 2, w.key.hy - PH / 2); run(w, 0.3) end
  local function botsFinish(w, list, secs)
    local t = 0
    local d = w.door
    while t < secs and not allHome(w) do
      for _, p in ipairs(list) do
        bot(w, p, STEP)
        -- bots only look right, so walk anyone past the open door back to it,
        -- hopping over whatever is in the way
        if d.open and p.inWorld and p.x > d.x + 20 then
          p.forceInput.move = -1
          p.forceInput.jump = math.abs(p.dxStep or 0) < 0.5 and (math.floor(t * 4) % 2 == 0)
        end
      end
      readAllInputs(w)
      worldStep(w, STEP)
      t = t + STEP
    end
    if not allHome(w) then
      for _, p in ipairs(list) do
        local sr = p.supportRef
        print(("    P%d home=%s inWorld=%s x=%.0f y=%.0f key=%s door=%s ground=%s sup=%s vy=%.0f mv=%s"):format(p.slot, tostring(p.home), tostring(p.inWorld), p.x, p.y,
          tostring(w.key and w.key.carrier == p), tostring(w.door.open), tostring(p.onGround),
          type(sr) == "table" and (sr.kind or ("player" .. tostring(sr.slot)) .. (sr.inWorld and "" or "(gone)")) or tostring(sr), p.vy, tostring(p.forceInput.move)))
      end
    end
    return allHome(w)
  end
  local function botRun(w, p, secs)
    local t = 0
    while t < secs do
      bot(w, p, STEP)
      readAllInputs(w)
      worldStep(w, STEP)
      t = t + STEP
    end
    p.forceInput.move, p.forceInput.jump = 0, false
  end
  local function onPlate(c, pl) return math.abs((c.y + c.h) - pl.y) < 1.5 and c.x < pl.x + pl.w and c.x + c.w > pl.x end
  local function puzzle(li, n)
    local list = bots(n)
    local w = makeWorld(Levels.list[li].build(n), list)
    run(w, 0.5)
    return w, list
  end

  -- L23 Doorstop
  for _, n in ipairs({ 2, 8 }) do
    local w, list = puzzle(23, n)
    local pl, gate, c = w.plates[1], w.gates[1], w.crates[1]
    -- the wrong way: hold the button, then run for the gate
    hold(list[1], pl)
    run(w, 1)
    check(("L23 n=%d holding the button opens the gate"):format(n), gate.open == 1)
    botRun(w, list[1], 4)
    check(("L23 n=%d the holder can't run through before it shuts"):format(n), list[1].x + PW <= gate.x + 1 and gate.open == 0,
      ("x %.0f gate %.0f open %.2f"):format(list[1].x, gate.x, gate.open))
    -- the right way: knock the crate off its shelf onto the button
    stand(list[1], 8, 14)
    run(w, 0.3)
    walk(w, list[1], -1, 2)
    run(w, 1)
    check(("L23 n=%d crate dropped on the button holds it down"):format(n), onPlate(c, pl) and pl.active and gate.open == 1,
      ("crate %.0f,%.0f count %d"):format(c.x, c.y, pl.count))
    grabKey(w, list[n])
    check(("L23 n=%d everyone gets home"):format(n), botsFinish(w, list, 40))
  end

  -- a closing gate pushes a player out of its doorway (no holding it open)
  do
    local w, list = puzzle(24, 2)
    local b1 = w.gates[1]
    hold(list[1], w.plates[1])
    run(w, 1)
    place(list[2], b1.x, (b1.y0 + b1.fullH) - PH)
    run(w, 0.3)
    walk(w, list[1], -1, 0.6)
    run(w, 1.5)
    local p2 = list[2]
    check("closing gate nudges a player out of the doorway", b1.open == 0 and not overlaps(b1.x, b1.y, b1.w, b1.h, p2.x, p2.y, p2.w, p2.h),
      ("open %.2f x %.0f"):format(b1.open, p2.x))
  end

  -- L24 Red Light
  for _, n in ipairs({ 2, 8 }) do
    local w, list = puzzle(24, n)
    local a, b = w.plateById.a, w.plateById.b
    local blue, red = w.gates[1], w.gates[2]
    check(("L24 n=%d red gate starts open"):format(n), red.open == 1 and blue.open == 0)
    hold(list[1], a)
    run(w, 1)
    check(("L24 n=%d the button opens blue and shuts red"):format(n), blue.open == 1 and red.open == 0)
    walk(w, list[2], 1, 3, function() return list[2].x > blue.x + 80 end)
    grabKey(w, list[2])
    walk(w, list[2], 1, 2)
    check(("L24 n=%d red gate stops you while the button is held"):format(n), list[2].x + PW <= red.x + 1, ("x %.0f"):format(list[2].x))
    walk(w, list[1], -1, 0.6) -- let go of the button
    run(w, 1)
    check(("L24 n=%d letting go opens red and shuts blue"):format(n), red.open == 1 and blue.open == 0)
    walk(w, list[2], 1, 4, function() return list[2].x + PW / 2 > b.x + b.w / 2 end)
    run(w, 1)
    check(("L24 n=%d the far button lets the others through"):format(n), b.active and blue.open == 1)
    for i = 3, n do place(list[i], list[1].x - (i - 1) * 36, list[1].y) end
    for i = 1, n do
      if i ~= 2 then walk(w, list[i], 1, 6, function() return list[i].x > red.x + 60 + (n - i) * 34 end) end
    end
    check(("L24 n=%d the team walks through both gates"):format(n), list[1].x > red.x + 40)
    check(("L24 n=%d everyone gets home"):format(n), botsFinish(w, list, 40))
  end

  -- L25 Step or Stop?
  for _, n in ipairs({ 2, 8 }) do
    local w, list = puzzle(25, n)
    local c, pl, gate = w.crates[1], w.plates[1], w.gates[1]
    local ledgeTop = 10 -- the ledge's top is the bottom of row 10
    -- a stack of two on the floor can't reach the key
    local reached = false
    stand(list[1], 15, 16); list[1].x = 15 * TS - PW - 4
    place(list[2], list[1].x, list[1].y - PH - 6)
    run(w, 0.6)
    list[2].forceInput = { move = 1, jump = true }
    run(w, 1.2, function() if list[2].onGround and onTileTop(list[2], ledgeTop) then reached = true end end)
    list[2].forceInput = { move = 0, jump = false }
    check(("L25 n=%d a stack of two can't reach the key"):format(n), not reached)
    -- push the crate up to the ledge and climb it with a stack
    stand(list[1], 8, 16)
    run(w, 0.4)
    walk(w, list[1], 1, 4, function() return c.x >= 13 * TS - 30 end)
    run(w, 0.3)
    place(list[1], c.x + 10, c.y - PH - 1)
    place(list[2], c.x + 10, c.y - 2 * PH - 8)
    run(w, 0.6)
    list[2].forceInput = { move = 1, jump = true }
    reached = false
    run(w, 1.2, function(t)
      if t > 0.6 then list[2].forceInput.move = 0 end
      if list[2].onGround and onTileTop(list[2], ledgeTop) then reached = true end
    end)
    list[2].forceInput = { move = 0, jump = false }
    check(("L25 n=%d a stack on the crate reaches the key"):format(n), reached, ("crate x %.0f feet %.0f"):format(c.x, list[2].y + list[2].h))
    grabKey(w, list[2])
    -- then the crate goes into the dip, onto the button
    stand(list[2], 3, 16)
    place(list[1], c.x - PW - 2, c.y + c.h - PH)
    run(w, 0.3)
    walk(w, list[1], 1, 5)
    run(w, 1)
    check(("L25 n=%d crate in the dip holds the button"):format(n), onPlate(c, pl) and pl.active and gate.open == 1,
      ("crate %.0f,%.0f"):format(c.x, c.y))
    for i = 3, n do stand(list[i], 18 + i, 16) end
    check(("L25 n=%d everyone gets home"):format(n), botsFinish(w, list, 40))
  end

  -- L26 Extra Passenger
  for _, n in ipairs({ 2, 8 }) do
    local w, list = puzzle(26, n)
    local L, c, pl, gate = w.lifts[1], w.crates[1], w.plates[1], w.gates[1]
    for i, p in ipairs(list) do place(p, L.x + 4 + ((i - 1) % 4) * 34, L.y - PH * (math.floor((i - 1) / 4) + 1) - 4) end
    run(w, 2)
    check(("L26 n=%d the whole team alone can't work the lift"):format(n), L.y == L.y0, ("count %d need %d"):format(L.count, L.need))
    for i, p in ipairs(list) do stand(p, 1 + i, 16) end
    run(w, 0.5)
    -- knock the crate off the high shelf and push it onto the lift
    stand(list[1], 9, 13)
    run(w, 0.3)
    walk(w, list[1], 1, 2, function() return c.y > 450 end)
    run(w, 1)
    place(list[1], c.x - PW - 2, c.y + c.h - PH)
    run(w, 0.3)
    walk(w, list[1], 1, 5)
    run(w, 0.5)
    local ok = #cratesOn(w, L) == 1
    check(("L26 n=%d crate pushed onto the lift"):format(n), ok, ("crate %.0f,%.0f"):format(c.x, c.y))
    for i, p in ipairs(list) do place(p, L.x + 4, c.y - (PH + 2) * i) end
    run(w, 6)
    check(("L26 n=%d the crate counts as a rider and the lift goes up"):format(n), L.parked and math.abs(L.y - L.y1) < 0.5, ("y %.0f count %d"):format(L.y, L.count))
    -- step off, then push the crate along the top into the dip
    for i = 2, n do stand(list[i], 34 + i, 9) end
    place(list[1], c.x - PW - 2, c.y + c.h - PH)
    run(w, 0.3)
    walk(w, list[1], 1, 4)
    run(w, 1)
    check(("L26 n=%d the lift stays up after everyone gets off"):format(n), math.abs(L.y - L.y1) < 0.5)
    check(("L26 n=%d crate in the dip holds the button"):format(n), onPlate(c, pl) and pl.active and gate.open == 1,
      ("crate %.0f,%.0f"):format(c.x, c.y))
    grabKey(w, list[2])
    check(("L26 n=%d everyone gets home"):format(n), botsFinish(w, list, 40))
  end

  -- L27 Think Tank
  for _, n in ipairs({ 2, 8 }) do
    local w, list = puzzle(27, n)
    local a, b = w.plateById.a, w.plateById.b
    local blue, red, L, c = w.gates[1], w.gates[2], w.lifts[1], w.crates[1]
    -- the wrong way: knock the crate onto the first button and leave it there
    do
      local w2, l2 = puzzle(27, n)
      local c2 = w2.crates[1]
      place(l2[1], 5, (14 - 1) * TS - PH)
      run(w2, 0.3)
      walk(w2, l2[1], 1, 2, function() return c2.x >= 4 * TS end)
      run(w2, 1.5)
      check(("L27 n=%d crate left on the first button keeps the red gate shut"):format(n),
        onPlate(c2, w2.plateById.a) and w2.gates[2].open == 0, ("crate %.0f,%.0f"):format(c2.x, c2.y))
    end
    -- hold the first button so one buddy gets through blue
    hold(list[1], a)
    for i = 2, n do stand(list[i], 17 - i, 16) end
    run(w, 1)
    walk(w, list[2], 1, 4, function() return list[2].x > blue.x + 80 end)
    check(("L27 n=%d red stays shut while the first button is held"):format(n), red.open == 0 and list[2].x + PW <= red.x + 1)
    -- let go: red opens, so the buddy can reach the far button, which keeps blue open
    walk(w, list[1], 1, 0.5)
    run(w, 1)
    walk(w, list[2], 1, 6, function() return list[2].x + PW / 2 > b.x + b.w / 2 end)
    run(w, 1)
    check(("L27 n=%d the far button keeps blue open with red open too"):format(n), b.active and blue.open == 1 and red.open == 1)
    -- (a bigger team follows the first buddy through and waits past the lift)
    for i = 3, n do place(list[i], (42 + (i % 3)) * TS + 5, 15 * TS - PH - math.floor((i - 3) / 3) * (PH + 2)) end
    run(w, 0.5)
    -- bring the crate down, across both gates and onto the lift
    place(list[1], 5, (14 - 1) * TS - PH)
    run(w, 0.3)
    walk(w, list[1], 1, 14, function() return c.x >= L.x + 10 end)
    run(w, 0.5)
    check(("L27 n=%d crate pushed through both gates onto the lift"):format(n), #cratesOn(w, L) == 1, ("crate %.0f,%.0f"):format(c.x, c.y))
    for i, p in ipairs(list) do place(p, L.x + L.w - PW - 4, L.y - (PH + 2) * i) end
    run(w, 6)
    check(("L27 n=%d everyone plus the crate takes the lift up"):format(n), L.parked, ("y %.0f count %d"):format(L.y, L.count))
    grabKey(w, list[1])
    check(("L27 n=%d everyone gets home"):format(n), botsFinish(w, list, 40))
  end

  -- 18. every moving-platform hop, scripted, with the platform held where it lines up
  local function hold(m, pos) m.pos = pos; m.pause = 99; m.dir = 1 end
  local function hopTest(name, li, setup, secs, goal)
    local list = bots(1)
    local w = makeWorld(Levels.list[li].build(1), list)
    w.lifts, w.gates = {}, {}
    w.scroll = nil
    local p = list[1]
    setup(w, p)
    run(w, 0.3)
    local dir = goal.dir or 1
    p.forceInput = { move = dir, jump = goal.jump ~= false }
    local landed = false
    run(w, secs, function(t)
      if goal.stopX and ((dir > 0 and p.x > goal.stopX) or (dir < 0 and p.x < goal.stopX)) then p.forceInput.move = 0 end
      if p.inWorld and p.onGround and onTileTop(p, goal.row) and ((dir > 0 and p.x > goal.minX) or (dir < 0 and p.x < goal.maxX)) then landed = true end
    end)
    check(name, landed, ("x %.0f feet %.0f"):format(p.x, p.y + p.h))
  end
  local function onEnd(m, p) p.x = m.x + m.w - PW - 4; p.y = m.y - PH - 1 end
  hopTest("L8 raft 1 to the island", 8, function(w, p) local m = w.movers[1]; hold(m, 320); worldStep(w, STEP); onEnd(m, p) end,
    1.2, { row = 13, minX = 960, stopX = 990 })
  hopTest("L8 raft 2 to the second island", 8, function(w, p) local m = w.movers[2]; hold(m, 320); worldStep(w, STEP); onEnd(m, p) end,
    1.2, { row = 12, minX = 1600, stopX = 1620 })
  do -- walking off the first island drops you onto raft 2 when it's there
    local list = bots(1)
    local w = makeWorld(Levels.list[8].build(1), list)
    local m = w.movers[2]; hold(m, 0); worldStep(w, STEP)
    local p = list[1]
    p.x = 27 * TS; p.y = 13 * TS - PH
    run(w, 0.3)
    p.forceInput = { move = 1, jump = false }
    run(w, 0.6, function() if p.x > m.x + 20 then p.forceInput.move = 0 end end)
    check("L8 step from the island onto raft 2", p.supportRef == m, ("x %.0f"):format(p.x))
  end
  hopTest("L12 shelf onto the sliding platform", 12, function(w, p) hold(w.movers[1], 0); worldStep(w, STEP); p.x = 29 * TS + 5; p.y = 9 * TS - PH end,
    1.0, { row = 9, minX = 1200, stopX = 1230 })
  hopTest("L12 sliding platform to the rising one", 12, function(w, p)
    hold(w.movers[1], 240); hold(w.movers[2], 200); worldStep(w, STEP); onEnd(w.movers[1], p) end,
    1.2, { row = 7, minX = 1600, stopX = 1640 })
  hopTest("L12 rising platform to the far ledge", 12, function(w, p) local m = w.movers[2]; hold(m, 200); worldStep(w, STEP); onEnd(m, p) end,
    1.2, { row = 7, minX = 1760, stopX = 1790 })
  hopTest("L13 platform to the far ice", 13, function(w, p) local m = w.movers[1]; hold(m, 280); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 15, minX = 1840, stopX = 1845 })
  hopTest("L14 platform over the big pit", 14, function(w, p) local m = w.movers[1]; hold(m, 200); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 15, minX = 2680, stopX = 2690 })
  hopTest("L16 platform to the far ledge", 16, function(w, p) local m = w.movers[1]; hold(m, 280); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 7, minX = 1760, stopX = 1780 })
  hopTest("L18 platform 1 to island A", 18, function(w, p) local m = w.movers[1]; hold(m, 200); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 13, minX = 720, stopX = 730 })
  hopTest("L18 island A onto the rising platform", 18, function(w, p) hold(w.movers[2], 0); worldStep(w, STEP); p.x = 20 * TS + 2; p.y = 13 * TS - PH end,
    1.0, { row = 12, minX = 840, stopX = 850 })
  hopTest("L18 rising platform to island B", 18, function(w, p) local m = w.movers[2]; hold(m, 120); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 9, minX = 960, stopX = 970 })
  hopTest("L18 platform 3 to island C", 18, function(w, p) local m = w.movers[3]; hold(m, 280); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 11, minX = 1480, stopX = 1490 })
  hopTest("L18 platform 4 to the far floor", 18, function(w, p) local m = w.movers[4]; hold(m, 360); worldStep(w, STEP); onEnd(m, p) end,
    1.2, { row = 15, minX = 2160, stopX = 2170 })
  hopTest("L19 ground to the first step", 19, function(w, p) p.x = 11 * TS - 60; p.y = 27 * TS - PH end,
    1.0, { row = 25, minX = 440, stopX = 470 })
  hopTest("L19 first step to the second", 19, function(w, p) p.x = 17 * TS - PW - 2; p.y = 25 * TS - PH end,
    1.0, { row = 23, minX = 760, stopX = 780 })
  hopTest("L19 second step to the third", 19, function(w, p) p.x = 25 * TS - PW - 2; p.y = 23 * TS - PH end,
    1.0, { row = 21, minX = 1080, stopX = 1100 })
  do -- the spring on the third step bounces you up to the ledge on the right
    local list = bots(1)
    local w = makeWorld(Levels.list[19].build(1), list)
    hold(w.movers[1], 160)
    local s, p = w.springs[1], list[1]
    p.x = s.x + 1; p.y = s.y - PH - 30
    local landed = false
    run(w, 2.0, function(t)
      p.forceInput = { move = (t > 0.2 and p.x < 1410) and 1 or 0, jump = false }
      if p.onGround and onTileTop(p, 14) and p.x >= 1400 then landed = true end
    end)
    check("L19 spring up to the right-hand ledge", landed, ("x %.0f feet %.0f"):format(p.x, p.y + p.h))
  end
  hopTest("L19 rising platform onto the icy shelf", 19, function(w, p)
    local m = w.movers[1]; hold(m, 160); worldStep(w, STEP); p.x = m.x + 4; p.y = m.y - PH - 1 end,
    1.0, { row = 10, maxX = 1250, stopX = 1250, dir = -1, jump = false })
  hopTest("L19 icy shelf to the goal shelf", 19, function(w, p) p.x = 20 * TS + 4; p.y = 10 * TS - PH end,
    1.0, { row = 10, maxX = 690, stopX = 690, dir = -1 })
  hopTest("L20 platform to the far ice", 20, function(w, p) local m = w.movers[1]; hold(m, 200); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 15, minX = 2120, stopX = 2125 })
  hopTest("L21 platform to the far floor", 21, function(w, p) local m = w.movers[1]; hold(m, 200); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 15, minX = 2080, stopX = 2090 })
  hopTest("L22 platform to the far side", 22, function(w, p) local m = w.movers[1]; hold(m, 280); worldStep(w, STEP); onEnd(m, p) end,
    1.0, { row = 9, minX = 2480, stopX = 2490 })

  -- 11. disconnect and takeover
  do
    local list = bots(3)
    G.world = makeWorld(Levels.list[1].build(3), list)
    G.state = "play"
    list[2].connected = false
    run(G.world, 0.5)
    check("disconnected player stays in world frozen", list[2].inWorld)
    local p = addPlayer({ kind = "fake" })
    check("free controller takes over dropped slot", p == list[2] and list[2].connected)
  end

  -- 18. menu flow with the keyboard: join, change buddy, level select, play, pause, back
  do
    for i = 1, MAX_PLAYERS do G.slots[i] = nil end
    enterLobby()
    love.keypressed("space"); love.keypressed("up")
    local k1 = slotForKb(1)
    check("keyboard players join", connectedCount() == 2 and k1 ~= nil)
    local c0, col0 = k1.char, k1.color
    love.keypressed("z"); love.keypressed("x")
    check("buddy and colour change", k1.char ~= c0 and k1.color ~= col0 and Save.chars[1] == k1.char)
    love.keypressed("return")
    check("start opens level select", G.state == "levels")
    love.keypressed("right")
    love.keypressed("return")
    check("locked level can't be picked", G.state == "levels")
    love.keypressed("left")
    love.keypressed("return")
    check("level 1 starts", G.state == "play" and G.levelIndex == 1)
    love.update(0.1)
    love.keypressed("escape")
    check("escape pauses", G.paused)
    love.keypressed("backspace")
    check("pause menu goes back to level select", G.state == "levels" and not G.paused)
    love.keypressed("escape")
    check("escape goes back to the lobby", G.state == "lobby")
  end

  for _, r in ipairs(results) do print(r) end
  print(("SELFTEST: %d checks, %d failures"):format(#results, failures))
  G.selftestFailures = failures

  -- screenshots: lobby with 8 players, then each level with 8 wandering bots
  local shots = { "lobby", "levels" }
  for i = 1, #Levels.list do shots[#shots + 1] = i end
  shots[#shots + 1] = "pause"
  shots[#shots + 1] = "finale"
  G.shotQueue = shots
  G.shotFrame = 0
end

local baseUpdate = love.update
function love.update(dt)
  if not G.selftest then return baseUpdate(dt) end
  if not G.shotQueue then return end
  G.shotFrame = G.shotFrame + 1
  if G.shotFrame == 1 then
    local s = G.shotQueue[1]
    if not s then
      love.event.quit(G.selftestFailures > 0 and 1 or 0)
      return
    end
    for i = 1, MAX_PLAYERS do
      local p = newPlayer(i, { kind = "fake" })
      p.forceInput = { move = 0, jump = false }
      G.slots[i] = p
    end
    G.paused = false
    if s == "lobby" then enterLobby()
    elseif s == "levels" then enterLobby(); Save.unlocked = 8; G.state = "levels"; G.cursor = 6
    elseif s == "pause" then startLevel(2); G.paused = true
    elseif s == "finale" then enterLobby(); G.state = "finale"; G.runTime = 312
    else startLevel(s) end
    G.toasts = {}
    if s ~= "levels" then toast("Controller connected: Xbox Wireless Controller", { 0.6, 1, 0.6 }) end
  end
  -- wander the bots a little so the shot looks alive
  if G.world and not G.paused then
    for _, p in ipairs(G.world.players) do
      p.forceInput.move = (math.floor(G.time * 0.7 + p.slot) % 3) - 1
      p.forceInput.jump = math.random() < 0.05
    end
    baseUpdate(1 / 60)
  end
  if G.shotFrame == 90 then
    local s = G.shotQueue[1]
    love.graphics.captureScreenshot(function(img)
      img:encode("png", "shot_" .. tostring(s) .. ".png")
    end)
  end
  if G.shotFrame >= 95 then
    table.remove(G.shotQueue, 1)
    G.shotFrame = 0
  end
end
