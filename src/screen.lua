-- Resolução lógica fixa (800x360) escalada para a janela, sem distorção
local Screen = { W = 800, H = 360, scale = 1, ox = 0, oy = 0 }

function Screen.update()
  local w, h = love.graphics.getDimensions()
  Screen.scale = math.min(w / Screen.W, h / Screen.H)
  Screen.ox = (w - Screen.W * Screen.scale) / 2
  Screen.oy = (h - Screen.H * Screen.scale) / 2
end

function Screen.toLogical(x, y)
  return (x - Screen.ox) / Screen.scale, (y - Screen.oy) / Screen.scale
end

function Screen.begin()
  love.graphics.push()
  love.graphics.translate(Screen.ox, Screen.oy)
  love.graphics.scale(Screen.scale)
end

function Screen.finish()
  love.graphics.setScissor()
  love.graphics.pop()
end

-- Scissor em coordenadas lógicas (o scissor do LÖVE ignora transformações)
function Screen.scissor(x, y, w, h)
  if not x then
    love.graphics.setScissor()
    return
  end
  local s = Screen.scale
  love.graphics.setScissor(
    math.floor(x * s + Screen.ox), math.floor(y * s + Screen.oy),
    math.ceil(w * s), math.ceil(h * s))
end

return Screen
