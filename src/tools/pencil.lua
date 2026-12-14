local Drawing = require("src.canvas.drawing")

return Drawing.strokeTool({
  name = "pencil", label = "Lápis", usesColor = true,
  color = function(ed) return ed:packedColor() end,
})
