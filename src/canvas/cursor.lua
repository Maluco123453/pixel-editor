-- Fake cursor: posição em coordenadas da imagem (float), independente do dedo
local Cursor = {}
Cursor.__index = Cursor

function Cursor.new()
  return setmetatable({ x = 0.5, y = 0.5 }, Cursor)
end

function Cursor:reset(w, h)
  self.x, self.y = math.floor(w / 2) + 0.5, math.floor(h / 2) + 0.5
end

function Cursor:pixel()
  return math.floor(self.x), math.floor(self.y)
end

-- dx, dy em pixels de tela; convertidos pelo zoom para pixels da imagem
function Cursor:moveScreen(dx, dy, zoom, w, h)
  self.x = math.max(0, math.min(w - 0.001, self.x + dx / zoom))
  self.y = math.max(0, math.min(h - 0.001, self.y + dy / zoom))
end

-- Contorno preto+branco no pixel alvo e quatro "braços" de mira com folga no centro
function Cursor:draw(view, preview)
  local px, py = self:pixel()
  local sx, sy = view:toScreen(px, py)
  local z = view.zoom
  if preview then
    love.graphics.setColor(preview[1], preview[2], preview[3], 0.6)
    love.graphics.rectangle("fill", sx, sy, z, z)
  end
  local cx, cy = sx + z / 2, sy + z / 2
  local gap, arm = math.max(z / 2 + 2, 4), 10
  for pass = 1, 2 do
    if pass == 1 then
      love.graphics.setColor(0, 0, 0, 0.9)
      love.graphics.setLineWidth(3)
    else
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.setLineWidth(1)
    end
    love.graphics.rectangle("line", sx, sy, z, z)
    love.graphics.line(cx - gap - arm, cy, cx - gap, cy)
    love.graphics.line(cx + gap, cy, cx + gap + arm, cy)
    love.graphics.line(cx, cy - gap - arm, cx, cy - gap)
    love.graphics.line(cx, cy + gap, cx, cy + gap + arm)
  end
  love.graphics.setLineWidth(1)
end

return Cursor
