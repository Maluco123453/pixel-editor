-- Diálogos em tela cheia: menu, seletor RGB, lista de projetos e confirmação
local Buttons = require("src.ui.buttons")
local Project = require("src.data.project")

local Modals = {}

local Modal = {}
Modal.__index = Modal

local function newModal(ed, x, y, w, h, title)
  local m = setmetatable({ ed = ed, x = x, y = y, w = w, h = h, title = title, drag = {} }, Modal)
  m.group = Buttons.group({})
  return m
end

function Modal:press(id, x, y)
  if self.group:press(id, x, y) then return true end
  if self.onPress and self:onPress(id, x, y) then return true end
  local inside = x >= self.x and x < self.x + self.w and y >= self.y and y < self.y + self.h
  if self.dismissOutside and not inside then self.ed:closeModal() end
  return true -- o diálogo consome todos os toques
end

function Modal:move(id, x, y)
  self.group:move(id, x, y)
  if self.onMove then self:onMove(id, x, y) end
end

function Modal:release(id, x, y)
  self.group:release(id, x, y)
  self.drag[id] = nil
end

function Modal:draw()
  local t = Buttons.theme
  love.graphics.setColor(0, 0, 0, 0.65)
  love.graphics.rectangle("fill", 0, 0, 800, 360)
  love.graphics.setColor(t.panel)
  love.graphics.rectangle("fill", self.x, self.y, self.w, self.h, 10, 10)
  love.graphics.setColor(t.border)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", self.x, self.y, self.w, self.h, 10, 10)
  love.graphics.setLineWidth(1)
  love.graphics.setFont(self.ed.fontBig)
  love.graphics.setColor(t.text)
  local title = type(self.title) == "function" and self.title() or self.title
  love.graphics.printf(title, self.x + 12, self.y + 10, self.w - 24, "left")
  love.graphics.setFont(Buttons.font)
  if self.drawContent then self:drawContent() end
  self.group:draw()
end

----------------------------------------------------------------------
-- Confirmação (Sim / Não)
----------------------------------------------------------------------
function Modals.confirm(ed, message, onYes)
  local m = newModal(ed, 170, 100, 460, 160, "Confirmar")
  m.group = Buttons.group({
    Buttons.new({ x = 190, y = 196, w = 200, h = 50, label = "Sim", onTap = function() ed:closeModal(); onYes() end }),
    Buttons.new({ x = 410, y = 196, w = 200, h = 50, label = "Não", onTap = function() ed:closeModal() end }),
  })
  function m:drawContent()
    love.graphics.setColor(Buttons.theme.text)
    love.graphics.printf(message, self.x + 20, self.y + 50, self.w - 40, "center")
  end
  return m
end

----------------------------------------------------------------------
-- Menu: novo / salvar / carregar / exportar / ajustes
----------------------------------------------------------------------
function Modals.menu(ed)
  local m = newModal(ed, 120, 40, 560, 306, function()
    return string.format("Menu - %s (%dx%d)", ed.project.name, ed.project.w, ed.project.h)
  end)
  m.dismissOutside = true
  local function cell(col, row, label, fn)
    return Buttons.new({ x = 135 + col * 180, y = 80 + row * 64, w = 170, h = 54, label = label, onTap = fn })
  end
  m.group = Buttons.group({
    cell(0, 0, "Novo 16x16", function() ed:requestNew(16) end),
    cell(1, 0, "Novo 32x32", function() ed:requestNew(32) end),
    cell(2, 0, "Novo 64x64", function() ed:requestNew(64) end),
    cell(0, 1, "Salvar", function() ed:closeModal(); ed:save() end),
    cell(1, 1, "Carregar", function() ed:closeModal(); ed:openModal(Modals.loadList(ed)) end),
    cell(2, 1, "Exportar PNG", function() ed:closeModal(); ed:openExportDialog() end),
    cell(0, 2, function() return string.format("Sens. do cursor: %.2gx", ed.sens) end, function() ed:cycleSens() end),
    cell(1, 2, function() return "Tolerância do balde: " .. ed.tolerance end, function() ed:cycleTolerance() end),
    cell(2, 2, "Fechar", function() ed:closeModal() end),
    Buttons.new({ x = 135, y = 272, w = 350, h = 54, label = "Novo com tamanho personalizado",
      onTap = function() ed:openNewDialog() end }),
    Buttons.new({ x = 495, y = 272, w = 170, h = 54, label = "Duplicar projeto",
      onTap = function() ed:openDuplicateDialog() end }),
  })
  return m
end

----------------------------------------------------------------------
-- Formas e seleção
----------------------------------------------------------------------
function Modals.toolPicker(ed)
  local m = newModal(ed, 120, 40, 560, 240, "Formas e seleção")
  m.dismissOutside = true
  local list = {}
  local function cell(label, fn, isActive)
    local i = #list
    list[i + 1] = Buttons.new({ x = 135 + (i % 3) * 180, y = 80 + math.floor(i / 3) * 64, w = 170, h = 54,
      label = label, onTap = fn, isActive = isActive })
  end
  for _, name in ipairs({ "line", "rect", "rectfill", "ellipse", "ellipsefill", "select", "move" }) do
    cell(ed.tools[name].label, function() ed:setTool(name); ed:closeModal() end,
      function() return ed.toolName == name end)
  end
  cell("Tirar seleção", function() ed.selection = nil; ed:closeModal() end)
  cell("Fechar", function() ed:closeModal() end)
  m.group = Buttons.group(list)
  return m
end

----------------------------------------------------------------------
-- Lista de projetos salvos (paginada)
----------------------------------------------------------------------
function Modals.loadList(ed)
  local PER = 4
  local m = newModal(ed, 120, 16, 560, 328, "Carregar projeto")
  m.dismissOutside = true
  m.page = 0
  m.names = Project.list()

  function m:rebuild()
    local maxPage = math.max(0, math.ceil(#self.names / PER) - 1)
    if self.page > maxPage then self.page = maxPage end
    local list = {}
    for i = 1, PER do
      local name = self.names[self.page * PER + i]
      if name then
        local y = 52 + (i - 1) * 52
        list[#list + 1] = Buttons.new({ x = 136, y = y, w = 420, h = 46, label = name, onTap = function() ed:requestLoad(name) end })
        list[#list + 1] = Buttons.new({ x = 564, y = y, w = 100, h = 46, label = "Apagar", onTap = function()
          ed:openModal(Modals.confirm(ed, 'Apagar "' .. name .. '"?', function()
            Project.delete(name)
            ed:openModal(Modals.loadList(ed))
          end))
        end })
      end
    end
    list[#list + 1] = Buttons.new({ x = 136, y = 272, w = 140, h = 46, label = "Anterior",
      isEnabled = function() return self.page > 0 end, onTap = function() self.page = self.page - 1; self:rebuild() end })
    list[#list + 1] = Buttons.new({ x = 330, y = 272, w = 140, h = 46, label = "Fechar", onTap = function() ed:closeModal() end })
    list[#list + 1] = Buttons.new({ x = 524, y = 272, w = 140, h = 46, label = "Próxima",
      isEnabled = function() return self.page < maxPage end, onTap = function() self.page = self.page + 1; self:rebuild() end })
    self.group = Buttons.group(list)
  end

  function m:drawContent()
    love.graphics.setColor(Buttons.theme.textDim)
    if #self.names == 0 then
      love.graphics.printf("Nenhum projeto salvo.", self.x, 150, self.w, "center")
    end
  end

  m:rebuild()
  return m
end

----------------------------------------------------------------------
-- Seletor de cor RGB (3 sliders grandes + botões de ajuste fino)
----------------------------------------------------------------------
function Modals.colorPicker(ed)
  local SL_X, SL_W = 170, 320
  local ROWS = { 64, 124, 184, 226 }
  local KEYS = { "r", "g", "b", "a" }
  local TINT = { { 0.9, 0.25, 0.25 }, { 0.25, 0.8, 0.35 }, { 0.3, 0.5, 0.95 }, { 0.6, 0.6, 0.6 } }
  local orig = { r = ed.color.r, g = ed.color.g, b = ed.color.b, a = ed.color.a }
  local m = newModal(ed, 100, 16, 600, 328, "Escolher cor (RGB + opacidade)")

  local function setChannel(i, v)
    v = math.max(0, math.min(255, math.floor(v + 0.5)))
    local c = ed.color
    local n = { r = c.r, g = c.g, b = c.b, a = c.a }
    n[KEYS[i]] = v
    ed:setColor(n.r, n.g, n.b, n.a)
  end

  local list = {}
  for i = 1, 4 do
    local y = ROWS[i]
    list[#list + 1] = Buttons.new({ x = 128, y = y, w = 36, h = 40, label = "-", onTap = function() setChannel(i, ed.color[KEYS[i]] - 1) end })
    list[#list + 1] = Buttons.new({ x = 496, y = y, w = 36, h = 40, label = "+", onTap = function() setChannel(i, ed.color[KEYS[i]] + 1) end })
  end
  list[#list + 1] = Buttons.new({ x = 128, y = 272, w = 170, h = 48, label = "Cancelar", onTap = function()
    ed:setColor(orig.r, orig.g, orig.b, orig.a)
    ed:closeModal()
  end })
  list[#list + 1] = Buttons.new({ x = 512, y = 272, w = 170, h = 48, label = "OK", onTap = function() ed:closeModal() end })
  list[#list + 1] = Buttons.new({ x = 310, y = 272, w = 190, h = 48, label = "Paleta e recentes",
    onTap = function() ed:openColorPanel() end })
  m.group = Buttons.group(list)

  local function fromX(i, x)
    setChannel(i, (x - SL_X) / SL_W * 255)
  end

  function m:onPress(id, x, y)
    for i = 1, 4 do
      if x >= SL_X - 10 and x <= SL_X + SL_W + 10 and y >= ROWS[i] - 4 and y <= ROWS[i] + 44 then
        self.drag[id] = i
        fromX(i, x)
        return true
      end
    end
    return false
  end

  function m:onMove(id, x)
    local i = self.drag[id]
    if i then fromX(i, x) end
  end

  function m:drawContent()
    local t, c = Buttons.theme, ed.color
    love.graphics.setColor(t.text)
    for i = 1, 4 do
      local y = ROWS[i]
      local v = c[KEYS[i]]
      love.graphics.setColor(t.text)
      love.graphics.printf(({ "R", "G", "B", "A" })[i], 108, y + 12, 16, "center")
      love.graphics.printf(tostring(v), 538, y + 12, 50, "center")
      love.graphics.setColor(t.pad)
      love.graphics.rectangle("fill", SL_X, y + 12, SL_W, 16, 8, 8)
      love.graphics.setColor(TINT[i])
      love.graphics.rectangle("fill", SL_X, y + 12, math.max(8, SL_W * v / 255), 16, 8, 8)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.circle("fill", SL_X + SL_W * v / 255, y + 20, 14)
      love.graphics.setColor(0, 0, 0, 1)
      love.graphics.circle("line", SL_X + SL_W * v / 255, y + 20, 14)
    end
    love.graphics.setColor(c.r / 255, c.g / 255, c.b / 255, c.a / 255)
    love.graphics.rectangle("fill", 596, 64, 88, 88, 6, 6)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", 596, 64, 88, 88, 6, 6)
    love.graphics.setColor(t.text)
    love.graphics.printf(string.format("#%02X%02X%02X", c.r, c.g, c.b), 586, 160, 108, "center")
  end

  return m
end

Modals.newModal = newModal -- reutilizado por outros diálogos (ex.: namedialog)

return Modals
