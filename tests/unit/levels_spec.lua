-- Unit tests for src/levels.lua: every level, for every team size, is a
-- well-formed map whose requirements the team can actually meet.
local Levels = require("levels")

local TILES = { ["."] = true, ["#"] = true, ["~"] = true, ["^"] = true }
local MAX_PLAYERS = 8

local function cell(d, x, row) return d.g[row] and d.g[row][x] end
local function solid(d, x, row) local c = cell(d, x, row); return c == "#" or c == "~" end
local function inBounds(d, x, row) return x >= 1 and x <= d.W and row >= 1 and row <= d.H end

local function checkMap(d, label)
  assert.is_true(d.W > 0 and d.H > 0, label .. ": empty map")
  assert.are.equal(d.H, #d.g, label .. ": wrong number of rows")
  for y = 1, d.H do
    assert.are.equal(d.W, #d.g[y], ("%s: row %d has the wrong width"):format(label, y))
    for x = 1, d.W do
      assert.is_true(TILES[d.g[y][x]] ~= nil, ("%s: unknown tile %q at %d,%d"):format(label, tostring(d.g[y][x]), x, y))
    end
  end
  -- spawn: room for all 8 players side by side (38 px apart, 40 px tiles), on solid ground
  assert.is_table(d.spawn, label .. ": no spawn")
  for i = 0, MAX_PLAYERS - 1 do
    local x = d.spawn.x + i
    assert.is_true(inBounds(d, x, d.spawn.row), label .. ": spawn runs off the map")
    assert.is_false(solid(d, x, d.spawn.row), ("%s: spawn tile %d is inside a wall"):format(label, x))
    assert.are_not.equal("^", cell(d, x, d.spawn.row), label .. ": spikes at the spawn")
    assert.is_true(solid(d, x, d.spawn.row + 1), ("%s: no floor under spawn tile %d"):format(label, x))
  end
end

describe("level list", function()
  it("has 27 levels", function()
    assert.are.equal(27, #Levels.list)
  end)
  it("makes levels 23 to 27 the puzzle levels", function()
    assert.are.equal(23, Levels.PUZZLE_FROM)
  end)
  it("has unique names that match what each level builds", function()
    local seen = {}
    for i, entry in ipairs(Levels.list) do
      assert.is_string(entry.name)
      assert.is_nil(seen[entry.name], "duplicate name " .. entry.name)
      seen[entry.name] = true
      assert.are.equal(entry.name, entry.build(2).name, "level " .. i)
    end
  end)
  it("marks levels 3, 7, 11, 14, 17 and 20 as auto-scrolling", function()
    local scrollers = {}
    for i, entry in ipairs(Levels.list) do if entry.scroll then scrollers[#scrollers + 1] = i end end
    assert.are.same({ 3, 7, 11, 14, 17, 20 }, scrollers)
  end)
  it("scrolls each scrolling level about 10% faster than the one before", function()
    local prev, k = nil, 0
    for _, entry in ipairs(Levels.list) do
      if entry.scroll then
        k = k + 1
        local speed = entry.build(4).scroll
        assert.are.equal(Levels.scrollSpeed(k), speed)
        if prev then
          local ratio = speed / prev
          assert.is_true(ratio > 1.08 and ratio < 1.12, ("speed %d after %d is %.3fx"):format(speed, prev, ratio))
        end
        prev = speed
      end
    end
    assert.are.equal(75, Levels.scrollSpeed(1))
    assert.is_true(prev < 270, "scrolling must stay slower than a running player")
  end)
end)

describe("lobby", function()
  it("is a valid map", function()
    checkMap(Levels.lobby(), "lobby")
  end)
end)

for li, entry in ipairs(Levels.list) do
  describe(("level %d (%s)"):format(li, entry.name), function()
    for n = 1, MAX_PLAYERS do
      it(("builds a valid map for %d player%s"):format(n, n == 1 and "" or "s"), function()
        local d = entry.build(n)
        local label = ("L%d n=%d"):format(li, n)
        checkMap(d, label)

        -- the door stands on the floor, inside the map
        assert.is_table(d.door, label .. ": no door")
        assert.is_true(inBounds(d, d.door.x, d.door.row), label .. ": door off the map")
        assert.is_false(solid(d, d.door.x, d.door.row), label .. ": door inside a wall")
        assert.is_true(solid(d, d.door.x, d.door.row + 1), label .. ": door floats")

        -- scrolling levels have no key (the door is open); every other level has one
        if entry.scroll then
          assert.is_true(type(d.scroll) == "number" and d.scroll > 0, label .. ": scroll speed missing")
          assert.is_nil(d.key, label .. ": scrolling level has a key")
        else
          assert.is_nil(d.scroll, label .. ": unexpected scroll speed")
          assert.is_table(d.key, label .. ": no key")
          assert.is_true(inBounds(d, d.key.x, d.key.row), label .. ": key off the map")
          assert.is_false(solid(d, d.key.x, d.key.row), label .. ": key inside a wall")
        end

        -- buttons have unique ids, and every gate is wired to real buttons
        local ids = {}
        for _, p in ipairs(d.plates) do
          assert.is_nil(ids[p.id], label .. ": duplicate button id " .. tostring(p.id))
          ids[p.id] = true
          assert.is_true(solid(d, p.x, p.row + 1), label .. ": button floats")
        end
        for _, g in ipairs(d.gates) do
          assert.is_true(#g.sources > 0, label .. ": gate with no buttons")
          for _, s in ipairs(g.sources) do
            assert.is_true(ids[s] == true, label .. ": gate wired to missing button " .. tostring(s))
          end
        end

        -- teamwork requirements never ask for more players than the team has
        if n >= 2 then
          for _, p in ipairs(d.plates) do assert.is_true(p.need >= 1 and p.need <= n, label .. ": button need " .. p.need) end
          for _, c in ipairs(d.crates) do assert.is_true(c.need >= 1 and c.need <= n, label .. ": crate need " .. c.need) end
          -- a crate weighs as much as a buddy, so a lift may count on the crates too
          for _, l in ipairs(d.lifts) do assert.is_true(l.need >= 1 and l.need <= n + #d.crates, label .. ": lift need " .. l.need) end
        end

        -- moving platforms, lifts and springs stay on the map
        for _, m in ipairs(d.movers) do
          local x2 = m.x + (m.dx or 0) + m.w - 1
          local row2 = m.row + (m.dy or 0)
          assert.is_true(m.x >= 1 and x2 <= d.W, label .. ": platform slides off the map")
          assert.is_true(row2 >= 1 and row2 <= d.H, label .. ": platform moves off the map")
        end
        for _, l in ipairs(d.lifts) do
          assert.is_true(l.row - l.rise >= 1, label .. ": lift rises off the map")
        end
        for _, s in ipairs(d.springs) do
          assert.is_true(inBounds(d, s.x, s.row), label .. ": spring off the map")
          assert.is_true(solid(d, s.x, s.row + 1), label .. ": spring floats")
        end
      end)
    end

    it("builds a fresh map every time", function()
      local a, b = entry.build(4), entry.build(4)
      assert.are_not.equal(a.g, b.g)
      a.g[1][1] = "#"
      assert.are.equal(".", b.g[1][1])
    end)
  end)
end

describe("team scaling", function()
  it("level 2's buttons and level 4's crate need half the team (at least 2)", function()
    for n = 2, MAX_PLAYERS do
      local want = math.max(2, math.ceil(n / 2))
      assert.are.equal(want, Levels.list[2].build(n).plates[1].need)
      assert.are.equal(want, Levels.list[4].build(n).crates[1].need)
    end
  end)
  it("level 6's lift needs everyone", function()
    for n = 2, MAX_PLAYERS do assert.are.equal(n, Levels.list[6].build(n).lifts[1].need) end
  end)
  it("later crates need the whole team", function()
    for n = 2, MAX_PLAYERS do
      for _, li in ipairs({ 15, 21, 22 }) do assert.are.equal(n, Levels.list[li].build(n).crates[1].need) end
    end
  end)
end)

-- Which game mechanics a level uses.
local function mechanicsOf(entry)
  local d = entry.build(4)
  local m = {}
  if #d.plates > 0 then m.button = true end
  for _, p in ipairs(d.plates) do if not p.latch then m.hold = true end end
  if #d.crates > 0 then m.crate = true end
  if #d.lifts > 0 then m.lift = true end
  if #d.springs > 0 then m.spring = true end
  if #d.movers > 0 then m.mover = true end
  if d.scroll then m.scroll = true end
  if d.crateWeight then m.weight = true end
  for _, g in ipairs(d.gates) do if g.red then m.red = true end end
  for y = 1, d.H do
    for x = 1, d.W do
      if d.g[y][x] == "~" then m.ice = true end
      if d.g[y][x] == "^" then m.spikes = true end
    end
  end
  return m
end

describe("how-to tips", function()
  it("each mechanic is taught once, on the first level that uses it", function()
    local taughtAt = {}
    for i, entry in ipairs(Levels.list) do
      for _, t in ipairs(entry.teaches or {}) do
        assert.is_nil(taughtAt[t], ("%s is taught twice (levels %s and %d)"):format(t, tostring(taughtAt[t]), i))
        taughtAt[t] = i
      end
    end
    local firstUse = {}
    for i, entry in ipairs(Levels.list) do
      for m in pairs(mechanicsOf(entry)) do firstUse[m] = firstUse[m] or i end
    end
    for m, i in pairs(firstUse) do
      assert.are.equal(i, taughtAt[m], ("%s first shows up on level %d"):format(m, i))
    end
  end)
  it("only teaching levels show a hint or signs", function()
    for i, entry in ipairs(Levels.list) do
      local d = entry.build(4)
      if not entry.teaches then
        assert.is_nil(d.hint, "level " .. i .. " has a hint")
        assert.are.equal(0, #d.signs, "level " .. i .. " has signs")
        assert.is_nil(d.scrollIntro, "level " .. i .. " repeats the scrolling intro")
      else
        assert.is_string(d.hint, "level " .. i .. " teaches but has no hint")
      end
    end
  end)
end)

describe("puzzle levels", function()
  for li = Levels.PUZZLE_FROM, #Levels.list do
    local entry = Levels.list[li]
    it(("level %d (%s) can be split up by a team of two"):format(li, entry.name), function()
      for n = 2, MAX_PLAYERS do
        local d = entry.build(n)
        assert.is_nil(d.scroll, "puzzle levels don't scroll")
        -- one buddy (or one crate) is enough for every button and crate, so
        -- the puzzle is about who goes where, never about crowd size
        for _, p in ipairs(d.plates) do assert.are.equal(1, p.need, "button " .. p.id) end
        for _, c in ipairs(d.crates) do assert.are.equal(1, c.need, "crate") end
        -- a lift that wants more riders than the team has needs the crate aboard
        for _, l in ipairs(d.lifts) do
          if l.need > n then
            assert.are.equal(n + 1, l.need)
            assert.is_true(#d.crates >= 1, "lift needs a crate that isn't there")
            assert.is_true(l.stay, "a crate-powered lift must stay up once it gets there")
          end
        end
      end
    end)
  end
  it("red gates are wired to a button", function()
    local any = false
    for _, entry in ipairs(Levels.list) do
      for _, g in ipairs(entry.build(4).gates) do
        if g.red then any = true; assert.is_true(#g.sources > 0) end
      end
    end
    assert.is_true(any, "no level uses a red gate")
  end)
end)
