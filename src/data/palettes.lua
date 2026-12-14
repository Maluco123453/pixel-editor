-- Paletas de 16 cores em arquivos de texto ("r g b" por linha)
local Palettes = {}
local DIR, CURRENT = "palettes", "paleta_atual.txt"

Palettes.DEFAULT = {
  { 26, 28, 44 }, { 93, 39, 93 }, { 177, 62, 83 }, { 239, 125, 87 },
  { 255, 205, 117 }, { 167, 240, 112 }, { 56, 183, 100 }, { 37, 113, 121 },
  { 41, 54, 111 }, { 59, 93, 201 }, { 65, 166, 246 }, { 115, 239, 247 },
  { 244, 244, 244 }, { 148, 176, 194 }, { 86, 108, 134 }, { 51, 60, 87 },
}

function Palettes.copy(src)
  local out = {}
  for i, c in ipairs(src) do out[i] = { c[1], c[2], c[3] } end
  return out
end

local function read(path)
  local data, out = love.filesystem.read(path), {}
  if not data then return nil end
  for r, g, b in data:gmatch("(%d+) (%d+) (%d+)") do
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if r > 255 or g > 255 or b > 255 then return nil end
    out[#out + 1] = { r, g, b }
  end
  return #out == 16 and out or nil
end

local function write(path, colors)
  local out = {}
  for i, c in ipairs(colors) do out[i] = c[1] .. " " .. c[2] .. " " .. c[3] end
  return love.filesystem.write(path, table.concat(out, "\n"))
end

local function path(name) return DIR .. "/" .. name .. ".pal" end

function Palettes.current() return read(CURRENT) or Palettes.copy(Palettes.DEFAULT) end
function Palettes.keep(colors) write(CURRENT, colors) end
function Palettes.load(name) return read(path(name)) end
function Palettes.save(name, colors) love.filesystem.createDirectory(DIR); return write(path(name), colors) end
function Palettes.delete(name) return love.filesystem.remove(path(name)) end
function Palettes.exists(name) return love.filesystem.read(path(name)) ~= nil end

function Palettes.list()
  local out = {}
  for _, f in ipairs(love.filesystem.getDirectoryItems(DIR)) do
    out[#out + 1] = f:match("^(.+)%.pal$")
  end
  table.sort(out)
  return out
end

return Palettes
