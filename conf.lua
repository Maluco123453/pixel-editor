-- Configuração do LÖVE 2D 11.5
function love.conf(t)
  t.identity = "pixel-editor"          -- pasta de save (projetos e PNGs)
  t.version = "11.5"
  t.externalstorage = true             -- Android: save em armazenamento acessível
  t.accelerometerjoystick = false

  t.window.title = "Pixel Art Editor"
  t.window.width = 800
  t.window.height = 360
  t.window.resizable = false
  t.window.vsync = 1
  t.window.highdpi = false

  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
  t.modules.thread = false
  t.modules.sound = false
  t.modules.audio = false
end
