-- Dados do desenho: pixels empacotados (RGBA em um número) + ImageData/Image para render e PNG
local Project = {}
Project.__index = Project

local DIR = "projects"
local unpack = table.unpack or unpack

-- Cor empacotada: ((r*256+g)*256+b)*256+a  (0 = transparente). Sem bitops (compatível com LuaJIT/5.4)
function Project.pack(r, g, b, a)
  return ((r * 256 + g) * 256 + b) * 256 + a
end

function Project.unpack(c)
  local a = c % 256; c = (c - a) / 256
  local b = c % 256; c = (c - b) / 256
  local g = c % 256
  local r = (c - g) / 256
  return r, g, b, a
end

Project.MAX_SIZE = 256 -- teto por lado (memória e desempenho no celular)

function Project.validSize(w, h)
  local function ok(n) return type(n) == "number" and n == math.floor(n) and n >= 1 and n <= Project.MAX_SIZE end
  return ok(w) and ok(h)
end

function Project.new(w, h)
  assert(Project.validSize(w, h), "resolução inválida")
  local self = setmetatable({}, Project)
  self.w, self.h = w, h
  self.name = os.date("projeto_%Y%m%d_%H%M%S")
  self.layers = { Project.newLayer("Camada_1", w * h) }
  self.active, self.serial = 1, 1
  self.frame, self.nframes, self.fps = 1, 1, 8
  self:selectActive()
  self.imageData = love.image.newImageData(w, h)
  self.image = love.graphics.newImage(self.imageData)
  self.image:setFilter("nearest", "nearest")
  self.dirty = false
  return self
end

function Project:inBounds(x, y)
  return x >= 0 and y >= 0 and x < self.w and y < self.h
end

function Project:getPixel(x, y)
  if not self:inBounds(x, y) then return nil end
  return self.pixels[y * self.w + x + 1]
end

Project.MAX_FRAMES = 64
Project.MAX_CELLS = 4194304 -- pixels somando camadas x frames

function Project.fits(w, h, layers, frames)
  return frames <= Project.MAX_FRAMES and w * h * layers * frames <= Project.MAX_CELLS
end

function Project.blank(n)
  local px = {}
  for i = 1, n do px[i] = 0 end
  return px
end

function Project.copyPixels(src)
  local px = {}
  for i = 1, #src do px[i] = src[i] end
  return px
end

function Project.newLayer(name, n, frames)
  local cels = {}
  for f = 1, frames or 1 do cels[f] = Project.blank(n) end
  return { name = name, visible = true, opacity = 100, cels = cels }
end

-- self.pixels sempre aponta para a camada ativa (as ferramentas trabalham nela)
function Project:selectActive()
  self.pixels = self.layers[self.active].cels[self.frame]
end

function Project:goFrame(f)
  self.frame = f
  self:selectActive()
  self:composeAll()
end

-- Mistura a cor empacotada c (com a opacidade da camada) sobre r,g,b (0..255), a (0..1)
function Project.over(r, g, b, a, c, opacity)
  if c == 0 then return r, g, b, a end
  local sr, sg, sb, sa = Project.unpack(c)
  sa = sa / 255 * opacity / 100
  local k = a * (1 - sa)
  local na = sa + k
  if na == 0 then return 0, 0, 0, 0 end
  return (sr * sa + r * k) / na, (sg * sa + g * k) / na, (sb * sa + b * k) / na, na
end

-- Recalcula um pixel da imagem final (todas as camadas visíveis de um frame)
function Project:compose(i, frame, target)
  local r, g, b, a = 0, 0, 0, 0
  for _, l in ipairs(self.layers) do
    if l.visible then r, g, b, a = Project.over(r, g, b, a, l.cels[frame or self.frame][i], l.opacity) end
  end
  local x = (i - 1) % self.w
  ;(target or self.imageData):setPixel(x, (i - 1 - x) / self.w, r / 255, g / 255, b / 255, a)
  if not target then self.dirty = true end
end

function Project:composeAll()
  for i = 1, self.w * self.h do self:compose(i) end
end

function Project:renderFrame(f)
  local d = love.image.newImageData(self.w, self.h)
  for i = 1, self.w * self.h do self:compose(i, f, d) end
  local image = love.graphics.newImage(d)
  image:setFilter("nearest", "nearest")
  return image, d
end

function Project:getComposite(x, y)
  if not self:inBounds(x, y) then return nil end
  local r, g, b, a = self.imageData:getPixel(x, y)
  local function byte(v) return math.floor(v * 255 + 0.5) end
  return Project.pack(byte(r), byte(g), byte(b), byte(a))
end

-- target: tabela da camada a alterar (o histórico passa a camada original)
function Project:setIndex(i, c, target)
  (target or self.pixels)[i] = c
  self:compose(i)
end

local function copyLayers(layers)
  local out = {}
  for i, l in ipairs(layers) do
    out[i] = { name = l.name, visible = l.visible, opacity = l.opacity, cels = { unpack(l.cels) } }
  end
  return out
end

-- Estrutura das camadas (os pixels são compartilhados por referência)
function Project:snapshot()
  return { active = self.active, frame = self.frame, nframes = self.nframes, layers = copyLayers(self.layers) }
end

function Project:restore(s)
  self.layers, self.active = copyLayers(s.layers), s.active
  self.frame, self.nframes = s.frame, s.nframes
  self:selectActive()
  self:composeAll()
end

-- Envia as alterações para a GPU (uma vez por frame, só se mudou)
function Project:refresh()
  if self.dirty then
    self.image:replacePixels(self.imageData)
    self.dirty = false
  end
end

-- PXE3: "PXE3 w h camadas ativa frames frame fps\n" e, por camada,
-- "nome visível opacidade\n" + um bloco w*h*4 RGBA por frame
function Project:save()
  love.filesystem.createDirectory(DIR)
  local out = { string.format("PXE3 %d %d %d %d %d %d %d\n",
    self.w, self.h, #self.layers, self.active, self.nframes, self.frame, self.fps) }
  for _, l in ipairs(self.layers) do
    out[#out + 1] = string.format("%s %d %d\n", l.name, l.visible and 1 or 0, l.opacity)
    for f = 1, self.nframes do
      local bytes = {}
      for i = 1, self.w * self.h do bytes[i] = string.char(Project.unpack(l.cels[f][i])) end
      out[#out + 1] = table.concat(bytes)
    end
  end
  return love.filesystem.write(DIR .. "/" .. self.name .. ".pxe", table.concat(out))
end

-- Lê PXE3 e os formatos antigos PXE2 (um frame) e PXE1 (uma camada)
function Project.load(name)
  local data = love.filesystem.read(DIR .. "/" .. name .. ".pxe")
  if not data then return nil, "arquivo não encontrado" end
  local version = data:match("^PXE([123]) ")
  local head, pos = data:match("^PXE%d ([%d ]+)\n()")
  local v = {}
  for n in (head or ""):gmatch("%d+") do v[#v + 1] = tonumber(n) end
  local w, h, n, active = v[1], v[2], v[3] or 1, v[4] or 1
  local nf, frame, fps = v[5] or 1, v[6] or 1, v[7] or 8
  if not version or #v ~= ({ ["1"] = 2, ["2"] = 4, ["3"] = 7 })[version] or not Project.validSize(w, h)
    or n < 1 or n > 16 or active < 1 or active > n or nf < 1 or frame < 1 or frame > nf
    or fps < 1 or fps > 30 or not Project.fits(w, h, n, nf) then
    return nil, "formato inválido"
  end
  local p = Project.new(w, h)
  p.name, p.layers, p.nframes, p.frame, p.fps = name, {}, nf, frame, fps
  for k = 1, n do
    local l = Project.newLayer("Camada_1", w * h, nf)
    if version ~= "1" then
      local lname, vis, op, nextPos = data:match("^([%w_%-]+) ([01]) (%d+)\n()", pos)
      if not lname or tonumber(op) > 100 then return nil, "formato inválido" end
      l.name, l.visible, l.opacity, pos = lname, vis == "1", tonumber(op), nextPos
    end
    for f = 1, nf do
      if #data - pos + 1 < w * h * 4 then return nil, "arquivo incompleto" end
      for i = 1, w * h do
        local r, g, b, a = data:byte(pos, pos + 3)
        if a > 0 then l.cels[f][i] = Project.pack(r, g, b, a) end
        pos = pos + 4
      end
    end
    p.layers[k] = l
    p.serial = math.max(p.serial, k, tonumber(l.name:match("^Camada_(%d+)")) or 0)
  end
  p.active = active
  p:selectActive()
  p:composeAll()
  return p
end

function Project.list()
  local out = {}
  for _, f in ipairs(love.filesystem.getDirectoryItems(DIR)) do
    local n = f:match("^(.+)%.pxe$")
    if n then out[#out + 1] = n end
  end
  table.sort(out, function(a, b) return a > b end)
  return out
end

function Project.delete(name)
  return love.filesystem.remove(DIR .. "/" .. name .. ".pxe")
end

return Project
