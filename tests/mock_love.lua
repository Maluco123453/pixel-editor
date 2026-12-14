-- Simulação mínima da API do LÖVE para testar a lógica fora do LÖVE
local fs = {}   -- sistema de arquivos em memória
local function noop() end
local function font(size)
  local f = { size = size }
  function f:getHeight() return size end
  function f:getWidth(s) return #s * size * 0.55 end
  function f:getWrap(s, w) return w, { s } end
  function f:setFilter() end
  return f
end
local function imageData(w, h)
  local d = { w = w, h = h, px = {} }
  function d:setPixel(x, y, r, g, b, a)
    assert(x == math.floor(x) and y == math.floor(y) and x >= 0 and y >= 0 and x < w and y < h, "setPixel fora dos limites")
    d.px[y * w + x] = { r, g, b, a }
  end
  function d:getPixel(x, y) local p = d.px[y * w + x] or {0,0,0,0}; return p[1], p[2], p[3], p[4] end
  function d:encode(fmt, name)
    assert(fmt == "png")
    local bytes = "\137PNG\r\n\26\n" .. string.format("IHDR%dx%d", w, h) .. string.rep("\0", 64)
    if name then fs[name] = bytes end
    return { getString = function() return bytes end }
  end
  return d
end
love = {
  graphics = setmetatable({
    newFont = font, getFont = function() return font(11) end,
    getDimensions = function() return 800, 360 end,
    newImage = function(d) local i = {}; function i:setFilter() end; function i:replacePixels(x) assert(x.w == d.w and x.h == d.h) end; return i end,
  }, { __index = function() return noop end }),
  image = { newImageData = imageData },
  filesystem = {
    write = function(n, d) fs[n] = d; return true end,
    read = function(n) return fs[n] end,
    createDirectory = noop,
    getSaveDirectory = function() return "/save" end,
    remove = function(n) local ok = fs[n] ~= nil; fs[n] = nil; return ok end,
    getDirectoryItems = function(dir)
      local out = {}
      for k in pairs(fs) do local f = k:match("^" .. dir .. "/(.+)$"); if f then out[#out + 1] = f end end
      return out
    end,
  },
  system = { getOS = function() return "Linux" end },
  mouse = { isDown = function() return false end },
}
return fs
