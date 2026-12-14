-- Seleção retangular e movimento da seleção (só na camada ativa)
local Drawing = require("src.canvas.drawing")

local Select = { name = "select", label = "Seleção", action = "SELECIONAR", readOnly = true }

function Select.press(ed, x, y) ed.anchor, ed.dragged = { x, y }, false; ed.selection = nil end

function Select.move(ed, _, _, x, y)
  local a = ed.anchor
  ed.dragged = true
  ed.selection = { x = math.min(a[1], x), y = math.min(a[2], y), w = math.abs(x - a[1]) + 1, h = math.abs(y - a[2]) + 1 }
end

-- toque sem arrastar apenas remove a seleção
function Select.release(ed) if not ed.dragged then ed.selection = nil end end

local Move = { name = "move", label = "Mover sel.", action = "MOVER SELEÇÃO" }

function Move.press(ed, x, y)
  local s, p = ed.selection, ed.project
  if not s then ed:toast("Selecione uma área primeiro") return end
  local px = {}
  for j = 0, s.h - 1 do
    for i = 0, s.w - 1 do px[j * s.w + i + 1] = p:getPixel(s.x + i, s.y + j) end
  end
  ed.float = { from = s, px = px, x = x, y = y, dx = 0, dy = 0 }
  Drawing.begin(ed)
end

-- Reaplica a partir do original a cada passo, então a prévia é o resultado real
function Move.move(ed, _, _, x, y)
  local f, p = ed.float, ed.project
  if not f then return end
  local s = f.from
  local dx = math.max(-s.x, math.min(p.w - s.w - s.x, x - f.x))
  local dy = math.max(-s.y, math.min(p.h - s.h - s.y, y - f.y))
  if dx == f.dx and dy == f.dy then return end
  f.dx, f.dy = dx, dy
  ed.history:rollback(p)
  if dx ~= 0 or dy ~= 0 then
    for j = 0, s.h - 1 do
      for i = 0, s.w - 1 do Drawing.plot(ed, s.x + i, s.y + j, 0) end
    end
    for j = 0, s.h - 1 do
      for i = 0, s.w - 1 do
        local c = f.px[j * s.w + i + 1]
        if c ~= 0 then Drawing.plot(ed, s.x + dx + i, s.y + dy + j, c) end
      end
    end
  end
  ed.selection = { x = s.x + dx, y = s.y + dy, w = s.w, h = s.h }
end

function Move.release(ed)
  local f = ed.float
  ed.float = nil
  if not f then return end
  local a = ed.history.cur
  a.selBefore, a.selAfter = f.from, ed.selection
  Drawing.commit(ed)
end

return { Select, Move }
