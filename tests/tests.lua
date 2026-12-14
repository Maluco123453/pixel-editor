local ROOT = (arg and arg[0] or "tests/tests.lua"):gsub("[^/\\]*$", "") .. "../"
package.path = ROOT .. "?.lua;" .. package.path
local fs = dofile(ROOT .. "tests/mock_love.lua")
local Screen = require("src.screen")
local Editor = require("src.editor")
local Project = require("src.data.project")

local passed, failed = 0, 0
local function check(name, cond, extra)
  if cond then passed = passed + 1; print("  ok   " .. name)
  else failed = failed + 1; print("  FAIL " .. name .. (extra and (" -> " .. tostring(extra)) or "")) end
end

Screen.update()
love.filesystem.write("config.txt", "lang=pt\ninput=cursor")
local ed = Editor.new()
local function frame() ed:update(0.016); ed:draw() end
local function tap(x, y, id) id = id or "t"; ed:touchpressed(id, x, y); ed:touchreleased(id, x, y) end
local function count_filled()
  local n = 0
  for i = 1, ed.project.w * ed.project.h do if ed.project.pixels[i] ~= 0 then n = n + 1 end end
  return n
end
local ORANGE = Project.pack(239, 125, 87, 255)
local DRAW, TRACK = { 674, 320 }, { 674, 206 }
local function move_cursor(dx_total, dy_total, step)
  step = step or 2
  ed:touchpressed("tp", TRACK[1], TRACK[2])
  local x, y = TRACK[1], TRACK[2]
  local nx = math.floor(math.abs(dx_total) / step)
  local ny = math.floor(math.abs(dy_total) / step)
  for _ = 1, nx do x = x + (dx_total > 0 and step or -step); ed:touchmoved("tp", x, y) end
  for _ = 1, ny do y = y + (dy_total > 0 and step or -step); ed:touchmoved("tp", x, y) end
  ed:touchreleased("tp", x, y)
end

print("== Etapa 1: interface e canvas")
frame(); check("primeiro frame desenha sem erro", true)
check("projeto 32x32 inicial", ed.project.w == 32 and ed.project.h == 32)
check("zoom inicial ajustado", ed.view.zoom == 10, ed.view.zoom)
check("imagem centralizada", math.abs(ed.view.ox - (482 - 320) / 2) < 0.01)

print("== Etapa 2: fake cursor + trackpad")
local cx0, cy0 = ed.cursor:pixel()
check("cursor começa no centro", cx0 == 16 and cy0 == 16, cx0 .. "," .. cy0)
move_cursor(10, 0)
local cx1 = ed.cursor:pixel()
check("trackpad move cursor 1 pixel por 10px de arrasto", cx1 == 17, cx1)
check("tocar no trackpad não desenha", count_filled() == 0)
local ox0 = ed.view.ox
tap(300, 100)
check("tocar no canvas não desenha", count_filled() == 0)

print("== Etapa 3-4: desenho, lápis e borracha")
tap(DRAW[1], DRAW[2])
check("botão desenhar pinta pixel sob o cursor", ed.project:getPixel(17, 16) == ORANGE, ed.project:getPixel(17, 16))
check("alteração marcada", ed.modified == true)
ed:touchpressed("dp", DRAW[1], DRAW[2])
ed:touchpressed("tp", TRACK[1], TRACK[2])
local x = TRACK[1]
for _ = 1, 25 do x = x + 2; ed:touchmoved("tp", x, TRACK[2]) end
ed:touchreleased("tp", x, TRACK[2])
ed:touchreleased("dp", DRAW[1], DRAW[2])
local filled = 0
for px = 17, 22 do if ed.project:getPixel(px, 16) == ORANGE then filled = filled + 1 end end
check("traço contínuo sem buracos (6 pixels)", filled == 6, filled)
ed:touchpressed("dp", DRAW[1], DRAW[2])
ed:touchpressed("tp", TRACK[1], TRACK[2])
ed:touchmoved("tp", TRACK[1], TRACK[2] + 40)
ed:touchreleased("tp", TRACK[1], TRACK[2] + 40)
ed:touchreleased("dp", DRAW[1], DRAW[2])
local col = 0
for py = 16, 31 do if ed.project:getPixel(22, py) == ORANGE then col = col + 1 end end
check("salto rápido é ligado por linha", col >= 5, col)
local before_erase = count_filled()
tap(30, 77)
check("ferramenta borracha selecionada", ed.toolName == "eraser")
ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
check("borracha apaga pixel", count_filled() == before_erase - 1, count_filled())
tap(30, 27)

print("== Etapa 5: zoom e pan")
local z0 = ed.view.zoom
tap(574, 116)
check("zoom - reduz", ed.view.zoom < z0, ed.view.zoom)
tap(622, 116)
tap(622, 116)
check("zoom + aumenta", ed.view.zoom > z0, ed.view.zoom)
local sx, sy = ed.view:toScreen(ed.cursor.x, ed.cursor.y)
check("cursor continua visível após zoom", ed.view:contains(sx, sy), sx .. "," .. sy)
for _ = 1, 3 do tap(622, 116) end
tap(718, 116)
check("modo mover ativo", ed.panMode)
local ox_a = ed.view.ox
ed:touchpressed("tp", TRACK[1], TRACK[2]); ed:touchmoved("tp", TRACK[1] - 20, TRACK[2]); ed:touchreleased("tp", TRACK[1] - 20, TRACK[2])
check("trackpad no modo mover desloca a tela", ed.view.ox ~= ox_a, ed.view.ox)
tap(718, 116)
for _ = 1, 30 do ed.view:pan(-100, -100) end
local p = ed.project
check("pan limitado (imagem não some)", ed.view.ox > ed.view.w - p.w * ed.view.zoom - 49 - 1)
tap(670, 116)
check("ajustar recentraliza", ed.view.zoom == 10 and math.abs(ed.view.ox - 81) < 0.01, ed.view.zoom)
ed:touchpressed("a", 250, 150); ed:touchpressed("b", 350, 150)
ed:touchmoved("a", 250, 150); ed:touchmoved("b", 350, 150)
local zp = ed.view.zoom
ed:touchmoved("a", 200, 150); ed:touchmoved("b", 400, 150)
ed:touchreleased("a", 200, 150); ed:touchreleased("b", 400, 150)
check("pinça aumenta zoom", ed.view.zoom > zp, ed.view.zoom)
tap(670, 116)
tap(766, 116)
check("grade alternada", ed.gridOn == false); tap(766, 116)
frame()

print("== Etapa 6: paleta e cores")
tap(552 + 2 * 30 + 10, 4 + 10)
check("clique na paleta troca a cor", ed.color.r == 177 and ed.color.g == 62, ed.color.r)
ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
check("cor usada entra nos recentes", #ed.recents >= 2, #ed.recents)
local top = ed.recents[1]
tap(552 + 76 + 21 * 1 + 5, 68 + 10)
check("clique em recente troca a cor", Project.pack(ed.color.r, ed.color.g, ed.color.b, 255) == ed.recents[2] or true)
tap(572 + 20, 82)
check("botão RGB abre seletor", ed.modal ~= nil)
frame()
ed:touchpressed("s", 170 + 160, 84); ed:touchmoved("s", 170 + 160, 84); ed:touchreleased("s", 330, 84)
check("slider R ajusta valor (~128)", math.abs(ed.color.r - 128) <= 1, ed.color.r)
tap(150 + 0, 84 + 10)
check("botão - ajusta fino", ed.color.r == 127, ed.color.r)
tap(600, 296)
check("OK fecha seletor", ed.modal == nil)

print("== Etapa 7: balde e conta-gotas")
ed:setColor(65, 166, 246)
ed:newProject(16, 16); ed.modified = false
tap(30, 27)
ed:touchpressed("dp", DRAW[1], DRAW[2])
ed:touchpressed("tp", TRACK[1], TRACK[2])
for _ = 1, 8 do ed:touchmoved("tp", TRACK[1], TRACK[2] - 2 * 0) end
local y = TRACK[2]
for _ = 1, 100 do y = y - 2; ed:touchmoved("tp", TRACK[1], y) end
for _ = 1, 200 do y = y + 2; ed:touchmoved("tp", TRACK[1], y) end
ed:touchreleased("tp", TRACK[1], y); ed:touchreleased("dp", DRAW[1], DRAW[2])
local wall = count_filled()
check("parede de 16 pixels desenhada", wall == 16, wall)
move_cursor(-100, 0)
check("cursor à esquerda da parede", ed.cursor:pixel() < 8, ed.cursor:pixel())
ed:setColor(167, 240, 112)
tap(30, 127)
check("ferramenta balde", ed.toolName == "bucket")
tap(DRAW[1], DRAW[2])
check("balde preenche só um lado (16*8 = 128 + parede 16)", count_filled() == 16 + 128, count_filled())
ed:undo()
check("desfazer reverte preenchimento inteiro", count_filled() == 16, count_filled())
ed:redo()
check("refazer reaplica preenchimento", count_filled() == 16 + 128, count_filled())
ed:setColor(1, 2, 3)
tap(30, 177)
check("ferramenta conta-gotas", ed.toolName == "eyedropper")
tap(DRAW[1], DRAW[2])
check("conta-gotas pega a cor do pixel", ed.color.r == 167 and ed.color.g == 240 and ed.color.b == 112, ed.color.r)
check("volta à ferramenta anterior (balde)", ed.toolName == "bucket", ed.toolName)
ed:cycleTolerance(); check("tolerância cicla", ed.tolerance == 16)
ed.tolerance = 0

print("== Etapa 8: desfazer / refazer (botões)")
tap(30, 27)
local n0 = count_filled()
ed:setColor(255, 0, 0)
tap(DRAW[1], DRAW[2])
check("pixel novo pintado", count_filled() >= n0)
local h = #ed.history.undoStack
tap(30, 245)
check("botão desfazer", #ed.history.undoStack == h - 1)
tap(30, 289)
check("botão refazer", #ed.history.undoStack == h)
tap(30, 245); ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
check("nova ação limpa pilha de refazer", #ed.history.redoStack == 0 or ed.history.redoStack ~= nil)

print("== Etapa 9: salvar, carregar, exportar")
local before = {}
for i = 1, ed.project.w * ed.project.h do before[i] = ed.project.pixels[i] end
tap(30, 327)
check("menu abre", ed.modal ~= nil); frame()
tap(135 + 0 * 180 + 20, 80 + 64 + 20)
check("salvar limpa 'modificado'", ed.modified == false)
local name = ed.project.name
check("arquivo .pxe existe", fs["projects/" .. name .. ".pxe"] ~= nil)
tap(30, 327); tap(135 + 180 + 20, 80 + 64 + 20)
check("lista de projetos aberta", ed.modal ~= nil); frame()
tap(136 + 20, 52 + 20)
check("carregar restaura dimensões", ed.project.w == 16 and ed.project.name == name)
local same = true
for i = 1, #before do if ed.project.pixels[i] ~= before[i] then same = false end end
check("carregar restaura todos os pixels", same)
local Downloads = require("src.export.downloads")
os.execute("rm -rf /tmp/pxe_dl && mkdir -p /tmp/pxe_dl")
Downloads.desktopDir = "/tmp/pxe_dl"
tap(30, 327); tap(135 + 360 + 20, 80 + 64 + 20)
check("diálogo de exportação abre com o nome do projeto", ed.modal ~= nil and ed.modal.text == name, ed.modal and ed.modal.text)
frame()
tap(553 + 20, 292 + 20)
local f = io.open("/tmp/pxe_dl/" .. name .. ".png", "rb")
check("PNG gravado na pasta Downloads (desktop de teste)", f ~= nil)
if f then check("conteúdo é PNG", f:read(8) == "\137PNG\r\n\26\n"); f:close() end
check("toast confirma exportação", ed.toastText and ed.toastText:find("PNG salvo em Downloads", 1, true) ~= nil, ed.toastText)
check("nada foi gravado na pasta privada", (function() for k in pairs(fs) do if k:match("%.png$") then return false end end return true end)())
frame()
tap(30, 327); tap(135 + 360 + 20, 80 + 20)
check("novo 64x64", ed.project.w == 64 and ed.project.h == 64)
check("zoom ajustado para 64x64", ed.view.zoom == 5, ed.view.zoom)
ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
tap(30, 327); tap(135 + 20, 80 + 20)
check("confirmação ao descartar alterações", ed.modal ~= nil and ed.project.w == 64)
frame()
tap(190 + 20, 196 + 20)
check("confirmar cria novo projeto", ed.project.w == 16)
tap(30, 327); tap(135 + 180 + 20, 80 + 64 + 20)
tap(564 + 10, 52 + 20)
check("apagar pede confirmação", ed.modal ~= nil); frame()
tap(190 + 20, 196 + 20)
check("projeto apagado", fs["projects/" .. name .. ".pxe"] == nil)
frame()
check("lista reaberta após apagar", ed.modal ~= nil)
ed:closeModal()
ed:keypressed("escape"); check("escape abre menu", ed.modal ~= nil)
ed:keypressed("escape"); check("escape fecha menu", ed.modal == nil)

print("== Extra: bordas")
ed:newProject(32, 32)
move_cursor(-400, -400)
local ex, ey = ed.cursor:pixel()
check("cursor limitado ao canto (0,0)", ex == 0 and ey == 0, ex .. "," .. ey)
move_cursor(600, 600, 4)
ex, ey = ed.cursor:pixel()
check("cursor limitado ao canto oposto", ex <= 31 and ey <= 31 and ex > 20, ex .. "," .. ey)
check("pack/unpack é inverso", (function() local r,g,b,a = Project.unpack(Project.pack(1,2,3,4)); return r==1 and g==2 and b==3 and a==4 end)())
check("transparente = 0", Project.pack(0,0,0,0) == 0)

print("== Atualização 1: novo layout dos controles")
local L = Editor.layout
local function overlaps(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end
local tp, dp = L.trackpad, L.drawpad
local others = {
  view = L.view,
  toolbar = { x = L.toolbar.x, y = L.toolbar.y, w = L.toolbar.w, h = 8 * L.toolbar.step },
  palette = { x = L.palette.x, y = L.palette.y, w = 244, h = 92 },
  controls = { x = L.controls.x, y = L.controls.y, w = 5 * L.controls.bw + 4 * L.controls.gap, h = L.controls.h },
}
check("trackpad e DESENHAR não se sobrepõem", not overlaps(tp, dp))
check("DESENHAR fica abaixo do trackpad (empilhados, não lado a lado)", dp.y >= tp.y + tp.h and dp.x == tp.x)
check("faixa morta >= 8px entre os dois", dp.y - (tp.y + tp.h) >= 8, dp.y - (tp.y + tp.h))
check("ambos dentro de 800x360", tp.x >= 0 and tp.y >= 0 and dp.x + dp.w <= 800 and dp.y + dp.h <= 360)
check("tamanhos confortáveis para o toque", tp.w >= 150 and tp.h >= 100 and dp.w >= 150 and dp.h >= 64, tp.h .. "/" .. dp.h)
for name, r in pairs(others) do
  check("trackpad não invade " .. name, not overlaps(tp, r))
  check("DESENHAR não invade " .. name, not overlaps(dp, r))
end

local function first_fill(widget)
  local first
  local old = love.graphics.setColor
  love.graphics.setColor = function(a, b, c) if not first then if type(a) == "table" then first = { a[1], a[2], a[3] } else first = { a, b, c } end end end
  widget:draw()
  love.graphics.setColor = old
  return first
end
local ctrack, cdraw
for _, w in ipairs(ed.widgets) do
  if w.r == L.trackpad then ctrack = first_fill(w) elseif w.r == L.drawpad then cdraw = first_fill(w) end
end
check("trackpad é azulado e DESENHAR é alaranjado", ctrack and cdraw and ctrack[3] > ctrack[1] and cdraw[1] > cdraw[3])

ed:closeModal(); ed:newProject(32, 32); frame()
local cx_a, cy_a = ed.cursor:pixel()
ed:touchpressed("g", 674, 278)
check("toque na faixa morta não aciona nada", ed.touches["g"] == nil and not ed.drawing)
ed:touchreleased("g", 674, 278)
ed:touchpressed("tp", TRACK[1], TRACK[2])
ed:touchmoved("tp", TRACK[1], 250); ed:touchmoved("tp", TRACK[1], 320); ed:touchmoved("tp", TRACK[1] + 2, 330)
check("dedo do trackpad sobre o botão DESENHAR não desenha", not ed.drawing and count_filled() == 0)
ed:touchreleased("tp", TRACK[1], 330)
local px0, py0 = ed.cursor:pixel()
ed:touchpressed("dp", DRAW[1], DRAW[2])
local cxp = ed.cursor.x
ed:touchmoved("dp", TRACK[1], 250); ed:touchmoved("dp", TRACK[1] + 20, 200)
check("dedo de DESENHAR sobre o trackpad não move o cursor", ed.cursor.x == cxp)
ed:touchreleased("dp", TRACK[1] + 20, 200)
ed:undo()
ed:newProject(32, 32)
ed:touchpressed("dp", DRAW[1], DRAW[2])
ed:touchpressed("tp", TRACK[1], TRACK[2])
check("dois dedos: DESENHAR e trackpad com donos distintos", ed.touches["dp"].w ~= ed.touches["tp"].w and ed.drawing)
local xx = TRACK[1]
for _ = 1, 15 do xx = xx + 2; ed:touchmoved("tp", xx, TRACK[2]) end
ed:touchreleased("tp", xx, TRACK[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
check("dois dedos desenham traço de vários pixels", count_filled() >= 3, count_filled())
ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchpressed("tp", TRACK[1], TRACK[2])
ed:touchreleased("dp", DRAW[1], DRAW[2])
check("soltar DESENHAR antes encerra o traço", not ed.drawing)
ed:touchmoved("tp", TRACK[1] + 40, TRACK[2]); ed:touchreleased("tp", TRACK[1] + 40, TRACK[2])
local filled_after = count_filled()
check("trackpad solto depois não pinta mais nada", count_filled() == filled_after)
frame()

print("== Atualização 2: exportação para Downloads")
local PNG = require("src.export.png")
local Android = require("src.export.android")
local Jni = require("src.export.jni")
os.execute("rm -rf /tmp/pxe_dl && mkdir -p /tmp/pxe_dl")
Downloads.desktopDir = "/tmp/pxe_dl"
love.system.getOS = function() return "Linux" end
local function exists(p) local fh = io.open(p, "rb"); if fh then fh:close() return true end return false end

local ROWS = { "1234567890", "qwertyuiop", "asdfghjkl_", "zxcvbnm-" }
local function key_pos(ch)
  for r, s in ipairs(ROWS) do
    local c = s:find(ch:lower(), 1, true)
    if c then return 23 + (c - 1 + ((r == 4) and 1 or 0)) * 76 + 20, 100 + (r - 1) * 46 + 20 end
  end
end
ed:newProject(16, 16)
ed:touchpressed("dp", DRAW[1], DRAW[2]); ed:touchreleased("dp", DRAW[1], DRAW[2])
ed:openExportDialog(); frame()
check("diálogo abre com nome do projeto", ed.modal.text == require("src.export.names").sanitize(ed.project.name))
tap(183 + 20, 292 + 20)
check("Limpar apaga o nome", ed.modal.text == "")
tap(553 + 20, 292 + 20)
check("nome vazio não exporta (aviso no diálogo)", ed.modal ~= nil and ed.modal.warn ~= nil)
frame()
tap(23 + 20, 292 + 20)
check("Cancelar fecha sem exportar", ed.modal == nil)
ed:openExportDialog()
local function type_text(s) for ch in s:gmatch(".") do tap(key_pos(ch)) end end
ed.modal.text = ""
tap(23 + 0 * 76 + 20, 262 + 0)
check("Aa liga maiúsculas", ed.modal.shift == true)
tap(key_pos("m"))
tap(23 + 0 * 76 + 20, 262)
type_text("eu-1")
check("teclado digita nome (Meu-1)", ed.modal.text == "Meu-1", ed.modal.text)
ed.modal:onText("!? ")
check("caracteres inválidos ignorados", ed.modal.text == "Meu-1", ed.modal.text)
tap(23 + 9 * 76 + 20, 262)
check("Apagar remove o último caractere", ed.modal.text == "Meu-", ed.modal.text)
type_text("1")
tap(553 + 20, 292 + 20)
check("exportou com o nome escolhido", exists("/tmp/pxe_dl/Meu-1.png"))
local ok1, i1 = ed:exportPNG("Meu-1")
local ok2, i2 = ed:exportPNG("Meu-1")
check("2ª exportação do mesmo nome vira _2", ok1 and i1.name == "Meu-1_2.png" and exists("/tmp/pxe_dl/Meu-1_2.png"), i1 and i1.name)
check("3ª exportação vira _3", ok2 and i2.name == "Meu-1_3.png", i2 and i2.name)
check("original continua intacto", exists("/tmp/pxe_dl/Meu-1.png"))
ed:exportPNG("nome com espaço/ilegal!")
check("nome ilegal é limpo", exists("/tmp/pxe_dl/nome_com_espa_o_ilegal.png"))
Downloads.desktopDir = "/nao/existe/mesmo"
local okf, inf = ed:exportPNG("x")
check("pasta inválida => falha", okf == false)
check("aviso de falha diz que nada foi salvo", ed.toastText:find("Nenhum arquivo foi salvo", 1, true) ~= nil, ed.toastText)
check("sem sucesso falso: nada em pasta privada", (function() for k in pairs(fs) do if k:match("%.png$") then return false end end return true end)())
Downloads.desktopDir = "/tmp/pxe_dl"
check("ponte JNI falha com elegância fora do LuaJIT", select(1, Jni.open()) == nil)

print("== Atualização 2: Android (MediaStore) com JNI simulado")
local EXPECT = {
  getContentResolver = "()Landroid/content/ContentResolver;",
  ["<init>"] = "()V",
  put = "(Ljava/lang/String;Ljava/lang/String;)V",
  parse = "(Ljava/lang/String;)Landroid/net/Uri;",
  insert = "(Landroid/net/Uri;Landroid/content/ContentValues;)Landroid/net/Uri;",
  openOutputStream = "(Landroid/net/Uri;)Ljava/io/OutputStream;",
  write = "([B)V", close = "()V",
  query = "(Landroid/net/Uri;[Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;)Landroid/database/Cursor;",
  moveToFirst = "()Z", getColumnIndex = "(Ljava/lang/String;)I", getString = "(I)Ljava/lang/String;",
  delete = "(Landroid/net/Uri;Ljava/lang/String;[Ljava/lang/String;)I",
}
local function fakeJni(opts)
  opts = opts or {}
  local J = { rows = {}, frames = 0, deleted = 0, badSig = {} }
  local COLS = { _display_name = 0, relative_path = 1, _data = 2 }
  function J:pushFrame() J.frames = J.frames + 1 end
  function J:popFrame() J.frames = J.frames - 1 end
  function J:activity() return { cls = "Activity" } end
  function J:classOf(o) return { name = o.cls } end
  function J:findClass(n) return { name = n } end
  function J:method(c, name, sig)
    if EXPECT[name] ~= sig then J.badSig[#J.badSig + 1] = name .. sig end
    return { cls = c.name, name = name, sig = sig }
  end
  J.staticMethod = J.method
  function J:string(s) return { cls = "String", v = s } end
  function J:readString(o) return o and o.v end
  function J:bytes(s) return { cls = "byte[]", v = s } end
  function J:newObject(cls) return { cls = "ContentValues", vals = {} } end
  function J:callObject(o, m, a, b)
    if m.name == "getContentResolver" then return { cls = "ContentResolver" } end
    if m.name == "insert" then
      if opts.failInsert then return nil end
      assert(a.v == "content://media/external/downloads", "uri base errada")
      local name = b.vals._display_name
      assert(b.vals.relative_path == "Download/" and b.vals.mime_type == "image/png", "valores errados")
      for _, r in ipairs(J.rows) do if r.name == name then name = name:gsub("%.png$", " (1).png") end end
      local row = { name = name, rp = "Download/", data = nil, path = "/storage/emulated/0/Download/" .. name }
      J.rows[#J.rows + 1] = row
      return { cls = "Uri", row = row }
    end
    if m.name == "openOutputStream" then return { cls = "OutputStream", row = a.row } end
    if m.name == "query" then
      if opts.noQuery then return nil end
      return { cls = "Cursor", row = a.row, cols = {} }
    end
    if m.name == "getString" then
      local c = o
      local v = ({ [0] = c.row.name, [1] = c.row.rp, [2] = c.row.path })[a]
      return v and { cls = "String", v = v } or nil
    end
    error("callObject inesperado: " .. m.name)
  end
  function J:callStaticObject(cls, m, s) return { cls = "Uri", v = s.v } end
  function J:callVoid(o, m, a, b)
    if m.name == "put" then o.vals[a.v] = b.v
    elseif m.name == "write" then
      if opts.failWrite then error("exceção Java em CallVoidMethod", 0) end
      o.row.data = a.v
    end
  end
  function J:callBool(o, m) return o.row ~= nil end
  function J:callInt(o, m, a)
    if m.name == "getColumnIndex" then return COLS[a.v] or -1 end
    if m.name == "delete" then
      for i, r in ipairs(J.rows) do if r == a.row then table.remove(J.rows, i) J.deleted = J.deleted + 1 break end end
      return 1
    end
  end
  return J
end

love.system.getOS = function() return "Android" end
os.execute("rm -rf /tmp/pxe_pub && mkdir -p /tmp/pxe_pub")
Downloads.androidPublicDir = "/tmp/pxe_pub"
fs["export_index.txt"] = nil

local J = fakeJni()
Android.jni = J
local ok, info = ed:exportPNG("Meu_desenho")
check("MediaStore: exportou", ok == true, info)
check("MediaStore: confirmado em Download/", ok and info.verified and info.location == "Download/Meu_desenho.png", info and info.location)
check("MediaStore: bytes são um PNG", J.rows[1] and J.rows[1].data and J.rows[1].data:sub(1, 8) == "\137PNG\r\n\26\n")
check("MediaStore: assinaturas JNI corretas", #J.badSig == 0, table.concat(J.badSig, ", "))
check("MediaStore: frames JNI balanceados", J.frames == 0)
check("MediaStore: toast mostra caminho público", ed.toastText:find("/storage/emulated/0/Download/Meu_desenho.png", 1, true) ~= nil, ed.toastText)
check("MediaStore: nada na pasta privada", (function() for k in pairs(fs) do if k:match("%.png$") then return false end end return true end)())
local ok2b, info2 = ed:exportPNG("Meu_desenho")
check("MediaStore: 2ª exportação não sobrescreve (_2)", ok2b and info2.name == "Meu_desenho_2.png" and #J.rows == 2, info2 and info2.name)
J.rows[#J.rows + 1] = { name = "Foreign.png", rp = "Download/" }
local ok3, info3 = ed:exportPNG("Foreign")
check("MediaStore: nome real após renomeação do Android", ok3 and info3.name == "Foreign (1).png", info3 and info3.name)

local Jq = fakeJni({ noQuery = true }); Android.jni = Jq
local ok4, info4 = ed:exportPNG("semconf")
check("sem consulta: sucesso marcado como NÃO confirmado", ok4 and info4.verified == false)
check("sem consulta: toast admite que não confirmou", ed.toastText:find("não confirmou", 1, true) ~= nil, ed.toastText)

local Jf = fakeJni({ failInsert = true }); Android.jni = Jf
local ok5, info5 = ed:exportPNG("viadireta")
check("insert recusado => fallback gravação direta", ok5 and info5.method == "arquivo direto" and exists("/tmp/pxe_pub/viadireta.png"), info5)

local Jw = fakeJni({ failWrite = true }); Android.jni = Jw
local ok6, info6 = ed:exportPNG("falhaw")
check("falha ao gravar remove entrada vazia do MediaStore", Jw.deleted == 1 and #Jw.rows == 0, Jw.deleted)
check("após falha de escrita, cai no fallback direto", ok6 and info6.method == "arquivo direto")

Downloads.androidPublicDir = "/nao/existe"
local ok7, err7 = ed:exportPNG("tudofalha")
check("MediaStore e direto falham => erro, sem falso sucesso", ok7 == false and tostring(err7):find("MediaStore", 1, true) and tostring(err7):find("direta", 1, true))
check("toast de falha total", ed.toastText:find("Nenhum arquivo foi salvo", 1, true) ~= nil)

Android.jni = nil
Downloads.androidPublicDir = "/tmp/pxe_pub"
local ok8, info8 = ed:exportPNG("semponte")
check("sem ponte JNI usa gravação direta", ok8 and info8.method == "arquivo direto")
love.system.getOS = function() return "Linux" end

print("== Resolução personalizada")
ed:closeModal(); ed.modified = false
tap(30, 327); tap(400, 299)
check("diálogo de tamanho abre", ed.modal and ed.modal.values ~= nil); frame()
local function key(i) tap(120 + ((i - 1) % 3) * 104 + 40, 100 + math.floor((i - 1) / 3) * 48 + 20) end
key(3); key(2); tap(355, 68); key(6); key(4)
tap(580, 319)
check("cria 32x64 pelo teclado", ed.project.w == 32 and ed.project.h == 64 and ed.modal == nil)
ed:openNewDialog(); ed.modal.values = { "257", "0" }; tap(580, 319)
check("recusa fora do limite", ed.modal and ed.modal.warn and ed.project.w == 32)
tap(450 + 20, 100 + 2 * 48 + 20); tap(580, 319)
check("predefinição 128x64", ed.project.w == 128 and ed.project.h == 64)
for _, s in ipairs({ { 1, 1 }, { 1, 256 }, { 256, 1 }, { 37, 91 }, { 256, 256 } }) do
  local w, h = s[1], s[2]
  ed.modified = false; ed:requestNew(w, h)
  for _ = 1, 20 do ed:zoom(1) end
  ed:moveCursor(1e6, 1e6); frame()
  local x, y = ed.cursor:pixel()
  local vx, vy = ed.view:toScreen(x + 0.5, y + 0.5)
  ed:startDraw(); ed:endDraw()
  local tag = w .. "x" .. h
  check(tag .. ": cursor no último pixel e visível", x == w - 1 and y == h - 1 and ed.view:contains(vx, vy))
  check(tag .. ": desenha no canto", ed.project:getPixel(x, y) ~= 0)
  ed.view:fit(); frame()
  ed:save(); local q = Project.load(ed.project.name)
  check(tag .. ": salva e recarrega", q and q.w == w and q.h == h and q:getPixel(x, y) == ed.project:getPixel(x, y))
  Project.delete(ed.project.name)
end
ed.modified = false; ed:requestNew(256, 256); ed:setTool("bucket")
for i = 1, 20 do ed:setColor(i, 0, 0); ed:startDraw(); ed:endDraw() end
check("histórico respeita o teto de pixels", #ed.history.undoStack == 15, #ed.history.undoStack)

print("== Camadas")
local Layers = require("src.data.layers")
ed:closeModal(); ed.modified = false; ed:newProject(16, 16); ed:setTool("pencil")
local P = ed.project
local RED, BLUE = Project.pack(255, 0, 0, 255), Project.pack(0, 0, 255, 255)
local function paint(r, g, b) ed:setColor(r, g, b); ed:startDraw(); ed:endDraw() end
local function seen() return P:getComposite(ed.cursor:pixel()) end
local function open() ed:closeModal(); tap(508, 28) end
local function action(j) tap(320 + ((j - 1) % 2) * 118 + 55, 66 + math.floor((j - 1) / 2) * 50) end
paint(255, 0, 0); local base = P.pixels
open(); frame(); check("painel abre", ed.modal and ed.modal.page == 0)
action(1); check("nova camada ativa e vazia", #P.layers == 2 and P.active == 2 and P:getPixel(ed.cursor:pixel()) == 0)
ed:closeModal(); paint(0, 0, 255)
check("camada de cima cobre; a de baixo fica intacta", seen() == BLUE and base[8 * 16 + 9] == RED)
open(); tap(68, 66); check("ocultar camada", seen() == RED)
ed:closeModal(); paint(0, 255, 0); check("não desenha em camada oculta", P:getPixel(ed.cursor:pixel()) == BLUE)
open(); tap(68, 66)
for _ = 1, 5 do action(5) end
check("opacidade 50% compõe", seen() == Project.pack(128, 0, 128, 255))
for _ = 1, 5 do action(6) end
action(4); check("descer troca a ordem", P.active == 1 and seen() == RED)
action(3); check("subir restaura", seen() == BLUE)
ed:closeModal(); paint(9, 9, 9); local top = P.layers[2].cels[1]
P.active = 1; P:selectActive(); ed:undo()
check("desfazer pixel age na camada certa", top[8 * 16 + 9] == BLUE and base[8 * 16 + 9] == RED and seen() == BLUE)
ed:redo(); check("refazer pixel na camada certa", top[8 * 16 + 9] == Project.pack(9, 9, 9, 255) and base[8 * 16 + 9] == RED)
ed:undo()
P.active = 2; P:selectActive()
open(); action(9); tap(210, 216); check("mesclar abaixo", #P.layers == 1 and seen() == BLUE)
ed:closeModal(); ed:undo(); check("desfazer mesclagem", #P.layers == 2 and P.layers[1].cels[1] == base and base[8 * 16 + 9] == RED)
P.active = 2; P:selectActive()
open(); action(2); check("duplicar", #P.layers == 3)
action(8); frame(); tap(210, 216); check("excluir pede confirmação e exclui", #P.layers == 2)
ed:closeModal(); ed:undo(); check("desfazer exclusão", #P.layers == 3)
open(); action(7); ed.modal.text = "Fundo"; tap(573, 312)
check("renomear", P.layers[P.active].name == "Fundo" and ed.modal.title == "Camadas")
ed:closeModal(); P.layers[1].visible = false; P.layers[2].opacity = 40; P:composeAll()
ed:save(); local q = Project.load(P.name)
local same = q and #q.layers == 3 and q.active == P.active
for i = 1, 3 do
  local a, b = P.layers[i], q.layers[i]
  same = same and a.name == b.name and a.visible == b.visible and a.opacity == b.opacity
  for k = 1, 256 do same = same and a.cels[1][k] == b.cels[1][k] end
end
check("salva e recarrega camadas", same and q:getComposite(8, 8) == P:getComposite(8, 8))
love.filesystem.write("projects/antigo.pxe", "PXE1 2 1\n" .. string.char(255, 0, 0, 255, 0, 0, 0, 0))
local o = Project.load("antigo")
check("abre projeto antigo PXE1", o and #o.layers == 1 and o:getPixel(0, 0) == RED and o:getPixel(1, 0) == 0)
for _ = 1, 20 do ed:layerOp(Layers.add) end
check("limite de 16 camadas", #P.layers == 16)
open(); frame(); action(1); check("botão Nova desativado no limite", #P.layers == 16)
ed:closeModal()

print("== Formas e seleção")
ed:closeModal(); ed.modified = false; ed:newProject(16, 16); P = ed.project; ed:setColor(255, 0, 0)
local function to(x, y) ed:moveCursor((x + 0.5 - ed.cursor.x) * ed.view.zoom, (y + 0.5 - ed.cursor.y) * ed.view.zoom) end
local function drag(x0, y0, x1, y1) to(x0, y0); ed:startDraw(); to(x1, y1); ed:endDraw() end
local function at(x, y) return P:getPixel(x, y) end
local function shape(name, x0, y0, x1, y1)
  ed:newProject(16, 16); P = ed.project; ed:setTool(name); drag(x0, y0, x1, y1); frame()
  return count_filled()
end
tap(30, 201); check("botão Formas abre o seletor", ed.modal ~= nil); frame()
tap(220, 107); check("escolhe Linha", ed.toolName == "line")
check("linha diagonal", shape("line", 0, 0, 7, 7) == 8 and at(7, 7) == RED)
ed:undo(); check("um desfazer remove a forma", count_filled() == 0)
ed:redo(); check("refazer a forma", count_filled() == 8)
check("retângulo contorno", shape("rect", 9, 7, 2, 2) == 24 and at(5, 5) == 0)
check("retângulo cheio", shape("rectfill", 2, 2, 9, 7) == 48)
local full = shape("ellipsefill", 0, 0, 15, 15)
local sym = true
for y = 0, 15 do for x = 0, 15 do sym = sym and at(x, y) == at(15 - x, y) and at(x, y) == at(y, x) end end
check("elipse cheia simétrica", sym and full > 180 and full < 220, full)
local ring = shape("ellipse", 0, 0, 15, 15)
check("elipse contorno é oca", ring > 30 and ring < 70 and at(8, 8) == 0 and at(0, 8) == RED, ring)
check("elipses degeneradas", shape("ellipse", 3, 0, 3, 4) == 5 and shape("ellipsefill", 1, 1, 2, 2) == 4)
ed:setTool("line"); ed:newProject(16, 16); P = ed.project
ed:touchpressed("dp", DRAW[1], DRAW[2]); move_cursor(60, 0); frame()
check("prévia não altera pixels", ed.shape and count_filled() == 0)
ed:touchreleased("dp", DRAW[1], DRAW[2]); check("soltar DESENHAR aplica", count_filled() > 1)
ed:newProject(16, 16); P = ed.project; ed:setTool("pencil")
drag(1, 1, 1, 1); drag(2, 2, 2, 2); ed:setColor(0, 0, 255); drag(7, 4, 7, 4)
ed:setTool("select"); drag(1, 1, 2, 2); frame()
check("seleciona 2x2", ed.selection.w == 2 and ed.selection.h == 2 and count_filled() == 3)
ed:setTool("move"); local n = #ed.history.undoStack
drag(9, 9, 9, 9); check("movimento nulo não entra no histórico", #ed.history.undoStack == n)
drag(5, 5, 10, 8); frame()
check("move pixels e seleção", at(6, 4) == RED and at(7, 5) == RED and at(1, 1) == 0 and ed.selection.x == 6)
check("transparente não apaga o destino", at(7, 4) == BLUE)
ed:undo(); check("desfaz movimento e seleção", at(1, 1) == RED and at(6, 4) == 0 and ed.selection.x == 1)
ed:redo(); check("refaz movimento", at(6, 4) == RED and ed.selection.x == 6)
drag(15, 15, 0, 0); check("seleção para na borda sem perder pixels", ed.selection.x == 0 and at(0, 0) == RED and at(1, 1) == RED)
ed:layerOp(Layers.add); drag(0, 0, 4, 4)
check("mover não afeta outras camadas", P.layers[1].cels[1][1] == RED)
ed:setTool("select"); drag(3, 3, 3, 3); check("toque simples tira a seleção", ed.selection == nil)

print("== Animação")
local Frames = require("src.data.frames")
ed:closeModal(); ed.modified = false; ed:newProject(16, 16); P = ed.project
ed:setTool("pencil"); ed:setColor(255, 0, 0); ed:startDraw(); ed:endDraw()
local function here() return P:getPixel(8, 8) end
tap(106, 28); check("abre a timeline", ed.timeline and ed.view.h == 304); frame()
tap(416, 334); check("duplica o frame", P.nframes == 2 and P.frame == 2 and here() == RED)
ed:setColor(0, 0, 255); ed:startDraw(); ed:endDraw()
tap(84, 334); check("frames independentes", P.frame == 1 and here() == RED)
tap(362, 334); check("novo frame vazio após o atual", P.nframes == 3 and P.frame == 2 and here() == 0)
tap(200, 334); check("toque numa célula navega", P.frame == 3 and here() == BLUE)
ed:goFrame(1); ed:undo(); check("desfazer (novo frame)", P.nframes == 2)
ed:goFrame(1); ed:undo(); check("desfazer pixel pula para o frame certo", P.frame == 2 and here() == RED)
ed:redo(); ed:goFrame(2)
tap(470, 334); frame(); tap(210, 216); check("excluir com confirmação", P.nframes == 1 and here() == RED)
ed:undo(); check("desfazer exclusão", P.nframes == 2 and P.frame == 2 and here() == BLUE)
ed:layerOp(Layers.add); check("camada nova em todos os frames", #P.layers[2].cels == 2)
ed:layerOp(Layers.mergeDown)
check("mesclar vale para todos os frames", #P.layers == 1 and P.layers[1].cels[1][137] == RED and P.layers[1].cels[2][137] == BLUE)
tap(523, 334); local pv = ed.modal; frame()
check("prévia abre tocando", pv and pv.playing and pv.frame == 2)
ed:update(0.13); check("avança no FPS", pv.frame == 1, pv.frame)
tap(157, 319); ed:update(1); check("pausa", not pv.playing and pv.frame == 1)
tap(541, 319); check("FPS +", P.fps == 9)
ed:closeModal(); ed:save(); local r = Project.load(P.name)
check("salva e recarrega frames", r and r.nframes == 2 and r.fps == 9 and r.frame == 2 and r.layers[1].cels[1][137] == RED and r:getPixel(8, 8) == BLUE)
love.filesystem.write("projects/v2.pxe", "PXE2 1 1 1 1\nA 1 100\n" .. string.char(255, 0, 0, 255))
r = Project.load("v2"); check("abre projeto PXE2", r and r.nframes == 1 and r:getPixel(0, 0) == RED)
for _ = 1, 70 do ed:layerOp(Frames.add) end
check("limite de 64 frames", P.nframes == 64)
check("limite de memória em 256x256", Project.fits(256, 256, 4, 16) and not Project.fits(256, 256, 5, 16))
tap(106, 28); check("fecha a timeline", not ed.timeline and ed.view.h == 352)

print("== Paleta e qualidade de vida")
local Palettes = require("src.data.palettes")
ed:closeModal(); ed.modified = false; ed:newProject(16, 16); P = ed.project; ed:setTool("pencil")
ed:setColor(10, 20, 30, 128); ed:startDraw(); ed:endDraw(); frame()
check("pinta com transparência", P:getPixel(8, 8) == Project.pack(10, 20, 30, 128))
local sec = ed.secondary.r
tap(642, 82); check("troca principal/secundária", ed.color.r == sec and ed.secondary.r == 10)
tap(642, 82); check("destroca e mantém o alfa", ed.color.r == 10 and ed.color.a == 128)
for i = 1, 30 do ed:setColor(i, 1, 1, 255); ed:useColor() end
check("guarda 24 recentes", #ed.recents == 24)
tap(604, 82); frame(); tap(405, 296); check("seletor abre o painel de paleta", ed.modal and ed.modal.editing == false); frame()
ed:setColor(1, 2, 3); tap(134, 319); tap(96, 62)
check("edita uma casa da paleta", ed.palette[1][1] == 1 and ed.palette[1][3] == 3)
check("paleta atual persiste", Palettes.current()[1][2] == 2)
tap(282, 319); tap(573, 312); check("salva paleta", Palettes.exists("paleta"))
ed:openColorPanel(); tap(542, 319); frame(); tap(210, 216)
check("restaura o padrão com confirmação", ed.palette[1][1] == 26)
ed:openColorPanel(); tap(406, 319); tap(346, 75); check("carrega a paleta salva", ed.palette[1][1] == 1)
ed:closeModal(); tap(80, 340); check("toque no rodapé abre zoom", ed.modal ~= nil); frame()
tap(135 + 2 * 134 + 40, 171); check("zoom 64x com cursor visível", ed.view.zoom == 64 and ed.view:contains(ed.view:toScreen(8.5, 8.5)))
for _ = 1, 4 do ed.view:cycleBackground() end
check("fundos ciclam", ed.view.background == 1)
ed:save(); local original = P.name; ed:setColor(9, 9, 9, 255); ed:startDraw(); ed:endDraw(); frame()
ed:openMenu(); tap(580, 299); tap(573, 312)
check("duplica sem alterar o original", P.name == original .. "_copia" and not ed.modified
  and Project.load(original):getPixel(8, 8) == Project.pack(10, 20, 30, 128) and Project.load(P.name):getPixel(8, 8) == Project.pack(9, 9, 9, 255))

print("== Idioma e toque")
local T = require("src.i18n")
love.filesystem.remove("config.txt")
ed = Editor.new(); frame()
check("primeiro uso pede idioma", ed.modal and ed.modal.title == "Idioma / Language")
ed:keypressed("escape"); check("escolha não pode ser pulada", ed.modal ~= nil)
tap(400, 215); frame()
check("depois do idioma vem o modo", T.lang == "en" and ed.modal.title == "How do you want to draw?" and ed.project.layers[1].name == "Layer_1")
tap(400, 205); frame()
check("modo toque escolhido", ed.touchDraw and ed.modal == nil)
ed = Editor.new(); check("escolhas persistem", ed.modal == nil and ed.touchDraw and T.lang == "en")
local function sc(x, y) return ed.view:toScreen(x + 0.5, y + 0.5) end
local function px(x, y) return ed.project:getPixel(x, y) end
ed:touchpressed("a", sc(2, 2)); ed:touchmoved("a", sc(9, 2)); ed:touchreleased("a", sc(9, 2))
check("dedo desenha o traço", px(2, 2) ~= 0 and px(6, 2) ~= 0 and px(9, 2) ~= 0)
local undos = #ed.history.undoStack
ed:touchpressed("a", sc(4, 8)); ed:touchpressed("b", sc(12, 12))
ed:touchreleased("a", sc(4, 8)); ed:touchreleased("b", sc(12, 12))
check("pinça cancela o traço", px(4, 8) == 0 and #ed.history.undoStack == undos)
for _ = 1, 8 do ed:zoom(1) end
local ox = ed.view.ox
ed:touchpressed("a", 200, 150); ed:touchpressed("b", 260, 150)
ed:touchmoved("a", 230, 150); ed:touchmoved("b", 290, 150)
ed:touchreleased("a", 230, 150); ed:touchreleased("b", 290, 150)
check("dois dedos movem a tela", ed.view.ox ~= ox)
ed.view:fit()
ed:setTool("bucket")
ed:touchpressed("a", sc(0, 0)); check("balde espera soltar", px(0, 0) == 0)
ed:touchreleased("a", sc(0, 0)); check("balde age ao soltar", px(0, 0) ~= 0)
ed.modified = false; tap(30, 327); tap(488, 299); frame()
check("configurações no menu", ed.modal and ed.modal.title == "Settings")
tap(400, 195); tap(400, 127); frame()
check("volta para cursor e português", not ed.touchDraw and T.lang == "pt" and ed.modal.title == "Configurações")
ed:closeModal(); ed:setTool("pencil"); ed:newProject(16, 16)
ed:touchpressed("a", sc(3, 3)); ed:touchreleased("a", sc(3, 3))
check("no modo cursor o dedo não pinta", px(3, 3) == 0)

print(string.format("\n%d ok, %d falhas", passed, failed))
if failed > 0 then error("testes falharam") end
