-- Paleta, cor atual, botão RGB e histórico de cores recentes
local Buttons = require("src.ui.buttons")
local Project = require("src.data.project")

local Palette = {}
Palette.__index = Palette

Palette.MAX_RECENTS = 24
local SHOWN = 6 -- as demais aparecem no painel "Paleta"

local function inside(c, x, y)
  return x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h
end

function Palette.new(ed, r)
  local self = setmetatable({ ed = ed }, Palette)
  self.cells = {}
  for i = 1, 16 do
    local col, row = (i - 1) % 8, math.floor((i - 1) / 8)
    self.cells[i] = { x = r.x + col * 30, y = r.y + row * 30, w = 28, h = 28 }
  end
  self.swatch = { x = r.x, y = r.y + 64, w = 28, h = 28 }
  self.recentCells = {}
  for i = 1, SHOWN do
    self.recentCells[i] = { x = r.x + 110 + (i - 1) * 22, y = r.y + 64, w = 20, h = 28 }
  end
  self.second = { x = r.x + 76, y = r.y + 64, w = 28, h = 28 }
  self.rgb = Buttons.group({
    Buttons.new({ x = r.x + 32, y = r.y + 64, w = 40, h = 28, label = "RGB", onTap = function() ed:openColorPicker() end }),
  })
  return self
end

-- Cores da paleta/recentes valem no toque (resposta imediata)
function Palette:press(id, x, y)
  if self.rgb:press(id, x, y) then return true end
  if inside(self.second, x, y) then self.ed:swapColors(); return true end
  for i, cell in ipairs(self.cells) do
    local c = self.ed.palette[i]
    if inside(cell, x, y) then self.ed:setColor(c[1], c[2], c[3]); return true end
  end
  for i, c in ipairs(self.recentCells) do
    local packed = self.ed.recents[i]
    if packed and inside(c, x, y) then
      self.ed:setColor(Project.unpack(packed))
      return true
    end
  end
  return false
end

function Palette:move(id, x, y) self.rgb:move(id, x, y) end
function Palette:release(id, x, y) self.rgb:release(id, x, y) end

function Palette:draw()
  local ed, t = self.ed, Buttons.theme
  local cur = ed.color
  love.graphics.setLineWidth(1)
  for i, c in ipairs(self.cells) do
    local p = ed.palette[i]
    love.graphics.setColor(p[1] / 255, p[2] / 255, p[3] / 255, 1)
    love.graphics.rectangle("fill", c.x, c.y, c.w, c.h, 3, 3)
    if p[1] == cur.r and p[2] == cur.g and p[3] == cur.b then
      love.graphics.setColor(0, 0, 0, 1)
      love.graphics.setLineWidth(3)
      love.graphics.rectangle("line", c.x, c.y, c.w, c.h, 3, 3)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.setLineWidth(1)
      love.graphics.rectangle("line", c.x, c.y, c.w, c.h, 3, 3)
    end
  end

  local s = self.swatch
  love.graphics.setColor(cur.r / 255, cur.g / 255, cur.b / 255, 1)
  love.graphics.rectangle("fill", s.x, s.y, s.w, s.h, 3, 3)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.rectangle("line", s.x, s.y, s.w, s.h, 3, 3)

  self.rgb:draw()
  local q, sec = self.second, ed.secondary
  love.graphics.setColor(sec.r / 255, sec.g / 255, sec.b / 255, 1)
  love.graphics.rectangle("fill", q.x, q.y, q.w, q.h, 3, 3)
  love.graphics.setColor(t.border)
  love.graphics.rectangle("line", q.x, q.y, q.w, q.h, 3, 3)
  love.graphics.setColor(0, 0, 0, 0.6)
  love.graphics.rectangle("fill", q.x + 4, q.y + 7, 20, 14)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.printf("<>", q.x, q.y + 7, q.w, "center")

  for i, c in ipairs(self.recentCells) do
    local packed = ed.recents[i]
    if packed then
      local r, g, b = Project.unpack(packed)
      love.graphics.setColor(r / 255, g / 255, b / 255, 1)
      love.graphics.rectangle("fill", c.x, c.y, c.w, c.h, 3, 3)
    else
      love.graphics.setColor(t.pad)
      love.graphics.rectangle("fill", c.x, c.y, c.w, c.h, 3, 3)
    end
    love.graphics.setColor(t.border)
    love.graphics.rectangle("line", c.x, c.y, c.w, c.h, 3, 3)
  end
end

return Palette
