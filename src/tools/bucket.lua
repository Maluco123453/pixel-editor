-- Balde: preenchimento por vizinhança (4 direções), com tolerância de cor opcional
local Drawing = require("src.canvas.drawing")
local Project = require("src.data.project")

local Bucket = { name = "bucket", label = "Balde", usesColor = true }

function Bucket.press(ed, x, y)
  local p = ed.project
  local target = p:getPixel(x, y)
  if not target then return end
  local color = ed:packedColor()
  local tol = ed.tolerance
  if tol == 0 and target == color then return end

  local tr, tg, tb, ta = Project.unpack(target)
  local pixels, w, h = p.pixels, p.w, p.h
  local function similar(c)
    if c == target then return true end
    if tol == 0 then return false end
    local r, g, b, a = Project.unpack(c)
    return math.abs(r - tr) <= tol and math.abs(g - tg) <= tol
       and math.abs(b - tb) <= tol and math.abs(a - ta) <= tol
  end

  Drawing.begin(ed)
  local start = y * w + x + 1
  local visited = { [start] = true }
  local stack, n = { start }, 1
  local function visit(j)
    if not visited[j] and similar(pixels[j]) then
      visited[j] = true
      n = n + 1
      stack[n] = j
    end
  end
  while n > 0 do
    local i = stack[n]
    stack[n] = nil
    n = n - 1
    Drawing.plotIndex(ed, i, color)
    local cx = (i - 1) % w
    local cy = (i - 1 - cx) / w
    if cx > 0 then visit(i - 1) end
    if cx < w - 1 then visit(i + 1) end
    if cy > 0 then visit(i - w) end
    if cy < h - 1 then visit(i + w) end
  end
end

function Bucket.release(ed)
  Drawing.commit(ed)
end

return Bucket
