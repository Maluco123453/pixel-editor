-- Operações de pixel compartilhadas pelas ferramentas (tudo registrado no histórico)
local Drawing = {}

function Drawing.begin(ed)
  ed.history:begin(ed.project.pixels, ed.project.frame)
end

function Drawing.plotIndex(ed, i, c)
  local p = ed.project
  local old = p.pixels[i]
  if old == c then return false end
  ed.history:record(i, old, c)
  p:setIndex(i, c)
  return true
end

function Drawing.plot(ed, x, y, c)
  local p = ed.project
  if not p:inBounds(x, y) then return false end
  return Drawing.plotIndex(ed, y * p.w + x + 1, c)
end

-- Bresenham: liga o pixel anterior ao novo para não deixar buracos em traços rápidos
function Drawing.line(ed, x0, y0, x1, y1, c)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    Drawing.plot(ed, x0, y0, c)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

function Drawing.commit(ed)
  if ed.history:commit() then ed.modified = true end
end

-- Fábrica de ferramentas de traço (lápis e borracha só diferem na cor)
function Drawing.strokeTool(def)
  local t = { name = def.name, label = def.label, usesColor = def.usesColor }
  function t.press(ed, x, y)
    Drawing.begin(ed)
    Drawing.plot(ed, x, y, def.color(ed))
  end
  function t.move(ed, x0, y0, x1, y1)
    Drawing.line(ed, x0, y0, x1, y1, def.color(ed))
  end
  function t.release(ed)
    Drawing.commit(ed)
  end
  return t
end

return Drawing
