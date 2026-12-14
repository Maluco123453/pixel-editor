local T = require("src.i18n")
-- Grava arquivos na pasta pública Downloads (nunca na pasta de save do LÖVE)
--   Android: MediaStore (via JNI) e, se falhar, gravação direta em /storage/emulated/0/Download
--   Desktop: ~/Downloads (para testar fora do celular)
-- Só devolve sucesso quando o arquivo foi realmente confirmado no destino.
local Names = require("src.export.names")
local Android = require("src.export.android")

local Downloads = {}
Downloads.androidPublicDir = "/storage/emulated/0/Download"
Downloads.desktopDir = nil -- se nil: $HOME/Downloads ou %USERPROFILE%\Downloads
local INDEX = "export_index.txt" -- só lembra nomes já exportados (não guarda imagens)

function Downloads.isAndroid()
  return love.system and love.system.getOS() == "Android"
end

local function loadIndex()
  local idx = {}
  local data = love.filesystem.read(INDEX)
  if data then for line in data:gmatch("[^\n]+") do idx[line] = true end end
  return idx
end

local function saveIndex(idx)
  local list = {}
  for k in pairs(idx) do list[#list + 1] = k end
  table.sort(list)
  love.filesystem.write(INDEX, table.concat(list, "\n"))
end

local function exists(path)
  local f = io.open(path, "rb")
  if f then f:close() return true end
  return false
end

-- Escreve em uma pasta real, escolhendo nome livre, e relê o arquivo para confirmar o tamanho
local function writeDirect(dir, base, bytes, method)
  local name = Names.unique(base, ".png", function(n) return exists(dir .. "/" .. n) end)
  local path = dir .. "/" .. name
  local f, err = io.open(path, "wb")
  if not f then return nil, tostring(err) end
  local wrote, werr = f:write(bytes)
  f:close()
  if not wrote then os.remove(path) return nil, T("falha ao gravar: ") .. tostring(werr) end
  local rf = io.open(path, "rb")
  if not rf then return nil, T("arquivo não pôde ser relido após gravar") end
  local size = rf:seek("end")
  rf:close()
  if size ~= #bytes then return nil, T("tamanho gravado diferente do esperado") end
  return { name = name, location = path, path = path, method = method, verified = true }
end

local function desktopDir()
  if Downloads.desktopDir then return Downloads.desktopDir end
  local home = os.getenv("HOME") or os.getenv("USERPROFILE")
  return home and (home .. "/Downloads") or nil
end

-- Retorna true, info  |  false, "motivo"
function Downloads.save(base, bytes)
  if Downloads.isAndroid() then
    local index = loadIndex()
    local name = Names.unique(base, ".png", function(n) return index[n] == true end)
    local ok, info = Android.saveToDownloads(name, "image/png", bytes)
    if ok then
      index[name], index[info.name] = true, true
      saveIndex(index)
      return true, info
    end
    local direct, derr = writeDirect(Downloads.androidPublicDir, base, bytes, "arquivo direto")
    if direct then
      index[direct.name] = true
      saveIndex(index)
      return true, direct
    end
    return false, "MediaStore: " .. tostring(info) .. " | gravação direta: " .. tostring(derr)
  end

  local dir = desktopDir()
  if not dir then return false, T("pasta Downloads não encontrada") end
  local info, err = writeDirect(dir, base, bytes, "desktop")
  if info then return true, info end
  return false, tostring(err)
end

return Downloads
