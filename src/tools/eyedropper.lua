-- Conta-gotas: pega a cor do pixel sob o cursor e volta para a ferramenta anterior
local Project = require("src.data.project")

local Eye = { name = "eyedropper", label = "Conta-gotas", usesColor = false }

function Eye.press(ed, x, y)
  local c = ed.project:getComposite(x, y)
  if not c then return end
  local r, g, b, a = Project.unpack(c)
  if a == 0 then
    ed:toast("Pixel transparente")
    return
  end
  ed:setColor(r, g, b, a)
  ed:setTool(ed.prevTool, true)
end

return Eye
