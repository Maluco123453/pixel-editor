-- Visão do desenho: zoom, pan, centralização e render sem suavização
local Zoom = require("src.canvas.zoom")
local Grid = require("src.canvas.grid")
local Screen = require("src.screen")

local Canvas = {}
Canvas.__index = Canvas

Canvas.BACKGROUNDS = {
  { name = "xadrez claro", cell = 1, a = 0.80, b = 0.64 },
  { name = "xadrez escuro", cell = 1, a = 0.28, b = 0.20 },
  { name = "xadrez grande", cell = 4, a = 0.80, b = 0.64 },
  { name = "magenta", cell = 1, a = { 1, 0, 1 }, b = { 1, 0, 1 } },
}

local MARGIN = 48 -- quanto da borda da imagem pode passar da área ao dar pan

function Canvas.new(x, y, w, h)
  return setmetatable({ x = x, y = y, w = w, h = h, zoom = 1, ox = 0, oy = 0 }, Canvas)
end

function Canvas:contains(px, py)
  return px >= self.x and px < self.x + self.w and py >= self.y and py < self.y + self.h
end

function Canvas:setProject(p)
  self.project = p
  self.background = self.background or 1
  self:makeChecker()
  self:fit()
end

-- fundo que mostra a transparência (uma textura do tamanho do desenho)
function Canvas:makeChecker()
  local p, s = self.project, Canvas.BACKGROUNDS[self.background]
  local d = love.image.newImageData(p.w, p.h)
  for y = 0, p.h - 1 do
    for x = 0, p.w - 1 do
      local v = ((math.floor(x / s.cell) + math.floor(y / s.cell)) % 2 == 0) and s.a or s.b
      if type(v) == "table" then d:setPixel(x, y, v[1], v[2], v[3], 1)
      else d:setPixel(x, y, v, v, v, 1) end
    end
  end
  self.checker = love.graphics.newImage(d)
  self.checker:setFilter("nearest", "nearest")
end

function Canvas:cycleBackground()
  self.background = self.background % #Canvas.BACKGROUNDS + 1
  self:makeChecker()
end

-- Centraliza o eixo se a imagem cabe; senão limita o deslocamento
function Canvas:clamp()
  local p = self.project
  local iw, ih = p.w * self.zoom, p.h * self.zoom
  if iw <= self.w then
    self.ox = (self.w - iw) / 2
  else
    self.ox = math.max(self.w - iw - MARGIN, math.min(MARGIN, self.ox))
  end
  if ih <= self.h then
    self.oy = (self.h - ih) / 2
  else
    self.oy = math.max(self.h - ih - MARGIN, math.min(MARGIN, self.oy))
  end
end

function Canvas:center()
  local p = self.project
  self.ox = (self.w - p.w * self.zoom) / 2
  self.oy = (self.h - p.h * self.zoom) / 2
  self:clamp()
end

function Canvas:fit()
  local p = self.project
  self.zoom = Zoom.fit(self.w - 12, self.h - 12, p.w, p.h)
  self:center()
end

function Canvas:pan(dx, dy)
  self.ox = self.ox + dx
  self.oy = self.oy + dy
  self:clamp()
end

-- Muda o zoom mantendo o ponto (ax, ay) da tela fixo sobre a mesma parte da imagem
function Canvas:zoomBy(dir, ax, ay)
  local nz = Zoom.step(self.zoom, dir)
  if nz == self.zoom then return end
  ax = ax or (self.x + self.w / 2)
  ay = ay or (self.y + self.h / 2)
  local ix, iy = self:toImage(ax, ay)
  self.zoom = nz
  self.ox = (ax - self.x) - ix * nz
  self.oy = (ay - self.y) - iy * nz
  self:clamp()
end

-- Tela (lógica) <-> coordenadas da imagem (float; floor = pixel)
function Canvas:toImage(sx, sy)
  return (sx - self.x - self.ox) / self.zoom, (sy - self.y - self.oy) / self.zoom
end

function Canvas:toScreen(ix, iy)
  return self.x + self.ox + ix * self.zoom, self.y + self.oy + iy * self.zoom
end

-- Rola a visão para o ponto da imagem não sair da área visível
function Canvas:ensureVisible(ix, iy)
  local m = 28
  local cx, cy = self.ox + ix * self.zoom, self.oy + iy * self.zoom
  if cx < m then self.ox = self.ox + (m - cx) elseif cx > self.w - m then self.ox = self.ox - (cx - (self.w - m)) end
  if cy < m then self.oy = self.oy + (m - cy) elseif cy > self.h - m then self.oy = self.oy - (cy - (self.h - m)) end
  self:clamp()
end

-- overlay() é chamado dentro do recorte da área (usado para desenhar o cursor)
function Canvas:draw(showGrid, overlay)
  local p = self.project
  p:refresh()
  love.graphics.setColor(0.06, 0.07, 0.10, 1)
  love.graphics.rectangle("fill", self.x, self.y, self.w, self.h)

  Screen.scissor(self.x, self.y, self.w, self.h)
  local ix, iy = self.x + self.ox, self.y + self.oy
  local z = self.zoom
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(self.checker, ix, iy, 0, z, z)
  love.graphics.draw(p.image, ix, iy, 0, z, z)
  if showGrid then Grid.draw(self) end
  love.graphics.setColor(0.62, 0.68, 0.85, 1)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", ix - 0.5, iy - 0.5, p.w * z + 1, p.h * z + 1)
  if overlay then overlay() end
  Screen.scissor()
end

return Canvas
