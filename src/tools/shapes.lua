-- Formas: segurar DESENHAR marca o início, o trackpad ajusta, soltar aplica.
-- Cada forma é uma lista de faixas horizontais {x, y, largura} (leve para prévia).
local Drawing = require("src.canvas.drawing")

local Shapes = {}

local function add(out, x0, x1, y) out[#out + 1] = { x0, y, x1 - x0 + 1 } end

local function line(x0, y0, x1, y1)
  local out = {}
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    add(out, x0, x0, y0)
    if x0 == x1 and y0 == y1 then return out end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

local function box(x0, y0, x1, y1)
  return math.min(x0, x1), math.min(y0, y1), math.max(x0, x1), math.max(y0, y1)
end

local function rect(fill)
  return function(...)
    local l, t, r, b = box(...)
    local out = {}
    for y = t, b do
      if fill or y == t or y == b then add(out, l, r, y)
      else
        add(out, l, l, y)
        if r > l then add(out, r, r, y) end
      end
    end
    return out
  end
end

local function ellipse(fill)
  return function(...)
    local l, t, r, b = box(...)
    local cx, cy, rx, ry = (l + r + 1) / 2, (t + b + 1) / 2, (r - l + 1) / 2, (b - t + 1) / 2
    local function span(y)
      if y < t or y > b then return nil end
      local d = (y + 0.5 - cy) / ry
      local half = rx * math.sqrt(math.max(0, 1 - d * d))
      local a, z = math.ceil(cx - half - 0.5 - 1e-9), math.floor(cx + half - 0.5 + 1e-9)
      if a > z then a, z = math.floor(cx - 0.5), math.ceil(cx - 0.5) end
      return a, z
    end
    local out = {}
    for y = t, b do
      local a, z = span(y)
      local ua, uz = span(y - 1)
      local da, dz = span(y + 1)
      local ia, iz = 1, 0 -- miolo (vazio)
      if not fill and ua and da then ia, iz = math.max(a + 1, ua, da), math.min(z - 1, uz, dz) end
      if ia > iz then add(out, a, z, y)
      else add(out, a, ia - 1, y); add(out, iz + 1, z, y) end
    end
    return out
  end
end

local function tool(name, label, action, points)
  local t = { name = name, label = label, action = action, usesColor = true }
  local function update(ed, x, y)
    local s = ed.shape
    s.x1, s.y1 = x, y
    s.runs = points(s.x0, s.y0, x, y)
  end
  function t.press(ed, x, y) ed.shape = { x0 = x, y0 = y }; update(ed, x, y) end
  function t.move(ed, _, _, x, y) update(ed, x, y) end
  function t.release(ed)
    local s, c = ed.shape, ed:packedColor()
    ed.shape = nil
    if not s then return end
    Drawing.begin(ed)
    for _, run in ipairs(s.runs) do
      for x = run[1], run[1] + run[3] - 1 do Drawing.plot(ed, x, run[2], c) end
    end
    Drawing.commit(ed)
  end
  Shapes[#Shapes + 1] = t
end

tool("line", "Linha", "LINHA", line)
tool("rect", "Retângulo", "RETÂNGULO", rect(false))
tool("rectfill", "Ret. cheio", "RET. CHEIO", rect(true))
tool("ellipse", "Elipse", "ELIPSE", ellipse(false))
tool("ellipsefill", "Elipse cheia", "ELIPSE CHEIA", ellipse(true))

return Shapes
