-- Editor: junta projeto, visão do canvas, cursor, ferramentas, widgets e entrada por toque
local Screen = require("src.screen")
local Project = require("src.data.project")
local History = require("src.data.history")
local PNG = require("src.export.png")
local Canvas = require("src.canvas.canvas")
local Cursor = require("src.canvas.cursor")
local Buttons = require("src.ui.buttons")
local Toolbar = require("src.ui.toolbar")
local Palette = require("src.ui.palette")
local Panels = require("src.ui.panels")
local Modals = require("src.ui.modals")
local NameDialog = require("src.ui.namedialog")
local Names = require("src.export.names")
local NewDialog = require("src.ui.newdialog")
local LayersPanel = require("src.ui.layerspanel")
local Timeline = require("src.ui.timeline")
local Palettes = require("src.data.palettes")
local ColorPanel = require("src.ui.colorpanel")
local ViewDialog = require("src.ui.viewdialog")

local Editor = {}
Editor.__index = Editor

-- Layout em coordenadas lógicas (800x360)
Editor.layout = {
  toolbar = { x = 4, y = 4, w = 56, h = 42, step = 44 },
  view = { x = 66, y = 4, w = 482, h = 352 },
  palette = { x = 552, y = 4 },
  controls = { x = 552, y = 100, bw = 44, h = 32, gap = 4 },
  -- Movimento (cima) e desenho (baixo) em regiões separadas por uma faixa morta de 12px
  trackpad = { x = 552, y = 140, w = 244, h = 132 },
  drawpad = { x = 552, y = 284, w = 244, h = 72 },
}

local SENS = { 0.5, 0.75, 1, 1.5, 2 }
local TOLERANCES = { 0, 16, 48, 96 }

local function nextIn(list, v)
  for i, x in ipairs(list) do
    if x == v then return list[i % #list + 1] end
  end
  return list[1]
end

function Editor.new()
  local self = setmetatable({}, Editor)
  self.font = love.graphics.newFont(11)
  self.fontBig = love.graphics.newFont(14)
  self.font:setFilter("linear", "linear")
  self.fontBig:setFilter("linear", "linear")
  Buttons.font = self.font
  love.graphics.setFont(self.font)

  local L = Editor.layout
  self.history = History.new(64)
  self.view = Canvas.new(L.view.x, L.view.y, L.view.w, L.view.h)
  self.cursor = Cursor.new()
  self.tools = {
    pencil = require("src.tools.pencil"),
    eraser = require("src.tools.eraser"),
    bucket = require("src.tools.bucket"),
    eyedropper = require("src.tools.eyedropper"),
  }
  for _, group in ipairs({ require("src.tools.shapes"), require("src.tools.selection") }) do
    for _, t in ipairs(group) do self.tools[t.name] = t end
  end
  self.toolName, self.prevTool = "pencil", "pencil"
  self.color = { r = 239, g = 125, b = 87, a = 255 }
  self.secondary = { r = 26, g = 28, b = 44, a = 255 }
  self.palette = Palettes.current()
  self.recents = {}
  self.sens, self.tolerance = 1, 0
  self.gridOn, self.panMode = true, false
  self.drawing, self.modified = false, false
  self.touches = {}
  self.toastText, self.toastTime = nil, 0

  self:newProject(32, 32)

  -- ordem = prioridade do toque
  self.widgets = {
    Toolbar.new(self, L.toolbar),
    Palette.new(self, L.palette),
    Panels.controlBar(self, L.controls),
    Panels.trackpad(self, L.trackpad),
    Panels.drawPad(self, L.drawpad),
    Buttons.group({ Buttons.new({
      x = L.view.x + L.view.w - 76, y = L.view.y + 4, w = 72, h = 40,
      label = function() return "Camadas " .. self.project.active .. "/" .. #self.project.layers end,
      onTap = function() if not self.drawing then self:openModal(LayersPanel.new(self)) end end,
    }) }),
    Buttons.group({ Buttons.new({
      x = L.view.x + 4, y = L.view.y + 4, w = 72, h = 40,
      label = function() return "Frame " .. self.project.frame .. "/" .. self.project.nframes end,
      onTap = function() self:toggleTimeline() end,
      isActive = function() return self.timeline end,
    }) }),
    Timeline.new(self),
    Buttons.group({ setmetatable({ contains = function(_, x, y)
      local v = self.view
      return x >= v.x and x < v.x + 160 and y >= v.y + v.h - 40 and y < v.y + v.h
    end, enabled = function() return true end, draw = function() end,
    onTap = function() if not self.drawing then self:openViewDialog() end end }, {}) }),
    Panels.canvasTouch(self, self.view),
  }
  return self
end

----------------------------------------------------------------------
-- Projeto
----------------------------------------------------------------------
function Editor:setProject(p)
  self.drawing, self.activeTool = false, nil
  self.project = p
  self.shape, self.selection, self.float = nil, nil, nil
  self.history:clear()
  self.view:setProject(p)
  self.cursor:reset(p.w, p.h)
  self.modified = false
end

function Editor:newProject(w, h)
  self:setProject(Project.new(w, h))
end

function Editor:requestNew(w, h)
  h = h or w
  self:closeModal()
  local function go()
    self:newProject(w, h)
    self:toast("Novo projeto " .. w .. "x" .. h)
  end
  if self.modified then
    self:openModal(Modals.confirm(self, "Descartar as alterações não salvas?", go))
  else
    go()
  end
end

function Editor:requestLoad(name)
  self:closeModal()
  local function go()
    local p, err = Project.load(name)
    if p then
      self:setProject(p)
      self:toast("Projeto carregado: " .. name)
    else
      self:toast("Erro ao carregar: " .. tostring(err))
    end
  end
  if self.modified then
    self:openModal(Modals.confirm(self, "Descartar as alterações não salvas?", go))
  else
    go()
  end
end

function Editor:save()
  local ok, err = self.project:save()
  if ok then
    self.modified = false
    self:toast("Projeto salvo: " .. self.project.name)
  else
    self:toast("Erro ao salvar: " .. tostring(err))
  end
end

-- Abre o diálogo de nome (padrão = nome do projeto) e exporta para a pasta Downloads
function Editor:openExportDialog()
  self:openModal(NameDialog.new(self, {
    title = "Exportar PNG para Downloads",
    initial = Names.sanitize(self.project.name),
    suffix = ".png",
    hint = function(name) return "Será salvo em Downloads como " .. (name ~= "" and name or "...") .. ".png (sem sobrescrever)" end,
    confirmLabel = "Exportar",
    onConfirm = function(name) self:exportPNG(name) end,
  }))
end

-- Só confirma sucesso se o arquivo foi realmente gravado e verificado no destino
function Editor:exportPNG(name)
  local ok, info = PNG.export(self.project, name)
  if ok then
    local where = info.path or info.location
    if info.verified then
      self:toast("PNG salvo em Downloads: " .. info.name .. "\n" .. where, 6)
    else
      self:toast("PNG enviado para Downloads como " .. info.name .. ", mas o Android não confirmou a gravação.", 6)
    end
  else
    self:toast("Falha ao exportar. Nenhum arquivo foi salvo em Downloads.\n" .. tostring(info), 8)
  end
  return ok, info
end

----------------------------------------------------------------------
-- Estado: cor, ferramenta, ajustes
----------------------------------------------------------------------
function Editor:setColor(r, g, b, a)
  local c = self.color
  c.r, c.g, c.b, c.a = r, g, b, a or c.a
end

function Editor:swapColors()
  if not self.drawing then self.color, self.secondary = self.secondary, self.color end
end

function Editor:setPalette(colors)
  self.palette = colors
  Palettes.keep(colors)
end

function Editor:setPaletteSlot(i)
  local c = self.color
  self.palette[i] = { c.r, c.g, c.b }
  Palettes.keep(self.palette)
end

function Editor:packedColor()
  local c = self.color
  if c.a == 0 then return 0 end
  return Project.pack(c.r, c.g, c.b, c.a)
end

-- Registra a cor usada nos recentes (primeiro = mais recente)
function Editor:useColor()
  local c = self:packedColor()
  for i, v in ipairs(self.recents) do
    if v == c then table.remove(self.recents, i) break end
  end
  table.insert(self.recents, 1, c)
  while #self.recents > Palette.MAX_RECENTS do table.remove(self.recents) end
end

function Editor:tool()
  return self.tools[self.toolName]
end

function Editor:setTool(name, force)
  if self.drawing and not force then return end
  if name == self.toolName then return end
  if self.toolName ~= "eyedropper" then self.prevTool = self.toolName end
  self.toolName = name
end

function Editor:cycleSens() self.sens = nextIn(SENS, self.sens) end
function Editor:cycleTolerance() self.tolerance = nextIn(TOLERANCES, self.tolerance) end

function Editor:undo()
  if self.drawing then return end
  local a = self.history:undo(self.project)
  if a then self.modified = true; self.selection = a.selBefore or self.selection end
end

function Editor:redo()
  if self.drawing then return end
  local a = self.history:redo(self.project)
  if a then self.modified = true; self.selection = a.selAfter or self.selection end
end

function Editor:toggleTimeline()
  if self.drawing then return end
  self.timeline = not self.timeline
  self.view.h = Editor.layout.view.h - (self.timeline and 48 or 0)
  self.view:fit()
end

-- Navegar não entra no histórico
function Editor:goFrame(f)
  if self.drawing or f < 1 or f > self.project.nframes then return end
  self.project:goFrame(f)
end

-- Mudança em camadas ou frames com desfazer; fn(project) devolve false se nada mudou
function Editor:layerOp(fn, cost)
  if self.drawing then return end
  local p = self.project
  local before = p:snapshot()
  if fn(p) == false then return end
  p:selectActive()
  self.history:push({ before = before, after = p:snapshot(), n = cost or 0 })
  p:composeAll()
  self.modified = true
end

function Editor:zoom(dir)
  local ax, ay = self.view:toScreen(self.cursor.x, self.cursor.y)
  if not self.view:contains(ax, ay) then ax, ay = nil, nil end
  self.view:zoomBy(dir, ax, ay)
  self.view:ensureVisible(self.cursor.x, self.cursor.y)
end

----------------------------------------------------------------------
-- Cursor e desenho
----------------------------------------------------------------------
function Editor:moveCursor(dx, dy)
  local ox, oy = self.cursor:pixel()
  self.cursor:moveScreen(dx, dy, self.view.zoom, self.project.w, self.project.h)
  self.view:ensureVisible(self.cursor.x, self.cursor.y)
  local nx, ny = self.cursor:pixel()
  if self.drawing and (nx ~= ox or ny ~= oy) then
    local t = self.activeTool
    if t and t.move then t.move(self, ox, oy, nx, ny) end
  end
end

function Editor:startDraw()
  if self.drawing or self.modal then return end
  local t = self:tool()
  if t.name ~= "eyedropper" and not t.readOnly and not self.project.layers[self.project.active].visible then
    self:toast("Camada oculta: torne-a visível para desenhar")
    return
  end
  self.drawing, self.activeTool = true, t
  if t.usesColor then self:useColor() end
  local x, y = self.cursor:pixel()
  t.press(self, x, y)
end

function Editor:endDraw()
  if not self.drawing then return end
  local t = self.activeTool
  self.drawing, self.activeTool = false, nil
  if t and t.release then t.release(self) end
end

----------------------------------------------------------------------
-- Diálogos e avisos
----------------------------------------------------------------------
function Editor:openModal(m) self.modal = m end
function Editor:closeModal() self.modal = nil end
function Editor:openMenu() self:openModal(Modals.menu(self)) end
function Editor:openNewDialog() self:openModal(NewDialog.new(self)) end
function Editor:openToolPicker() self:openModal(Modals.toolPicker(self)) end
function Editor:openColorPanel() self:openModal(ColorPanel.new(self)) end
function Editor:openViewDialog() self:openModal(ViewDialog.new(self)) end

function Editor:setZoom(z)
  local v = self.view
  local ix, iy = self.cursor.x, self.cursor.y
  v.zoom = z
  v:center()
  v:ensureVisible(ix, iy)
end

-- Grava uma cópia com nome novo (nunca sobrescreve) e passa a editar a cópia
function Editor:openDuplicateDialog()
  self:openModal(NameDialog.new(self, {
    title = "Duplicar projeto", initial = Names.sanitize(self.project.name .. "_copia"), confirmLabel = "Duplicar",
    onConfirm = function(name)
      local taken = {}
      for _, n in ipairs(Project.list()) do taken[n] = true end
      local original = self.project.name
      self.project.name = Names.unique(name, "", function(n) return taken[n] end)
      local ok, err = self.project:save()
      if ok then
        self.modified = false
        self:toast("Agora editando a cópia: " .. self.project.name)
      else
        self.project.name = original
        self:toast("Erro ao duplicar: " .. tostring(err))
      end
    end,
  }))
end

function Editor:openColorPicker() self:openModal(Modals.colorPicker(self)) end

function Editor:toast(text, seconds)
  self.toastText, self.toastTime = text, seconds or 2.5
end

function Editor:textinput(text)
  if self.modal and self.modal.onText then self.modal:onText(text) end
end

function Editor:keypressed(key)
  if self.modal and self.modal.onKey and self.modal:onKey(key) then return end
  if key == "escape" then
    if self.modal then self:closeModal() else self:openMenu() end
  end
end

----------------------------------------------------------------------
-- Entrada: cada toque pertence ao widget que o recebeu até ser solto
----------------------------------------------------------------------
function Editor:touchpressed(id, x, y)
  local entry = { lx = x, ly = y }
  if self.modal then
    entry.w = self.modal
    self.touches[id] = entry
    self.modal:press(id, x, y)
    return
  end
  for _, w in ipairs(self.widgets) do
    if w:press(id, x, y) then
      entry.w = w
      self.touches[id] = entry
      return
    end
  end
end

function Editor:touchmoved(id, x, y)
  local e = self.touches[id]
  if not e then return end
  local dx, dy = x - e.lx, y - e.ly
  e.lx, e.ly = x, y
  e.w:move(id, x, y, dx, dy)
end

function Editor:touchreleased(id, x, y)
  local e = self.touches[id]
  if not e then return end
  self.touches[id] = nil
  e.w:release(id, x, y)
end

----------------------------------------------------------------------
-- Update / draw
----------------------------------------------------------------------
function Editor:update(dt)
  if self.modal and self.modal.update then self.modal:update(dt) end
  if self.toastTime > 0 then self.toastTime = self.toastTime - dt end
end

function Editor:drawStatus()
  local v = self.view
  local px, py = self.cursor:pixel()
  local text = string.format("x%d   (%d, %d)   %dx%d", v.zoom, px, py, self.project.w, self.project.h)
  love.graphics.setFont(self.font)
  local s = self.shape
  local box = s and { w = math.abs(s.x1 - s.x0) + 1, h = math.abs(s.y1 - s.y0) + 1 } or self.selection
  if box then text = text .. "   [" .. box.w .. "x" .. box.h .. "]" end
  local w = self.font:getWidth(text) + 12
  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", v.x + 4, v.y + v.h - 22, w, 18, 4, 4)
  love.graphics.setColor(Buttons.theme.text)
  love.graphics.print(text, v.x + 10, v.y + v.h - 20)
  if self.modified then
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.rectangle("fill", v.x + w + 8, v.y + v.h - 22, 80, 18, 4, 4)
    love.graphics.setColor(Buttons.theme.action)
    love.graphics.print("* não salvo", v.x + w + 14, v.y + v.h - 20)
  end
end

-- Prévia da forma e contorno da seleção (recortados pela área do canvas)
function Editor:drawOverlay()
  local v, c = self.view, self.color
  local z = v.zoom
  if self.shape then
    love.graphics.setColor(c.r / 255, c.g / 255, c.b / 255, 0.75)
    for _, run in ipairs(self.shape.runs) do
      local x, y = v:toScreen(run[1], run[2])
      love.graphics.rectangle("fill", x, y, run[3] * z, z)
    end
  end
  local s = self.selection
  if s then
    local x, y = v:toScreen(s.x, s.y)
    for pass = 1, 2 do
      love.graphics.setColor(pass - 1, pass - 1, pass - 1, 1)
      love.graphics.setLineWidth(pass == 1 and 4 or 2)
      love.graphics.rectangle("line", x, y, s.w * z, s.h * z)
    end
    love.graphics.setLineWidth(1)
  end
end

function Editor:drawToast()
  if self.toastTime <= 0 or not self.toastText then return end
  local v = self.view
  local _, lines = self.font:getWrap(self.toastText, 440)
  local h = #lines * self.font:getHeight() + 12
  local alpha = math.min(1, self.toastTime * 2)
  love.graphics.setFont(self.font)
  love.graphics.setColor(0, 0, 0, 0.8 * alpha)
  love.graphics.rectangle("fill", v.x + v.w / 2 - 230, v.y + 8, 460, h, 6, 6)
  love.graphics.setColor(1, 1, 1, alpha)
  love.graphics.printf(self.toastText, v.x + v.w / 2 - 220, v.y + 14, 440, "center")
end

function Editor:draw()
  love.graphics.setColor(Buttons.theme.bg)
  love.graphics.rectangle("fill", 0, 0, Screen.W, Screen.H)

  local preview
  if self:tool().usesColor then
    preview = { self.color.r / 255, self.color.g / 255, self.color.b / 255 }
  end
  self.view:draw(self.gridOn, function()
    self:drawOverlay()
    self.cursor:draw(self.view, preview)
  end)
  self:drawStatus()

  for _, w in ipairs(self.widgets) do w:draw() end
  -- o cursor não pode sumir embaixo do botão Camadas
  local cx, cy = self.view:toScreen(self.cursor.x, self.cursor.y)
  local v = self.view
  if (cx > v.x + v.w - 80 or cx < v.x + 80) and cy < v.y + 48 then self.cursor:draw(v) end
  self:drawToast()
  if self.modal then self.modal:draw() end
end

return Editor
