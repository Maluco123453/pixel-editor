local Buttons = require("src.ui.buttons")
local Modals = require("src.ui.modals")
local T = require("src.i18n")

local Settings = {}

local function dialog(ed, y, h, title, defs, hint)
  local m = Modals.newModal(ed, 160, y, 480, h, title)
  local list = {}
  for i, d in ipairs(defs) do
    list[i] = Buttons.new({ x = 190, y = y + 48 + (i - 1) * 68, w = 420, h = 58, label = d[1], onTap = d[2] })
  end
  m.group = Buttons.group(list)
  function m:drawContent()
    if hint then love.graphics.printf(hint, 170, y + h - 32, 460, "center") end
  end
  return m
end

-- Primeiro uso: idioma e depois forma de desenhar (não dá para pular)
function Settings.firstRun(ed)
  local function chooseInput()
    local function pick(mode) return function() ed:closeModal(); ed:configure("input", mode) end end
    local m = dialog(ed, 60, 230, T("Como você quer desenhar?"), {
      { T("Cursor + botão DESENHAR"), pick("cursor") }, { T("Toque direto na tela"), pick("touch") },
    }, T("Dá para mudar em Menu > Configurações."))
    m.locked = true
    ed:openModal(m)
  end
  if ed.settings.lang then return chooseInput() end
  local function pick(lang)
    return function()
      ed:configure("lang", lang)
      if not ed.modified then ed:newProject(ed.project.w, ed.project.h) end
      chooseInput()
    end
  end
  local m = dialog(ed, 70, 200, "Idioma / Language", { { "Português", pick("pt") }, { "English", pick("en") } })
  m.locked = true
  ed:openModal(m)
end

function Settings.new(ed)
  local s = ed.settings
  local function toggle(key, a, b)
    return function()
      ed:configure(key, s[key] == a and b or a)
      ed:openModal(Settings.new(ed))
    end
  end
  return dialog(ed, 50, 260, T("Configurações"), {
    { T("Idioma: Português"), toggle("lang", "pt", "en") },
    { T(ed.touchDraw and "Desenho: toque" or "Desenho: cursor"), toggle("input", "cursor", "touch") },
    { T("Fechar"), function() ed:closeModal() end },
  })
end

return Settings
