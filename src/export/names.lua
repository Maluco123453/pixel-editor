-- Nomes de arquivo: limpeza e geração de nomes que não colidem
local Names = {}

-- Mantém só letras/números/_/- (seguro em qualquer sistema de arquivos)
function Names.sanitize(s)
  s = tostring(s or ""):gsub("[^%w_%-]", "_"):gsub("_+", "_")
  s = s:gsub("^_+", ""):gsub("_+$", "")
  return s:sub(1, 48)
end

-- taken(nome_completo) -> true se já existe. Devolve "base.ext", "base_2.ext", ...
function Names.unique(base, ext, taken)
  local name = base .. ext
  if not taken(name) then return name end
  for n = 2, 9999 do
    name = base .. "_" .. n .. ext
    if not taken(name) then return name end
  end
  return base .. "_" .. os.time() .. ext
end

return Names
