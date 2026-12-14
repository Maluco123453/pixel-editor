local T = require("src.i18n")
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

  local defs = { { "pencil", T("Lápis") }, { "eraser", T("Borracha") }, { "bucket", T("Balde") }, { "eyedropper", T("Conta gotas") } }
  for _, d in ipairs(defs) do
    local name = d[1]
    add(d[2], function() ed:setTool(name) end, function() return ed.toolName == name end)
  end
  local basic = { pencil = true, eraser = true, bucket = true, eyedropper = true }
  add(function() return basic[ed.toolName] and T("Formas") or T(ed:tool().label) end,
    function() if not ed.drawing then ed:openToolPicker() end end,
    function() return not basic[ed.toolName] end)
  add(T("Desfazer"), function() ed:undo() end, nil, function() return ed.history:canUndo() and not ed.drawing end)
  add(T("Refazer"), function() ed:redo() end, nil, function() return ed.history:canRedo() and not ed.drawing end)
  add(T("Menu"), function() ed:openMenu() end)

  return Buttons.group(list)
end

return Toolbar
