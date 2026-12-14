-- Prévia animada: tocar/pausar, passo a passo e FPS
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")

local Preview = {}
Preview.MAX_FPS = 30

function Preview.new(ed)
  local m = Modals.newModal(ed, 100, 8, 600, 344, "Prévia da animação")
  local p = ed.project
  local images = {}
  for f = 1, p.nframes do images[f] = p:renderFrame(f) end
  m.frame, m.playing, m.time = p.frame, true, 0

  local function step(d) m.playing, m.frame = false, (m.frame - 1 + d) % p.nframes + 1 end
  local function fps(d)
    local v = math.max(1, math.min(Preview.MAX_FPS, p.fps + d))
    if v ~= p.fps then p.fps, ed.modified = v, true end
  end
  function m:update(dt)
    if not self.playing then return end
    self.time = self.time + dt
    while self.time >= 1 / p.fps do
      self.time = self.time - 1 / p.fps
      self.frame = self.frame % p.nframes + 1
    end
  end

  local list = {}
  local function button(i, label, onTap)
    list[#list + 1] = Buttons.new({ x = 112 + (i - 1) * 96, y = 296, w = 90, h = 46, label = label, onTap = onTap })
  end
  button(1, function() return m.playing and "Pausar" or "Tocar" end, function() m.playing = not m.playing end)
  button(2, "Frame <", function() step(-1) end)
  button(3, "Frame >", function() step(1) end)
  button(4, "FPS -", function() fps(-1) end)
  button(5, "FPS +", function() fps(1) end)
  button(6, "Fechar", function() ed:closeModal() end)
  m.group = Buttons.group(list)

  function m:drawContent()
    local z = math.min(560 / p.w, 230 / p.h)
    local x, y = 400 - p.w * z / 2, 42 + (230 - p.h * z) / 2
    love.graphics.setColor(0.72, 0.72, 0.72, 1)
    love.graphics.rectangle("fill", x, y, p.w * z, p.h * z)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(images[self.frame], x, y, 0, z, z)
    love.graphics.setColor(Buttons.theme.text)
    love.graphics.printf("Frame " .. self.frame .. "/" .. p.nframes .. "   -   " .. p.fps .. " FPS", 100, 276, 600, "center")
  end
  return m
end

return Preview
