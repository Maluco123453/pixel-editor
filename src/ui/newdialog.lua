-- Novo projeto com largura/altura livres: teclado numérico próprio + predefinições
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local Project = require("src.data.project")

local NewDialog = {}
local PRESETS = { { 16, 16 }, { 32, 32 }, { 64, 64 }, { 32, 64 }, { 128, 64 }, { 128, 128 } }

function NewDialog.new(ed)
  local m = Modals.newModal(ed, 100, 8, 600, 344, "Novo projeto personalizado")
  m.values = { tostring(ed.project.w), tostring(ed.project.h) }
  m.field, m.fresh, m.warn = 1, true, nil -- fresh: o 1º dígito substitui o valor

  function m:select(i) self.field, self.fresh = i, true end
  function m:add(d)
    local v = self.fresh and "" or self.values[self.field]
    if #v < 3 then self.values[self.field], self.fresh, self.warn = v .. d, false, nil end
  end
  function m:backspace()
    self.values[self.field], self.fresh = self.values[self.field]:sub(1, -2), false
  end
  function m:confirm()
    local w, h = tonumber(self.values[1]), tonumber(self.values[2])
    if not Project.validSize(w, h) then
      self.warn = "Use valores de 1 a " .. Project.MAX_SIZE .. "."
      return
    end
    ed:requestNew(w, h)
  end
  function m:onText(t) for d in t:gmatch("%d") do self:add(d) end end
  function m:onKey(key)
    if key == "backspace" then self:backspace() return true end
    if key == "return" or key == "kpenter" then self:confirm() return true end
    if key == "tab" then self:select(3 - self.field) return true end
    return false
  end

  local list = {}
  local function button(x, y, w, h, label, onTap, isActive)
    list[#list + 1] = Buttons.new({ x = x, y = y, w = w, h = h, label = label, onTap = onTap, isActive = isActive })
  end
  for i, name in ipairs({ "Largura", "Altura" }) do
    button(120 + (i - 1) * 160, 44, 150, 48,
      function() return name .. ": " .. m.values[i] end,
      function() m:select(i) end, function() return m.field == i end)
  end
  local keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "Apagar", "0", "L / A" }
  for i, k in ipairs(keys) do
    button(120 + ((i - 1) % 3) * 104, 100 + math.floor((i - 1) / 3) * 48, 98, 44, k, function()
      if k == "Apagar" then m:backspace()
      elseif k == "L / A" then m:select(3 - m.field)
      else m:add(k) end
    end)
  end
  for i, p in ipairs(PRESETS) do
    button(450 + ((i - 1) % 2) * 118, 100 + math.floor((i - 1) / 2) * 48, 112, 44, p[1] .. " x " .. p[2], function()
      m.values, m.fresh, m.warn = { tostring(p[1]), tostring(p[2]) }, true, nil
    end)
  end
  button(120, 296, 200, 46, "Cancelar", function() ed:closeModal() end)
  button(480, 296, 200, 46, "Criar", function() m:confirm() end)
  m.group = Buttons.group(list)

  function m:drawContent()
    love.graphics.setColor(self.warn and { 1, 0.5, 0.4 } or Buttons.theme.textDim)
    love.graphics.printf(self.warn or ("Limite: 1 a " .. Project.MAX_SIZE .. " px por lado"), 446, 60, 240, "center")
  end
  return m
end

return NewDialog
