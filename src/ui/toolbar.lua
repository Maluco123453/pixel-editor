-- Barra lateral esquerda: ferramentas, desfazer/refazer e menu
local Buttons = require("src.ui.buttons")

local Toolbar = {}

function Toolbar.new(ed, r)
  local list = {}
  local function add(label, onTap, isActive, isEnabled)
    local i = #list
    list[i + 1] = Buttons.new({
      x = r.x, y = r.y + i * r.step, w = r.w, h = r.h,
      label = label, onTap = onTap, isActive = isActive, isEnabled = isEnabled,
    })
  end

  local defs = { { "pencil", "Lápis" }, { "eraser", "Borracha" }, { "bucket", "Balde" }, { "eyedropper", "Conta gotas" } }
  for _, d in ipairs(defs) do
    local name = d[1]
    add(d[2], function() ed:setTool(name) end, function() return ed.toolName == name end)
  end
  local basic = { pencil = true, eraser = true, bucket = true, eyedropper = true }
  add(function() return basic[ed.toolName] and "Formas" or ed:tool().label end,
    function() if not ed.drawing then ed:openToolPicker() end end,
    function() return not basic[ed.toolName] end)
  add("Desfazer", function() ed:undo() end, nil, function() return ed.history:canUndo() and not ed.drawing end)
  add("Refazer", function() ed:redo() end, nil, function() return ed.history:canRedo() and not ed.drawing end)
  add("Menu", function() ed:openMenu() end)

  return Buttons.group(list)
end

return Toolbar
