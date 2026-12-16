-- Hidden Item Sparkles
--
-- Draws a blinking sparkle on every hidden item (and, optionally, hidden
-- Game Corner coins) that has not been picked up yet. Purely visual: it
-- reads the same tables OverworldState:tryHiddenObject() uses
--   Game.data.field.hiddenItems[mapId] / hiddenCoins[mapId] = { {x, y, ...} }
--   Game.save.hiddenTaken["<mapId>_<x>_<y>"] = true once collected
-- and never changes the save, collision, items or scripts.
--
-- It draws at the end of OverworldState:drawWorld(), inside the world pass,
-- so the marker sits on the ground under dialog boxes and menus and is
-- colored by the game's palette like everything else on the map. Only the
-- flat 2D view is supported: with TILT on or a 3D world pipeline active
-- (e.g. Dramaless Shape) the sparkles are simply not drawn.

return function(mod)
  mod.options:define({
    { key = "enabled", label = "SHOW HIDDEN ITEMS", type = "toggle", default = true,
      help = "Mark hidden items you have not found yet. H hides or shows them until the game restarts." },
    { key = "coins", label = "HIDDEN COINS TOO", type = "toggle", default = true,
      help = "Also mark hidden Game Corner coins." },
  })

  local Game = require("src.core.Game")
  local OverworldState = require("src.world.OverworldController")
  local PaletteFX = require("src.render.PaletteFX")
  local Pipelines = require("src.render.Pipelines")
  local Tilt = require("src.render.Tilt")

  local HOTKEY = "h"
  local CELL = 16
  local hiddenForSession = false
  local failed = false

  -- ------- the sparkle: two 7x7 frames, B = outline, W = core
  local function compile(rows)
    local pixels = {}
    for y, row in ipairs(rows) do
      for x = 1, #row do
        local c = row:sub(x, x)
        if c ~= "." then pixels[#pixels + 1] = { x - 1, y - 1, c } end
      end
    end
    return pixels
  end

  local BIG = compile({
    "...B...",
    "..BWB..",
    ".BBWBB.",
    "BWWWWWB",
    ".BBWBB.",
    "..BWB..",
    "...B...",
  })
  local SMALL = compile({
    ".......",
    "...B...",
    "..BWB..",
    ".BWWWB.",
    "..BWB..",
    "...B...",
    ".......",
  })
  local SIZE = 7
  local INSET = math.floor((CELL - SIZE) / 2)

  -- DMG-shade colors for the modes that run the world through the shade
  -- remap (it reads the red channel: white -> lightest, black -> darkest);
  -- real colors for the modes that keep true color (ADVANCED).
  local DMG = { W = { 1, 1, 1, 1 }, B = { 0, 0, 0, 1 } }
  local GOLD = { W = { 1, 0.96, 0.55, 1 }, B = { 0.45, 0.25, 0.05, 1 } }

  local function trueColorWorld()
    if type(PaletteFX.honorsTrueColor) ~= "function" then return false end
    local ok, honors = pcall(PaletteFX.honorsTrueColor)
    return ok and honors == true
  end

  local function collect(field, mapId, includeCoins, taken, ox, oy, out)
    local lists = { field.hiddenItems and field.hiddenItems[mapId] }
    if includeCoins then lists[2] = field.hiddenCoins and field.hiddenCoins[mapId] end
    for i = 1, 2 do
      for _, h in ipairs(lists[i] or {}) do
        if type(h.x) == "number" and type(h.y) == "number"
           and not taken[mapId .. "_" .. h.x .. "_" .. h.y] then
          out[#out + 1] = h.x * CELL + ox
          out[#out + 1] = h.y * CELL + oy
        end
      end
    end
  end

  local function drawMarkers(state)
    if hiddenForSession or mod.options:get("enabled") == false then return end
    if Pipelines.worldPipeline() or Tilt.active() then return end
    local data, save = Game.data, Game.save
    local field = data and data.field
    local map, cam = state.map, state.camera
    if not (field and save and map and map.id and cam and Game.renderer) then return end
    -- a battle drawn over the map (BATTLE BG "world") is not the overworld
    if Game.stack and Game.worldBgBattleInStack
       and Game.worldBgBattleInStack(Game.stack) then return end

    local taken = save.hiddenTaken or {}
    local includeCoins = mod.options:get("coins") ~= false
    local spots = {}
    collect(field, map.id, includeCoins, taken, -cam.x, -cam.y, spots)
    -- connected maps visible across a route seam are drawn at their offset
    for _, nb in ipairs(state.neighbors or {}) do
      if nb.map and nb.map.id then
        collect(field, nb.map.id, includeCoins, taken,
                (nb.ox or 0) - cam.x, (nb.oy or 0) - cam.y, spots)
      end
    end
    if #spots == 0 then return end

    local vw, vh = Game.renderer:worldViewSize()
    local frame = (math.floor(love.timer.getTime() * 2.5) % 2 == 0) and BIG or SMALL
    local trueColor = trueColorWorld()
    local palette = trueColor and GOLD or DMG

    local r, g, b, a = love.graphics.getColor()
    local shader = love.graphics.getShader()
    if shader then love.graphics.setShader() end
    local ok, err = pcall(function()
      for i = 1, #spots, 2 do
        local x = math.floor(spots[i]) + INSET
        local y = math.floor(spots[i + 1]) + INSET
        if x > -CELL and y > -CELL and x < vw and y < vh then
          if trueColor and PaletteFX.markTrueColor then
            PaletteFX.markTrueColor(x, y, SIZE, SIZE)
          end
          for _, p in ipairs(frame) do
            love.graphics.setColor(palette[p[3]])
            love.graphics.rectangle("fill", x + p[1], y + p[2], 1, 1)
          end
        end
      end
    end)
    love.graphics.setColor(r, g, b, a)
    if shader then love.graphics.setShader(shader) end
    if not ok then error(err, 0) end
  end

  -- ------- draw hook (idempotent across hot reloads)
  local originalDrawWorld = OverworldState.__hiddenSparklesDrawWorld or OverworldState.drawWorld
  OverworldState.__hiddenSparklesDrawWorld = originalDrawWorld
  OverworldState.drawWorld = function(self, ...)
    originalDrawWorld(self, ...)
    if failed then return end
    local ok, err = pcall(drawMarkers, self)
    if not ok then
      failed = true   -- never take the frame down; log once and stand aside
      mod.log:error("sparkles disabled after a draw error: %s", tostring(err))
    end
  end

  -- ------- H: hide/show for this session (free-roam overworld only)
  local originalKeypressed = Game.__hiddenSparklesKeypressed or Game.keypressed
  Game.__hiddenSparklesKeypressed = originalKeypressed
  Game.keypressed = function(self, key, ...)
    if key == HOTKEY and mod.options:get("enabled") ~= false then
      local top = self.stack and self.stack:top()
      if top and top.isOverworld and not top.onKeyPressed then
        hiddenForSession = not hiddenForSession
        return
      end
    end
    return originalKeypressed(self, key, ...)
  end
end
