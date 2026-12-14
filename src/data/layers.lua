local T = require("src.i18n")
-- Operações de camadas. Regra: nunca alterar uma tabela de pixels existente aqui
-- (o histórico guarda referências a elas); mesclar/duplicar criam tabelas novas.
local Project = require("src.data.project")
local Layers = { MAX = 16 }

function Layers.room(p)
  return #p.layers < Layers.MAX and Project.fits(p.w, p.h, #p.layers + 1, p.nframes)
end

function Layers.add(p)
  if not Layers.room(p) then return false end
  p.serial = p.serial + 1
  table.insert(p.layers, p.active + 1, Project.newLayer(T("Camada_") .. p.serial, p.w * p.h, p.nframes))
  p.active = p.active + 1
end

function Layers.duplicate(p)
  if not Layers.room(p) then return false end
  local src, cels = p.layers[p.active], {}
  for f = 1, p.nframes do cels[f] = Project.copyPixels(src.cels[f]) end
  table.insert(p.layers, p.active + 1,
    { name = (src.name .. T("_copia")):sub(1, 48), visible = src.visible, opacity = src.opacity, cels = cels })
  p.active = p.active + 1
end

function Layers.delete(p)
  if #p.layers < 2 then return false end
  table.remove(p.layers, p.active)
  p.active = math.min(p.active, #p.layers)
end

-- dir = 1 sobe, -1 desce
function Layers.move(p, dir)
  local j = p.active + dir
  if not p.layers[j] then return false end
  p.layers[p.active], p.layers[j] = p.layers[j], p.layers[p.active]
  p.active = j
end

function Layers.canMerge(p)
  local up, low = p.layers[p.active], p.layers[p.active - 1]
  return low ~= nil and up.visible and low.visible
end

function Layers.mergeDown(p)
  if not Layers.canMerge(p) then return false end
  local up, low, cels = p.layers[p.active], p.layers[p.active - 1], {}
  for f = 1, p.nframes do
    local px = {}
    for i = 1, p.w * p.h do
      local r, g, b, a = Project.over(0, 0, 0, 0, low.cels[f][i], low.opacity)
      r, g, b, a = Project.over(r, g, b, a, up.cels[f][i], up.opacity)
      a = math.floor(a * 255 + 0.5)
      px[i] = a == 0 and 0 or Project.pack(math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5), a)
    end
    cels[f] = px
  end
  p.layers[p.active - 1] = { name = low.name, visible = true, opacity = 100, cels = cels }
  table.remove(p.layers, p.active)
  p.active = p.active - 1
end

return Layers
