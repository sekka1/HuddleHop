-- Optional "extended controller mode": asks SDL (the input library LÖVE uses)
-- to read Xbox controllers directly through HIDAPI. Toggled from the lobby;
-- it must be applied here, before the joystick system starts.
local function applyControllerMode()
  pcall(function()
    love.filesystem.setIdentity("huddle_hop")
    if not love.filesystem.getInfo("extended_controllers.txt") then return end
    local ffi = require("ffi")
    ffi.cdef [[int SDL_SetHint(const char *name, const char *value);]]
    local sdl = (ffi.os == "Windows") and ffi.load("SDL2") or ffi.C
    sdl.SDL_SetHint("SDL_JOYSTICK_HIDAPI", "1")
    sdl.SDL_SetHint("SDL_JOYSTICK_HIDAPI_XBOX", "1")
    sdl.SDL_SetHint("SDL_JOYSTICK_HIDAPI_XBOX_ONE", "1")
  end)
end

function love.conf(t)
  t.identity = "huddle_hop"
  t.version = "11.5"
  t.console = false
  t.window.title = "Huddle Hop"
  t.window.width = 1280
  t.window.height = 720
  t.window.minwidth = 640
  t.window.minheight = 360
  t.window.resizable = true
  t.window.vsync = 1
  t.modules.physics = false
  t.modules.video = false
  applyControllerMode()
end
