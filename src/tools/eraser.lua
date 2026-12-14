local Drawing = require("src.canvas.drawing")

return Drawing.strokeTool({
  name = "eraser", label = "Borracha", usesColor = false,
  color = function() return 0 end, -- 0 = transparente
})
