-- Small pure helpers shared by the game. Nothing here touches LÖVE, so the
-- unit tests can load this file with plain Lua (see tests/unit).
local U = {}

-- Do two axis-aligned rectangles overlap? (touching edges don't count)
function U.overlaps(ax, ay, aw, ah, bx, by, bw, bh)
  return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

function U.clamp(v, a, b)
  if v < a then return a elseif v > b then return b end
  return v
end

-- Move v toward t by at most d, without overshooting.
function U.approach(v, t, d)
  if v < t then return math.min(v + d, t) else return math.max(v - d, t) end
end

-- Seconds as m:ss.
function U.fmtTime(t)
  return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60))
end

-- Step through 1..count (wrapping) from current in direction dir (1 or -1)
-- and return the first index that isTaken(index) says is free. Returns
-- current when every other index is taken.
function U.nextFree(current, dir, count, isTaken)
  local c = current
  for _ = 1, count do
    c = (c - 1 + dir) % count + 1
    if not isTaken(c) then return c end
  end
  return current
end

-- Saved progress <-> the text in progress.txt.
-- save = { unlocked, last, allclear, chars = {slot = n}, colors = {slot = n} }
function U.encodeSave(save, maxPlayers)
  local t = { "unlocked=" .. save.unlocked, "last=" .. save.last, "allclear=" .. save.allclear }
  for i = 1, maxPlayers do
    if save.chars[i] then t[#t + 1] = ("char%d=%d"):format(i, save.chars[i]) end
    if save.colors[i] then t[#t + 1] = ("color%d=%d"):format(i, save.colors[i]) end
  end
  return table.concat(t, "\n") .. "\n"
end

-- Unknown keys and junk lines are ignored; levels are clamped so a damaged
-- or hand-edited save can never unlock past the last level.
function U.decodeSave(data, numLevels)
  local s = { unlocked = 1, last = 1, allclear = 0, chars = {}, colors = {} }
  if not data then return s end
  for k, v in data:gmatch("([%w_]+)=(%d+)") do
    v = tonumber(v)
    if k == "unlocked" then s.unlocked = v
    elseif k == "last" then s.last = v
    elseif k == "allclear" then s.allclear = v
    else
      local cs = k:match("^char(%d+)$")
      if cs then s.chars[tonumber(cs)] = v end
      local co = k:match("^color(%d+)$")
      if co then s.colors[tonumber(co)] = v end
    end
  end
  s.unlocked = U.clamp(s.unlocked, 1, numLevels)
  s.last = U.clamp(s.last, 1, s.unlocked)
  return s
end

-- Progress after clearing level i (returns the new unlocked, last, allclear).
function U.afterClear(i, unlocked, allclear, numLevels)
  unlocked = math.max(unlocked, math.min(i + 1, numLevels))
  if i >= numLevels then allclear = 1 end
  return unlocked, math.min(i + 1, numLevels), allclear
end

return U
