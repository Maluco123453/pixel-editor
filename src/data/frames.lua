-- Frames: cada camada tem um cel (tabela de pixels) próprio por frame
local Project = require("src.data.project")
local Frames = {}

function Frames.room(p) return Project.fits(p.w, p.h, #p.layers, p.nframes + 1) end

local function insert(p, make)
  if not Frames.room(p) then return false end
  for _, l in ipairs(p.layers) do table.insert(l.cels, p.frame + 1, make(l)) end
  p.nframes, p.frame = p.nframes + 1, p.frame + 1
end

function Frames.add(p) return insert(p, function() return Project.blank(p.w * p.h) end) end
function Frames.duplicate(p) return insert(p, function(l) return Project.copyPixels(l.cels[p.frame]) end) end

function Frames.delete(p)
  if p.nframes < 2 then return false end
  for _, l in ipairs(p.layers) do table.remove(l.cels, p.frame) end
  p.nframes = p.nframes - 1
  p.frame = math.min(p.frame, p.nframes)
end

return Frames
