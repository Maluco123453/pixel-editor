local T = require("src.i18n")
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local NameDialog = require("src.ui.namedialog")
local Palettes = require("src.data.palettes")
local Project = require("src.data.project")

local ColorPanel = {}

local function swatch(x, y, w, h, r, g, b)
  love.graphics.setColor(r / 255, g / 255, b / 255, 1)
  love.graphics.rectangle("fill", x, y, w, h, 4, 4)
end

function ColorPanel.list(ed, page)
  local m = Modals.newModal(ed, 120, 16, 560, 328, T("Carregar paleta"))
  local names, list = Palettes.list(), {}
  page = math.max(0, math.min(page or 0, math.ceil(#names / 4) - 1))
  local function button(x, y, w, label, onTap, isEnabled)
    list[#list + 1] = Buttons.new({ x = x, y = y, w = w, h = 46, label = label, onTap = onTap, isEnabled = isEnabled })
  end
  for k = 1, 4 do
    local name = names[page * 4 + k]
    if name then
      local y = 52 + (k - 1) * 52
      button(136, y, 420, name, function()
        local colors = Palettes.load(name)
        if colors then ed:setPalette(colors) else ed:toast(T("Paleta inválida")) end
        ed:openModal(ColorPanel.new(ed))
      end)
      button(564, y, 100, T("Apagar"), function()
        ed:openModal(Modals.confirm(ed, T('Apagar a paleta "') .. name .. '"?', function()
          Palettes.delete(name)
          ed:openModal(ColorPanel.list(ed, page))
        end))
      end)
    end
  end
  button(136, 272, 140, T("Anterior"), function() ed:openModal(ColorPanel.list(ed, page - 1)) end, function() return page > 0 end)
  button(330, 272, 140, T("Voltar"), function() ed:openModal(ColorPanel.new(ed)) end)
  button(524, 272, 140, T("Próxima"), function() ed:openModal(ColorPanel.list(ed, page + 1)) end,
    function() return (page + 1) * 4 < #names end)
  m.group = Buttons.group(list)
  return m
end

function ColorPanel.new(ed)
  local m = Modals.newModal(ed, 40, 8, 720, 344, T("Paleta e cores recentes"))
  m.dismissOutside, m.editing = true, false

  local function store(name)
    local function go()
      Palettes.save(name, ed.palette)
      ed:toast(T("Paleta salva: ") .. name)
    end
    if Palettes.exists(name) then
      ed:openModal(Modals.confirm(ed, T('Substituir a paleta "') .. name .. '"?', go))
    else go() end
  end

  local list = {}
  local function button(x, w, label, onTap, isActive)
    list[#list + 1] = Buttons.new({ x = x, y = 296, w = w, h = 46, label = label, onTap = onTap, isActive = isActive })
  end
  button(52, 164, function() return m.editing and T("Editando: toque numa casa") or T("Editar cores") end,
    function() m.editing = not m.editing end, function() return m.editing end)
  button(224, 116, T("Salvar"), function()
    ed:openModal(NameDialog.new(ed, { title = T("Salvar paleta"), initial = T("paleta"), confirmLabel = T("Salvar"),
      resetLabel = T("Nome padrão"), onConfirm = store }))
  end)
  button(348, 116, T("Carregar"), function() ed:openModal(ColorPanel.list(ed)) end)
  button(472, 140, T("Restaurar padrão"), function()
    ed:openModal(Modals.confirm(ed, T("Voltar à paleta padrão?"), function()
      ed:setPalette(Palettes.copy(Palettes.DEFAULT))
    end))
  end)
  button(620, 120, T("Fechar"), function() ed:closeModal() end)
  m.group = Buttons.group(list)

  local function cell(i) return 56 + ((i - 1) % 8) * 86, 40 + math.floor((i - 1) / 8) * 50, 80, 44 end
  local function recent(i) return 52 + ((i - 1) % 12) * 58, 172 + math.floor((i - 1) / 12) * 56, 52, 48 end
  local function hit(x, y, rx, ry, w, h) return x >= rx and x < rx + w and y >= ry and y < ry + h end

  function m:onPress(_, x, y)
    for i = 1, 16 do
      if hit(x, y, cell(i)) then
        if self.editing then ed:setPaletteSlot(i)
        else local c = ed.palette[i]; ed:setColor(c[1], c[2], c[3]); ed:closeModal() end
        return true
      end
    end
    for i, packed in ipairs(ed.recents) do
      if hit(x, y, recent(i)) then
        ed:setColor(Project.unpack(packed)); ed:closeModal()
        return true
      end
    end
    return false
  end

  function m:drawContent()
    for i = 1, 16 do
      local c = ed.palette[i]
      local x, y, w, h = cell(i)
      swatch(x, y, w, h, c[1], c[2], c[3])
    end
    love.graphics.setColor(Buttons.theme.textDim)
    love.graphics.print(T("Recentes"), 52, 148)
    for i = 1, 24 do
      local x, y, w, h = recent(i)
      if ed.recents[i] then swatch(x, y, w, h, Project.unpack(ed.recents[i]))
      else love.graphics.setColor(Buttons.theme.pad); love.graphics.rectangle("fill", x, y, w, h, 4, 4) end
    end
  end
  return m
end

return ColorPanel
