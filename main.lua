-- Hidden Item Sparkles
--
-- Draws a blinking sparkle on every hidden item (and, optionally, hidden
-- Game Corner coins) that has not been picked up yet. Purely visual: it
-- reads the same tables OverworldState:tryHiddenObject() uses
--   Game.data.field.hiddenItems[mapId] / hiddenCoins[mapId] = { {x, y, ...} }
--   Game.save.hiddenTaken["<mapId>_<x>_<y>"] = true once collected
-- and never changes the save, collision, items or scripts.
--
-- Three views, one marker:
--   flat 2D  drawn at the end of OverworldState:drawWorld(), into the world
--            canvas, so the game's palette colors it like everything else.
--   TILT     the same draw: when drawWorld returns the engine has switched
--            back to the ground canvas, which it then projects as the tilted
--            floor, so the sparkle lies on the ground like dust or Cut.
--   3D mods  (render pipelines such as Dramaless Shape) added to ctx.drawFx,
--            the hook the engine gives pipelines for its own field effects,
--            so the sparkle is anchored through the pipeline's own camera.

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

  local HOTKEY = "h"
  local CELL = 16
  local hiddenForSession = false
  local failed = false
  local pipelineDrew = false   -- did a 3D pipeline render this frame's world?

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

  -- DMG-shade colors for anything the game will palette-map (its shade remap
  -- reads the red channel: white -> lightest, black -> darkest); real colors
  -- where the world keeps true color (ADVANCED).
  local DMG = { W = { 1, 1, 1, 1 }, B = { 0, 0, 0, 1 } }
  local GOLD = { W = { 1, 0.96, 0.55, 1 }, B = { 0.45, 0.25, 0.05, 1 } }

  local function trueColorWorld()
    if type(PaletteFX.honorsTrueColor) ~= "function" then return false end
    local ok, honors = pcall(PaletteFX.honorsTrueColor)
    return ok and honors == true
  end

  local function frame()
    return (math.floor(love.timer.getTime() * 2.5) % 2 == 0) and BIG or SMALL
  end

  local function stamp(pattern, palette, x, y)
    for _, p in ipairs(pattern) do
      love.graphics.setColor(palette[p[3]])
      love.graphics.rectangle("fill", x + p[1], y + p[2], 1, 1)
    end
  end

  -- ------- which cells to mark, in current-map world pixels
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

  -- every uncollected spot on this map and the connected maps drawn with it;
  -- nil when nothing should be drawn at all
  local function spotsFor(state)
    if hiddenForSession or mod.options:get("enabled") == false then return nil end
    local data, save = Game.data, Game.save
    local field = data and data.field
    local map = state and state.map
    if not (field and save and map and map.id and state.camera) then return nil end
    -- a battle drawn over the map (BATTLE BG "world") is not the overworld
    if Game.stack and Game.worldBgBattleInStack
       and Game.worldBgBattleInStack(Game.stack) then return nil end
    local taken = save.hiddenTaken or {}
    local includeCoins = mod.options:get("coins") ~= false
    local spots = {}
    collect(field, map.id, includeCoins, taken, 0, 0, spots)
    -- connected maps visible across a route seam sit at their offset
    for _, nb in ipairs(state.neighbors or {}) do
      if nb.map and nb.map.id then
        collect(field, nb.map.id, includeCoins, taken, nb.ox or 0, nb.oy or 0, spots)
      end
    end
    if #spots == 0 then return nil end
    return spots
  end

  -- run a draw with color and shader restored afterwards, whatever happens
  local function guarded(fn)
    local r, g, b, a = love.graphics.getColor()
    local shader = love.graphics.getShader()
    local ok, err = pcall(fn)
    love.graphics.setColor(r, g, b, a)
    love.graphics.setShader(shader)
    if not ok then error(err, 0) end
  end

  -- ------- flat 2D and TILT: into the world (ground) canvas
  local function drawFlat(state)
    local spots = spotsFor(state)
    if not spots or not Game.renderer then return end
    local cam = state.camera
    local vw, vh = Game.renderer:worldViewSize()
    local pattern = frame()
    local trueColor = trueColorWorld()
    local palette = trueColor and GOLD or DMG
    guarded(function()
      love.graphics.setShader()
      for i = 1, #spots, 2 do
        local x = math.floor(spots[i] - cam.x) + INSET
        local y = math.floor(spots[i + 1] - cam.y) + INSET
        if x > -CELL and y > -CELL and x < vw and y < vh then
          if trueColor and PaletteFX.markTrueColor then
            PaletteFX.markTrueColor(x, y, SIZE, SIZE)
          end
          stamp(pattern, palette, x, y)
        end
      end
    end)
  end

  -- ------- 3D pipelines: projected like the engine's own field FX
  -- project(wx, wy) maps a world point to canvas pixels (nil behind the
  -- camera); scale is canvas pixels per world pixel. Mirrors ctx.drawFx's own
  -- `at` helper: the flat draw is slid from its cell centre onto the
  -- projected point and kept at its authored, unscaled-by-depth size.
  local function drawProjected(ctx, project, scale)
    local state = ctx.state
    local spots = spotsFor(state)
    if not spots then return end
    scale = scale or ctx.scale or 1
    local colors = type(ctx.spriteColors) == "function" and ctx.spriteColors() or nil
    local shader = colors and PaletteFX.shader and PaletteFX.shader() or nil
    local palette = shader and DMG or GOLD
    local pattern = frame()
    local mirror = OverworldState.withOverrideMirror or function(f) return f() end
    guarded(function()
      if shader then
        PaletteFX.sendColors(shader, colors)
        love.graphics.setShader(shader)
      else
        love.graphics.setShader()
      end
      mirror(function()
        for i = 1, #spots, 2 do
          local cx, cy = spots[i] + CELL / 2, spots[i + 1] + CELL / 2
          local sx, sy = project(cx, cy)
          if sx then
            love.graphics.push()
            love.graphics.scale(scale, scale)
            love.graphics.translate(sx / scale - SIZE / 2, sy / scale - SIZE / 2)
            stamp(pattern, palette, 0, 0)
            love.graphics.pop()
          end
        end
      end)
    end)
  end

  local function report(err)
    failed = true   -- never take the frame down; log once and stand aside
    mod.log:error("sparkles disabled after a draw error: %s", tostring(err))
  end

  -- ------- hooks (idempotent across hot reloads)
  local originalDrawWorld = OverworldState.__hiddenSparklesDrawWorld or OverworldState.drawWorld
  OverworldState.__hiddenSparklesDrawWorld = originalDrawWorld
  OverworldState.drawWorld = function(self, ...)
    pipelineDrew = false
    originalDrawWorld(self, ...)
    -- when a pipeline rendered the world it drew the sparkles through
    -- drawFx; when it declined the frame the engine fell back to flat/tilt
    if failed or pipelineDrew then return end
    local ok, err = pcall(drawFlat, self)
    if not ok then report(err) end
  end

  local originalPipelineDraw = Pipelines.__hiddenSparklesDrawWorld or Pipelines.drawWorld
  Pipelines.__hiddenSparklesDrawWorld = originalPipelineDraw
  Pipelines.drawWorld = function(id, ctx, ...)
    if type(ctx) == "table" and type(ctx.drawFx) == "function" then
      local innerDrawFx = ctx.drawFx
      ctx.drawFx = function(project, scale, ...)
        local result = innerDrawFx(project, scale, ...)
        if not failed and type(project) == "function" then
          local ok, err = pcall(drawProjected, ctx, project, scale)
          if not ok then report(err) end
        end
        return result
      end
    end
    local canvas = originalPipelineDraw(id, ctx, ...)
    if canvas ~= nil then pipelineDrew = true end
    return canvas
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
