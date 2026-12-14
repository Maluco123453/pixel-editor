-- Faixa de frames sob o canvas (só recebe toques quando aberta)
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local Frames = require("src.data.frames")
local Preview = require("src.ui.preview")

local Timeline = {}

function Timeline.new(ed)
  local list = {}
  local function button(x, w, label, onTap, isEnabled, isActive)
    list[#list + 1] = Buttons.new({ x = x, y = 312, w = w, h = 44, label = label, onTap = onTap,
      isEnabled = isEnabled, isActive = isActive })
  end
  local function p() return ed.project end
  button(66, 36, "<", function() ed:goFrame(p().frame - 1) end, function() return p().frame > 1 end)
  for k = 1, 5 do
    local function index() return math.floor((p().frame - 1) / 5) * 5 + k end
    local function exists() return index() <= p().nframes end
    button(106 + (k - 1) * 38, 36, function() return exists() and tostring(index()) or "" end,
      function() ed:goFrame(index()) end, exists, function() return index() == p().frame end)
  end
  button(296, 36, ">", function() ed:goFrame(p().frame + 1) end, function() return p().frame < p().nframes end)
  local function cost() return p().w * p().h * #p().layers end
  local function room() return Frames.room(p()) end
  button(336, 52, "Novo", function() ed:layerOp(Frames.add, cost()) end, room)
  button(390, 52, "Dupli car", function() ed:layerOp(Frames.duplicate, cost()) end, room)
  button(444, 52, "Excluir", function()
    ed:openModal(Modals.confirm(ed, "Excluir o frame " .. p().frame .. "?", function()
      ed:layerOp(Frames.delete, cost())
    end))
  end, function() return p().nframes > 1 end)
  button(498, 50, "Tocar", function() if not ed.drawing then ed:openModal(Preview.new(ed)) end end)

  local group = Buttons.group(list)
  return {
    press = function(_, id, x, y) return ed.timeline and group:press(id, x, y) end,
    move = function(_, id, x, y) group:move(id, x, y) end,
    release = function(_, id, x, y) group:release(id, x, y) end,
    draw = function() if ed.timeline then group:draw() end end,
  }
end

return Timeline
