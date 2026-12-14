-- Diálogo para digitar um nome de arquivo com teclado próprio (sem depender do teclado do sistema)
local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local Names = require("src.export.names")

local NameDialog = {}
local MAXLEN = 48
local ROWS = { "1234567890", "qwertyuiop", "asdfghjkl_", "zxcvbnm-" }

-- opts: title, initial, suffix (".png"), hint(nome) -> texto, confirmLabel, onConfirm(nome)
function NameDialog.new(ed, opts)
  local m = Modals.newModal(ed, 15, 8, 770, 344, opts.title)
  m.text = Names.sanitize(opts.initial or "")
  m.shift = false
  m.warn = nil

  function m:add(ch)
    if ch:match("^[%w_%-]$") and #self.text < MAXLEN then
      self.text = self.text .. ch
      self.warn = nil
    end
  end
  function m:backspace() self.text = self.text:sub(1, -2) end
  function m:onText(t) for ch in t:gmatch(".") do self:add(ch) end end
  function m:onKey(key)
    if key == "backspace" then self:backspace() return true end
    if key == "return" or key == "kpenter" then self:confirm() return true end
    return false
  end
  function m:confirm()
    local name = Names.sanitize(self.text)
    if name == "" then self.warn = "Digite um nome para o arquivo." return end
    ed:closeModal()
    opts.onConfirm(name)
  end

  local list = {}
  local function key(col, row, label, onTap, isActive)
    list[#list + 1] = Buttons.new({ x = 23 + col * 76, y = 100 + row * 46, w = 70, h = 40,
      label = label, onTap = onTap, isActive = isActive })
  end
  for r, s in ipairs(ROWS) do
    local off = (r == 4) and 1 or 0 -- última linha: Aa à esquerda, Apagar à direita
    for c = 1, #s do
      local ch = s:sub(c, c)
      key(c - 1 + off, r - 1,
        function() return m.shift and ch:upper() or ch end,
        function() m:add(m.shift and ch:upper() or ch) end)
    end
  end
  key(0, 3, "Aa", function() m.shift = not m.shift end, function() return m.shift end)
  key(9, 3, "Apagar", function() m:backspace() end)

  local function wide(x, w, label, onTap)
    list[#list + 1] = Buttons.new({ x = x, y = 292, w = w, h = 44, label = label, onTap = onTap })
  end
  wide(23, 150, "Cancelar", function() ed:closeModal() end)
  wide(183, 150, "Limpar", function() m.text = "" end)
  wide(343, 200, opts.resetLabel or "Nome do projeto", function() m.text = Names.sanitize(opts.initial or "") end)
  wide(553, 224, opts.confirmLabel or "OK", function() m:confirm() end)
  m.group = Buttons.group(list)

  function m:drawContent()
    local t = Buttons.theme
    love.graphics.setColor(t.pad)
    love.graphics.rectangle("fill", 23, 40, 754, 40, 6, 6)
    love.graphics.setColor(t.move)
    love.graphics.rectangle("line", 23, 40, 754, 40, 6, 6)
    love.graphics.setFont(ed.fontBig)
    love.graphics.setColor(t.text)
    love.graphics.print(self.text, 34, 50)
    local tx = 34 + ed.fontBig:getWidth(self.text)
    local now = (love.timer and love.timer.getTime()) or os.clock()
    if math.floor(now * 2) % 2 == 0 then love.graphics.rectangle("fill", tx + 1, 49, 2, 20) end
    love.graphics.setColor(t.textDim)
    love.graphics.print((opts.suffix or ""), tx + 8, 50)
    love.graphics.setFont(Buttons.font)
    if self.warn then
      love.graphics.setColor(1, 0.5, 0.4, 1)
      love.graphics.print(self.warn, 25, 84)
    elseif opts.hint then
      love.graphics.setColor(t.textDim)
      love.graphics.print(opts.hint(Names.sanitize(self.text)), 25, 84)
    end
  end

  return m
end

return NameDialog
