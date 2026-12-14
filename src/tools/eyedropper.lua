local T = require("src.i18n")
local Project = require("src.data.project")

local Eye = { name = "eyedropper", label = T("Conta-gotas"), usesColor = false }

function Eye.press(ed, x, y)
  local c = ed.project:getComposite(x, y)
  if not c then return end
  local r, g, b, a = Project.unpack(c)
  if a == 0 then
    ed:toast(T("Pixel transparente"))
    return
  end
  ed:setColor(r, g, b, a)
  ed:setTool(ed.prevTool, true)
end

return Eye
