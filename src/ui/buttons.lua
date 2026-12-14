-- Botões de toque e grupos de botões (um grupo já é um "widget": press/move/release/draw)
local Buttons = {}

Buttons.theme = {
  bg = { 0.09, 0.10, 0.14 },
  panel = { 0.15, 0.16, 0.22 },
  pad = { 0.12, 0.13, 0.18 },
  button = { 0.23, 0.25, 0.33 },
  buttonDown = { 0.38, 0.42, 0.56 },
  accent = { 0.20, 0.55, 0.90 },
  border = { 0.34, 0.37, 0.48 },
  text = { 0.93, 0.95, 0.98 },
  textDim = { 0.55, 0.60, 0.72 },
  move = { 0.25, 0.78, 0.92 },       -- ciano: tudo que MOVE (trackpad / cursor)
  pan = { 0.95, 0.75, 0.25 },        -- âmbar: trackpad no modo "mover tela"
  action = { 0.93, 0.42, 0.16 },     -- laranja: tudo que DESENHA
  actionDown = { 1.00, 0.64, 0.30 },
}

local Button = {}
Button.__index = Button

-- def: x, y, w, h, label (texto ou função), onTap, isActive(), isEnabled()
function Buttons.new(def)
  local b = setmetatable({}, Button)
  for k, v in pairs(def) do b[k] = v end
  b.pressed = false
  return b
end

function Button:contains(px, py)
  return px >= self.x and px < self.x + self.w and py >= self.y and py < self.y + self.h
end

function Button:enabled()
  return (not self.isEnabled) or self.isEnabled()
end

function Button:draw()
  local t = Buttons.theme
  local col = t.button
  if self.pressed then col = t.buttonDown elseif self.isActive and self.isActive() then col = t.accent end
  love.graphics.setColor(col)
  love.graphics.rectangle("fill", self.x, self.y, self.w, self.h, 5, 5)
  love.graphics.setColor(t.border)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", self.x, self.y, self.w, self.h, 5, 5)

  local label = self.label
  if type(label) == "function" then label = label() end
  local font = Buttons.font or love.graphics.getFont()
  love.graphics.setFont(font)
  local _, lines = font:getWrap(label, self.w - 6)
  local th = #lines * font:getHeight()
  if self:enabled() then
    love.graphics.setColor(t.text)
  else
    love.graphics.setColor(t.textDim[1], t.textDim[2], t.textDim[3], 0.55)
  end
  love.graphics.printf(label, self.x + 3, math.floor(self.y + (self.h - th) / 2), self.w - 6, "center")
end

local Group = {}
Group.__index = Group

function Buttons.group(list)
  return setmetatable({ buttons = list, held = {} }, Group)
end

function Group:press(id, x, y)
  for _, b in ipairs(self.buttons) do
    if b:contains(x, y) and b:enabled() then
      b.pressed = true
      self.held[id] = b
      return true
    end
  end
  return false
end

function Group:move(id, x, y)
  local b = self.held[id]
  if b then b.pressed = b:contains(x, y) end
end

-- O toque só vale se o dedo for solto dentro do botão
function Group:release(id, x, y)
  local b = self.held[id]
  if not b then return end
  self.held[id] = nil
  local inside = b.pressed and b:contains(x, y)
  b.pressed = false
  if inside and b.onTap then b.onTap() end
end

function Group:draw()
  for _, b in ipairs(self.buttons) do b:draw() end
end

return Buttons
