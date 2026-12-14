-- Grade de pixels (só aparece com zoom >= 4; linha mais clara a cada 8 pixels)
local Grid = {}

function Grid.draw(view)
  local z = view.zoom
  if z < 4 then return end
  local p = view.project
  local x0, y0 = view.x + view.ox, view.y + view.oy
  local c0 = math.max(0, math.floor((view.x - x0) / z))
  local c1 = math.min(p.w, math.ceil((view.x + view.w - x0) / z))
  local r0 = math.max(0, math.floor((view.y - y0) / z))
  local r1 = math.min(p.h, math.ceil((view.y + view.h - y0) / z))
  local top, bottom = y0 + r0 * z, y0 + r1 * z
  local left, right = x0 + c0 * z, x0 + c1 * z

  love.graphics.setLineWidth(1)
  for c = c0, c1 do
    if c % 8 == 0 then love.graphics.setColor(1, 1, 1, 0.30) else love.graphics.setColor(0, 0, 0, 0.22) end
    love.graphics.line(x0 + c * z, top, x0 + c * z, bottom)
  end
  for r = r0, r1 do
    if r % 8 == 0 then love.graphics.setColor(1, 1, 1, 0.30) else love.graphics.setColor(0, 0, 0, 0.22) end
    love.graphics.line(left, y0 + r * z, right, y0 + r * z)
  end
end

return Grid
