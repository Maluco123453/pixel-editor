local T = require("src.i18n")
local Buttons = require("src.ui.buttons")

local Panels = {}

function Panels.controlBar(ed, r)
  local function b(i, label, onTap, isActive)
    return Buttons.new({
      x = r.x + (i - 1) * (r.bw + r.gap), y = r.y, w = r.bw, h = r.h,
      label = label, onTap = onTap, isActive = isActive,
    })
  end
  return Buttons.group({
    b(1, "Zoom -", function() ed:zoom(-1) end),
    b(2, "Zoom +", function() ed:zoom(1) end),
    b(3, T("Ajustar"), function() ed.view:fit() end),
    b(4, T("Mover"), function() ed.panMode = not ed.panMode end, function() return ed.panMode end),
    b(5, T("Grade"), function() ed.gridOn = not ed.gridOn end, function() return ed.gridOn end),
  })
end

local function inRect(r, x, y)
  return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
end

local Trackpad = {}
Trackpad.__index = Trackpad

function Panels.trackpad(ed, r)
  return setmetatable({ ed = ed, r = r, id = nil }, Trackpad)
end

function Trackpad:press(id, x, y)
  if self.id or not inRect(self.r, x, y) then return false end
  self.id = id
  return true
end

function Trackpad:move(id, x, y, dx, dy)
  if id ~= self.id then return end
  local ed = self.ed
  -- aceleração leve só em movimentos rápidos; devagar = precisão de 1 pixel
  local len = math.sqrt(dx * dx + dy * dy)
  local k = ed.sens * (1 + math.min(math.max(0, len - 3) / 8, 2))
  if ed.panMode then
    ed.view:pan(dx * k, dy * k)
  else
    ed:moveCursor(dx * k, dy * k)
  end
end

function Trackpad:release(id)
  if id == self.id then self.id = nil end
end

function Trackpad:draw()
  local r, t = self.r, Buttons.theme
  local c = self.ed.panMode and t.pan or t.move
  love.graphics.setColor(c[1] * 0.16, c[2] * 0.16, c[3] * 0.20, 1)
  love.graphics.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
  love.graphics.setColor(c[1], c[2], c[3], 0.10)
  love.graphics.setLineWidth(1)
  for gx = r.x + 25, r.x + r.w - 10, 25 do love.graphics.line(gx, r.y + 8, gx, r.y + r.h - 8) end
  for gy = r.y + 25, r.y + r.h - 10, 25 do love.graphics.line(r.x + 8, gy, r.x + r.w - 8, gy) end
  local cx, cy = r.x + r.w / 2, r.y + r.h / 2
  love.graphics.setColor(c[1], c[2], c[3], 0.35)
  love.graphics.setLineWidth(2)
  love.graphics.circle("line", cx, cy, 16)
  love.graphics.line(cx - 28, cy, cx - 10, cy)
  love.graphics.line(cx + 10, cy, cx + 28, cy)
  love.graphics.line(cx, cy - 28, cx, cy - 10)
  love.graphics.line(cx, cy + 10, cx, cy + 28)
  love.graphics.setColor(c[1], c[2], c[3], self.id and 1 or 0.7)
  love.graphics.setLineWidth(self.id and 3 or 2)
  love.graphics.rectangle("line", r.x, r.y, r.w, r.h, 8, 8)
  love.graphics.setLineWidth(1)
  love.graphics.setFont(Buttons.font)
  love.graphics.setColor(c[1], c[2], c[3], 0.9)
  love.graphics.printf(self.ed.panMode and T("TRACKPAD - MOVE A TELA") or T("TRACKPAD - MOVE O CURSOR"),
    r.x, r.y + 6, r.w, "center")
end

local DrawPad = {}
DrawPad.__index = DrawPad

local ACTION_LABEL = { pencil = "DESENHAR", eraser = "APAGAR", bucket = "PREENCHER", eyedropper = "PEGAR COR" }

function Panels.drawPad(ed, r)
  return setmetatable({ ed = ed, r = r, id = nil }, DrawPad)
end

function DrawPad:press(id, x, y)
  if self.id or not inRect(self.r, x, y) then return false end
  self.id = id
  self.ed:startDraw()
  return true
end

function DrawPad:move() end

function DrawPad:release(id)
  if id ~= self.id then return end
  self.id = nil
  self.ed:endDraw()
end

function DrawPad:draw()
  local r, t = self.r, Buttons.theme
  love.graphics.setColor(self.id and t.actionDown or t.action)
  love.graphics.rectangle("fill", r.x, r.y, r.w, r.h, 14, 14)
  love.graphics.setColor(1, 1, 1, self.id and 1 or 0.55)
  love.graphics.setLineWidth(self.id and 4 or 2)
  love.graphics.rectangle("line", r.x + 2, r.y + 2, r.w - 4, r.h - 4, 12, 12)
  love.graphics.setLineWidth(1)
  love.graphics.setFont(self.ed.fontBig)
  love.graphics.setColor(1, 1, 1, 1)
  local label = T(ACTION_LABEL[self.ed.toolName] or self.ed:tool().action or T("AGIR"))
  love.graphics.printf(label, r.x, r.y + r.h / 2 - 16, r.w, "center")
  love.graphics.setFont(Buttons.font)
  love.graphics.setColor(1, 1, 1, 0.8)
  love.graphics.printf(T("age na posição do cursor"), r.x, r.y + r.h / 2 + 6, r.w, "center")
end

-- Toque direto no canvas: 1 dedo = mover a visão; 2 dedos = pinça (zoom)
-- (desenhar é sempre pelo cursor, então o dedo no canvas nunca pinta)
local CanvasTouch = {}
CanvasTouch.__index = CanvasTouch

function Panels.canvasTouch(ed, view)
  return setmetatable({ ed = ed, view = view, pts = {}, count = 0, pinch = nil }, CanvasTouch)
end

function CanvasTouch:press(id, x, y)
  if not self.view:contains(x, y) then return false end
  self.pts[id] = { x = x, y = y }
  self.count = self.count + 1
  self.pinch = nil
  local ed = self.ed
  if ed.touchDraw then
    if self.count > 1 then
      ed:cancelDraw()
      self.finger = nil
    elseif not ed.panMode then
      self:begin(id, x, y)
    end
  end
  return true
end

-- Balde e conta-gotas agem só ao soltar, para uma pinça não disparar sem querer
function CanvasTouch:begin(id, x, y)
  local ed = self.ed
  local ix, iy = ed:imagePos(x, y)
  if not ed.project:inBounds(math.floor(ix), math.floor(iy)) then return end
  local instant = ed.toolName == "bucket" or ed.toolName == "eyedropper"
  self.finger, self.instant = id, instant
  ed:cursorTo(x, y)
  if not instant then ed:startDraw() end
end

function CanvasTouch:move(id, x, y, dx, dy)
  local p = self.pts[id]
  if not p then return end
  p.x, p.y = x, y
  if self.finger == id then
    self.ed:cursorTo(x, y)
    return
  end
  if self.count == 1 then
    self.view:pan(dx, dy)
  elseif self.count >= 2 then
    if self.ed.touchDraw then self.view:pan(dx / 2, dy / 2) end
    local a, b
    for _, q in pairs(self.pts) do
      if not a then a = q elseif not b then b = q end
    end
    local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
    if not self.pinch then
      self.pinch = d
    elseif d > self.pinch * 1.3 then
      self.view:zoomBy(1, (a.x + b.x) / 2, (a.y + b.y) / 2)
      self.pinch = d
    elseif d < self.pinch / 1.3 then
      self.view:zoomBy(-1, (a.x + b.x) / 2, (a.y + b.y) / 2)
      self.pinch = d
    end
  end
end

function CanvasTouch:release(id)
  if not self.pts[id] then return end
  if self.finger == id then
    if self.instant then self.ed:startDraw() end
    self.ed:endDraw()
    self.finger = nil
  end
  self.pts[id] = nil
  self.count = self.count - 1
  self.pinch = nil
end

function CanvasTouch:draw() end

return Panels
