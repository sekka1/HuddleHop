-- Unit tests for src/levels.lua: every level, for every team size, is a
-- well-formed map whose requirements the team can actually meet.
local Levels = require("levels")

local TILES = { ["."] = true, ["#"] = true, ["^"] = true }
local MAX_PLAYERS = 8

local function cell(d, x, row) return d.g[row] and d.g[row][x] end
local function solid(d, x, row) return cell(d, x, row) == "#" end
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
  it("has 12 levels", function()
    assert.are.equal(12, #Levels.list)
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
  it("marks levels 6, 9 and 11 as auto-scrolling", function()
    local scrollers = {}
    for i, entry in ipairs(Levels.list) do if entry.scroll then scrollers[#scrollers + 1] = i end end
    assert.are.same({ 6, 9, 11 }, scrollers)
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
          for _, l in ipairs(d.lifts) do assert.is_true(l.need >= 1 and l.need <= n, label .. ": lift need " .. l.need) end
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
  it("level 2's button and crate need half the team (at least 2)", function()
    for n = 2, MAX_PLAYERS do
      local d = Levels.list[2].build(n)
      local want = math.max(2, math.ceil(n / 2))
      assert.are.equal(want, d.plates[1].need)
      assert.are.equal(want, d.crates[1].need)
    end
  end)
  it("level 4's lift needs everyone", function()
    for n = 2, MAX_PLAYERS do assert.are.equal(n, Levels.list[4].build(n).lifts[1].need) end
  end)
  it("the final level's crate needs everyone", function()
    for n = 2, MAX_PLAYERS do assert.are.equal(n, Levels.list[12].build(n).crates[1].need) end
  end)
end)
