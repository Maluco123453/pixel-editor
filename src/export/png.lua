-- Codifica o desenho em PNG (RGBA, preserva transparência) e entrega para a pasta Downloads
local Names = require("src.export.names")
local Downloads = require("src.export.downloads")

local PNG = {}
local SIGNATURE = "\137PNG\r\n\26\n"

-- Bytes do PNG em memória (nada é gravado aqui)
function PNG.encode(project)
  local data = project.imageData:encode("png")
  return data:getString()
end

-- Retorna true, info  |  false, "motivo"
function PNG.export(project, name)
  local base = Names.sanitize(name or project.name)
  if base == "" then base = Names.sanitize(project.name) end
  if base == "" then base = "desenho" end

  local ok, bytes = pcall(PNG.encode, project)
  if not ok or type(bytes) ~= "string" or bytes:sub(1, 8) ~= SIGNATURE then
    return false, "falha ao codificar o PNG"
  end
  return Downloads.save(base, bytes)
end

return PNG
