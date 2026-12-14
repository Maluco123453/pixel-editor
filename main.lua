-- Ponto de entrada: só repassa eventos ao editor (toda a lógica fica em src/)
local Screen = require("src.screen")
local Editor = require("src.editor")

local editor

function love.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.graphics.setLineStyle("rough")
  Screen.update()
  editor = Editor.new()
end

function love.update(dt)
  editor:update(dt)
end

function love.draw()
  love.graphics.clear(0, 0, 0, 1)
  Screen.begin()
  editor:draw()
  Screen.finish()
end

function love.resize()
  Screen.update()
end

-- Toque (Android)
function love.touchpressed(id, x, y)
  local lx, ly = Screen.toLogical(x, y)
  editor:touchpressed(id, lx, ly)
end

function love.touchmoved(id, x, y)
  local lx, ly = Screen.toLogical(x, y)
  editor:touchmoved(id, lx, ly)
end

function love.touchreleased(id, x, y)
  local lx, ly = Screen.toLogical(x, y)
  editor:touchreleased(id, lx, ly)
end

-- Mouse só para testar no desktop (no Android o toque já vem pelos eventos acima)
function love.mousepressed(x, y, button, istouch)
  if istouch or button ~= 1 then return end
  local lx, ly = Screen.toLogical(x, y)
  editor:touchpressed("mouse", lx, ly)
end

function love.mousemoved(x, y, _, _, istouch)
  if istouch or not love.mouse.isDown(1) then return end
  local lx, ly = Screen.toLogical(x, y)
  editor:touchmoved("mouse", lx, ly)
end

function love.mousereleased(x, y, button, istouch)
  if istouch or button ~= 1 then return end
  local lx, ly = Screen.toLogical(x, y)
  editor:touchreleased("mouse", lx, ly)
end

-- Texto digitado (teclado físico/desktop); o diálogo de nome também tem teclado próprio na tela
function love.textinput(text)
  editor:textinput(text)
end

-- Botão "voltar" do Android chega como escape
function love.keypressed(key)
  editor:keypressed(key)
end
