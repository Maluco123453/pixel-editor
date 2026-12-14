-- Painel de camadas: lista (topo primeiro), ações e prévia da composição
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local NameDialog = require("src.ui.namedialog")
local Layers = require("src.data.layers")

local LayersPanel = {}
local PER = 5

function LayersPanel.new(ed)
  local m = Modals.newModal(ed, 16, 8, 768, 344, "Camadas")
  local p = ed.project
  m.dismissOutside = true
  m.page = math.floor((#p.layers - p.active) / PER)

  local function reopen() ed:openModal(LayersPanel.new(ed)) end
  local function op(fn, cost)
    ed:layerOp(fn, cost)
    m.page = math.floor((#p.layers - p.active) / PER)
    m:rebuild()
  end
  local function opacity(d)
    op(function()
      local l = p.layers[p.active]
      local v = math.max(0, math.min(100, l.opacity + d))
      if v == l.opacity then return false end
      l.opacity = v
    end)
  end
  local function rename()
    local l = p.layers[p.active]
    ed:openModal(NameDialog.new(ed, {
      title = "Renomear camada", initial = l.name, confirmLabel = "Renomear", resetLabel = "Nome atual",
      onConfirm = function(name)
        ed:layerOp(function() p.layers[p.active].name = name end)
        reopen()
      end,
    }))
  end
  local function delete()
    ed:openModal(Modals.confirm(ed, 'Excluir a camada "' .. p.layers[p.active].name .. '"?', function()
      ed:layerOp(Layers.delete, p.w * p.h * p.nframes)
      reopen()
    end))
  end

  function m:rebuild()
    local list = {}
    local function button(x, y, w, label, onTap, isEnabled, isActive)
      list[#list + 1] = Buttons.new({ x = x, y = y, w = w, h = 44, label = label, onTap = onTap,
        isEnabled = isEnabled, isActive = isActive })
    end
    local n = #p.layers
    for k = 0, PER - 1 do
      local i = n - self.page * PER - k
      local l = p.layers[i]
      if l then
        button(32, 44 + k * 50, 72, l.visible and "Visível" or "Oculta", function()
          op(function() local c = p.layers[i]; c.visible = not c.visible end)
        end, nil, function() return l.visible end)
        button(110, 44 + k * 50, 196, l.name .. "  " .. l.opacity .. "%", function()
          p.active = i; p:selectActive(); self:rebuild()
        end, nil, function() return p.active == i end)
      end
    end
    local room = function() return Layers.room(p) end
    local actions = {
      { "Nova", function() op(Layers.add, p.w * p.h * p.nframes) end, room },
      { "Duplicar", function() op(Layers.duplicate, p.w * p.h * p.nframes) end, room },
      { "Subir", function() op(function() return Layers.move(p, 1) end) end, function() return p.active < #p.layers end },
      { "Descer", function() op(function() return Layers.move(p, -1) end) end, function() return p.active > 1 end },
      { "Opacidade -", function() opacity(-10) end },
      { "Opacidade +", function() opacity(10) end },
      { "Renomear", rename },
      { "Excluir", delete, function() return #p.layers > 1 end },
      { "Mesclar abaixo", function()
        ed:openModal(Modals.confirm(ed, "Mesclar com a camada de baixo?", function()
          ed:layerOp(Layers.mergeDown, p.w * p.h * p.nframes)
          reopen()
        end))
      end, function() return Layers.canMerge(p) end },
      { "Fechar", function() ed:closeModal() end },
    }
    for j, a in ipairs(actions) do
      button(320 + ((j - 1) % 2) * 118, 44 + math.floor((j - 1) / 2) * 50, 110, a[1], a[2], a[3])
    end
    button(32, 298, 134, "Anterior", function() self.page = self.page - 1; self:rebuild() end,
      function() return self.page > 0 end)
    button(172, 298, 134, "Próxima", function() self.page = self.page + 1; self:rebuild() end,
      function() return (self.page + 1) * PER < #p.layers end)
    self.group = Buttons.group(list)
  end

  function m:drawContent()
    p:refresh()
    local z = math.min(208 / p.w, 208 / p.h)
    local x, y = 560 + (208 - p.w * z) / 2, 44 + (208 - p.h * z) / 2
    love.graphics.setColor(0.72, 0.72, 0.72, 1)
    love.graphics.rectangle("fill", x, y, p.w * z, p.h * z)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(p.image, x, y, 0, z, z)
    love.graphics.setColor(Buttons.theme.textDim)
    love.graphics.printf("Prévia  -  " .. #p.layers .. "/" .. Layers.MAX .. " camadas", 560, 260, 208, "center")
  end

  m:rebuild()
  return m
end

return LayersPanel
