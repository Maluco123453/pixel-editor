-- Níveis de zoom inteiros (pixels de tela por pixel do desenho)
local Zoom = {}
Zoom.levels = { 1, 2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64, 80, 96 }

function Zoom.step(z, dir)
  local lv = Zoom.levels
  if dir > 0 then
    for i = 1, #lv do if lv[i] > z then return lv[i] end end
    return lv[#lv]
  end
  for i = #lv, 1, -1 do if lv[i] < z then return lv[i] end end
  return lv[1]
end

-- Maior zoom inteiro em que a imagem inteira cabe na área
function Zoom.fit(vw, vh, iw, ih)
  local z = math.floor(math.min(vw / iw, vh / ih))
  return math.max(1, math.min(z, 48))
end

return Zoom
