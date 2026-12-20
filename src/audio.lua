-- Procedurally generated sound effects and a small music loop (no asset files).
local Audio = { src = {}, music = nil, muted = false }
local RATE = 22050

local function gen(dur, fn)
  local n = math.floor(dur * RATE)
  local sd = love.sound.newSoundData(n, RATE, 16, 1)
  for i = 0, n - 1 do
    local v = fn(i / RATE, i / n)
    if v > 1 then v = 1 elseif v < -1 then v = -1 end
    sd:setSample(i, v)
  end
  return sd
end

local function sq(ph, duty) return (ph % 1) < (duty or 0.5) and 1 or -1 end
local function tri(ph) local x = ph % 1; return 4 * math.abs(x - 0.5) - 1 end
local TAU = math.pi * 2

-- frequency sweep helper: integrates phase so pitch glides smoothly
local function sweep(dur, f0, f1, wave, vol, curve)
  local ph = 0
  return gen(dur, function(t, u)
    local f = f0 + (f1 - f0) * (curve and u * u or u)
    ph = ph + f / RATE
    local env = (1 - u) ^ 1.5 * math.min(1, t * 200)
    return wave(ph) * env * vol
  end)
end

local function notes(seq, noteDur, wave, vol)
  local total = #seq * noteDur + 0.25
  return gen(total, function(t)
    local idx = math.floor(t / noteDur) + 1
    local v = 0
    for k = math.max(1, idx - 2), math.min(#seq, idx) do
      local nt = t - (k - 1) * noteDur
      if nt >= 0 then
        local f = seq[k]
        v = v + wave(f * nt) * math.exp(-nt * 7) * math.min(1, nt * 300)
      end
    end
    return v * vol
  end)
end

function Audio.load()
  local s = Audio.src
  local function add(name, sd) s[name] = love.audio.newSource(sd, "static") end
  add("jump", sweep(0.13, 330, 720, function(p) return sq(p, 0.25) end, 0.18))
  add("spring", sweep(0.35, 180, 1100, tri, 0.4, true))
  add("die", sweep(0.4, 520, 90, function(p) return sq(p, 0.5) end, 0.2))
  add("key", notes({ 880, 1175, 1568, 2093 }, 0.07, tri, 0.35))
  add("door", notes({ 392, 523, 659, 784 }, 0.09, tri, 0.4))
  add("plate", notes({ 660, 990 }, 0.06, function(p) return sq(p, 0.3) end, 0.15))
  add("home", notes({ 784, 1047 }, 0.06, tri, 0.3))
  add("join", notes({ 523, 784 }, 0.07, function(p) return sq(p, 0.25) end, 0.18))
  add("leave", notes({ 784, 523 }, 0.07, function(p) return sq(p, 0.25) end, 0.15))
  add("clear", notes({ 523, 659, 784, 1047, 784, 1047, 1319 }, 0.11, tri, 0.4))
  add("disc", notes({ 440, 330, 220 }, 0.1, function(p) return sq(p, 0.5) end, 0.15))
  local nph = 0
  add("land", gen(0.06, function(t, u) nph = nph + 1; return (math.random() * 2 - 1) * (1 - u) * 0.12 end))

  Audio.music = love.audio.newSource(Audio.makeMusic(), "static")
  Audio.music:setLooping(true)
  Audio.music:setVolume(0.32)
end

function Audio.play(name, pitch, vol)
  if Audio.muted then return end
  local s = Audio.src[name]
  if not s then return end
  local c = s:clone()
  c:setPitch(pitch or 1)
  if vol then c:setVolume(vol) end
  c:play()
end

function Audio.startMusic()
  if Audio.music and not Audio.muted and not Audio.music:isPlaying() then Audio.music:play() end
end

function Audio.toggleMute()
  Audio.muted = not Audio.muted
  if Audio.music then
    if Audio.muted then Audio.music:pause() else Audio.music:play() end
  end
  return Audio.muted
end

-- A bouncy 8-bar loop: bass, plucky lead, simple drums.
function Audio.makeMusic()
  local bpm = 132
  local stepDur = 60 / bpm / 4
  local bars = 8
  local steps = bars * 16
  local rng = love.math.newRandomGenerator(7)
  local chords = { 0, 9, 5, 7, 0, 9, 5, 7 }
  local function hz(semi) return 261.63 * 2 ^ (semi / 12) end
  local penta = { 0, 2, 4, 7, 9, 12, 14, 16 }
  local bass, lead, kick, snare, hat = {}, {}, {}, {}, {}
  local motif = {}
  for i = 0, 15 do motif[i] = (rng:random() < 0.55) and penta[rng:random(1, #penta)] or nil end
  for s = 0, steps - 1 do
    local bar = math.floor(s / 16)
    local pos = s % 16
    local root = chords[bar + 1]
    if pos % 2 == 0 and pos ~= 6 and pos ~= 14 then bass[s] = hz(root - 24 + ((pos == 4 or pos == 12) and 12 or 0)) end
    local m = motif[pos]
    if bar % 4 == 3 and pos >= 8 then m = (pos % 2 == 0) and penta[(pos / 2) % #penta + 1] or nil end
    if m then lead[s] = hz(m + 12 + ((root == 9) and -3 or (root == 5 and -1 or 0))) end
    if pos % 4 == 0 then kick[s] = true end
    if pos == 4 or pos == 12 then snare[s] = true end
    if pos % 2 == 1 then hat[s] = true end
  end
  local total = steps * stepDur
  local nrng = love.math.newRandomGenerator(3)
  return gen(total, function(t)
    local s = math.floor(t / stepDur)
    if s >= steps then s = steps - 1 end
    local tt = t - s * stepDur
    local v = 0
    -- bass sustains for two steps
    local b = bass[s] or bass[s - 1]
    if b then
      local bt = bass[s] and tt or tt + stepDur
      v = v + tri(b * bt) * 0.32 * math.exp(-bt * 3)
    end
    local l = lead[s]
    if l then v = v + sq(l * tt, 0.25) * 0.09 * math.exp(-tt * 9) * math.min(1, tt * 400) end
    if kick[s] then
      local f = 150 * math.exp(-tt * 25) + 45
      v = v + math.sin(TAU * f * tt) * 0.5 * math.exp(-tt * 14)
    end
    if snare[s] then v = v + (nrng:random() * 2 - 1) * 0.18 * math.exp(-tt * 22) end
    if hat[s] then v = v + (nrng:random() * 2 - 1) * 0.05 * math.exp(-tt * 60) end
    return v * 0.8
  end)
end

return Audio
