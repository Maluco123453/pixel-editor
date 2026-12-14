-- Ponte mínima LuaJIT-FFI -> JNI para o LÖVE no Android (sem recompilar o APK).
-- O LÖVE já carrega o SDL2, que exporta SDL_AndroidGetJNIEnv/SDL_AndroidGetActivity;
-- com o JNIEnv chamamos métodos Java pela tabela de funções do JNI (índices da especificação).
local Jni = {}
Jni.__index = Jni

local ok_ffi, ffi = pcall(require, "ffi")

-- índice na tabela JNINativeInterface, assinatura C
local FN = {
  GetVersion = { 4, "int32_t (*)(void *)" },
  FindClass = { 6, "void *(*)(void *, const char *)" },
  ExceptionClear = { 17, "void (*)(void *)" },
  PushLocalFrame = { 19, "int32_t (*)(void *, int32_t)" },
  PopLocalFrame = { 20, "void *(*)(void *, void *)" },
  NewObjectA = { 30, "void *(*)(void *, void *, void *, const pxe_jvalue *)" },
  GetObjectClass = { 31, "void *(*)(void *, void *)" },
  GetMethodID = { 33, "void *(*)(void *, void *, const char *, const char *)" },
  CallObjectMethodA = { 36, "void *(*)(void *, void *, void *, const pxe_jvalue *)" },
  CallBooleanMethodA = { 39, "uint8_t (*)(void *, void *, void *, const pxe_jvalue *)" },
  CallIntMethodA = { 51, "int32_t (*)(void *, void *, void *, const pxe_jvalue *)" },
  CallVoidMethodA = { 63, "void (*)(void *, void *, void *, const pxe_jvalue *)" },
  GetStaticMethodID = { 113, "void *(*)(void *, void *, const char *, const char *)" },
  CallStaticObjectMethodA = { 116, "void *(*)(void *, void *, void *, const pxe_jvalue *)" },
  NewStringUTF = { 167, "void *(*)(void *, const char *)" },
  GetStringUTFChars = { 169, "const char *(*)(void *, void *, uint8_t *)" },
  ReleaseStringUTFChars = { 170, "void (*)(void *, void *, const char *)" },
  NewByteArray = { 176, "void *(*)(void *, int32_t)" },
  SetByteArrayRegion = { 208, "void (*)(void *, void *, int32_t, int32_t, const void *)" },
  ExceptionCheck = { 228, "uint8_t (*)(void *)" },
}

local defined = false
local function define()
  if defined then return end
  pcall(ffi.cdef, [[
    typedef union { uint8_t z; int8_t b; uint16_t c; int16_t s; int32_t i; int64_t j; float f; double d; void *l; } pxe_jvalue;
  ]])
  pcall(ffi.cdef, "void *SDL_AndroidGetJNIEnv(void);")
  pcall(ffi.cdef, "void *SDL_AndroidGetActivity(void);")
  defined = true
end

local function findSdl()
  local function has(lib) return pcall(function() return lib.SDL_AndroidGetJNIEnv end) end
  if has(ffi.C) then return ffi.C end
  local ok, lib = pcall(ffi.load, "SDL2")
  if ok and has(lib) then return lib end
  return nil
end

-- Retorna objeto Jni ou nil, motivo
function Jni.open()
  if not ok_ffi then return nil, "LuaJIT FFI indisponível" end
  define()
  local sdl = findSdl()
  if not sdl then return nil, "SDL_AndroidGetJNIEnv não encontrado" end
  local env = sdl.SDL_AndroidGetJNIEnv()
  if env == nil then return nil, "JNIEnv nulo (não é a thread principal?)" end

  local self = setmetatable({ env = env, sdl = sdl }, Jni)
  local table_ = ffi.cast("void ***", env)[0]
  for name, d in pairs(FN) do self[name] = ffi.cast(d[2], table_[d[1]]) end

  -- sanidade da tabela JNI: versão 1.x e FindClass funcionando
  local ver = tonumber(self.GetVersion(env))
  if not ver or ver < 0x00010001 or ver >= 0x00020000 then
    return nil, "tabela JNI inesperada (versão " .. tostring(ver) .. ")"
  end
  self.PushLocalFrame(env, 8)
  local probe = self.FindClass(env, "java/lang/String")
  self.ExceptionClear(env)
  self.PopLocalFrame(env, nil) -- não deixa referência local sobrando na thread principal
  if probe == nil then return nil, "FindClass falhou na verificação" end
  return self
end

function Jni:check(step)
  if self.ExceptionCheck(self.env) ~= 0 then
    self.ExceptionClear(self.env)
    error("exceção Java em " .. step, 0)
  end
end

local function pack(...)
  local n = select("#", ...)
  local a = ffi.new("pxe_jvalue[?]", math.max(n, 1))
  for i = 1, n do
    local v = select(i, ...)
    if type(v) == "number" then a[i - 1].i = v else a[i - 1].l = v end
  end
  return a
end

local function nz(v, what)
  if v == nil then error(what .. " não encontrado", 0) end
  return v
end

-- Todas as funções abaixo lançam erro Lua (string) em caso de exceção Java ou resultado nulo esperado
function Jni:pushFrame(n) self.PushLocalFrame(self.env, n or 128) end
function Jni:popFrame() self.PopLocalFrame(self.env, nil) end

function Jni:activity()
  return nz(self.sdl.SDL_AndroidGetActivity(), "Activity")
end

function Jni:findClass(name)
  local c = self.FindClass(self.env, name)
  self:check("FindClass " .. name)
  return nz(c, "classe " .. name)
end

function Jni:classOf(obj)
  local c = self.GetObjectClass(self.env, obj)
  self:check("GetObjectClass")
  return nz(c, "classe do objeto")
end

function Jni:method(cls, name, sig)
  local m = self.GetMethodID(self.env, cls, name, sig)
  self:check("GetMethodID " .. name)
  return nz(m, "método " .. name .. sig)
end

function Jni:staticMethod(cls, name, sig)
  local m = self.GetStaticMethodID(self.env, cls, name, sig)
  self:check("GetStaticMethodID " .. name)
  return nz(m, "método estático " .. name .. sig)
end

function Jni:string(s)
  local r = self.NewStringUTF(self.env, s)
  self:check("NewStringUTF")
  return nz(r, "string Java")
end

function Jni:readString(js)
  if js == nil then return nil end
  local p = self.GetStringUTFChars(self.env, js, nil)
  if p == nil then return nil end
  local s = ffi.string(p)
  self.ReleaseStringUTFChars(self.env, js, p)
  return s
end

function Jni:bytes(str)
  local arr = self.NewByteArray(self.env, #str)
  self:check("NewByteArray")
  nz(arr, "byte[]")
  self.SetByteArrayRegion(self.env, arr, 0, #str, str)
  self:check("SetByteArrayRegion")
  return arr
end

function Jni:newObject(cls, mid, ...)
  local o = self.NewObjectA(self.env, cls, mid, pack(...))
  self:check("NewObject")
  return nz(o, "objeto")
end

function Jni:callObject(obj, mid, ...)
  local r = self.CallObjectMethodA(self.env, obj, mid, pack(...))
  self:check("CallObjectMethod")
  return r
end

function Jni:callStaticObject(cls, mid, ...)
  local r = self.CallStaticObjectMethodA(self.env, cls, mid, pack(...))
  self:check("CallStaticObjectMethod")
  return r
end

function Jni:callVoid(obj, mid, ...)
  self.CallVoidMethodA(self.env, obj, mid, pack(...))
  self:check("CallVoidMethod")
end

function Jni:callBool(obj, mid, ...)
  local r = self.CallBooleanMethodA(self.env, obj, mid, pack(...))
  self:check("CallBooleanMethod")
  return r ~= 0
end

function Jni:callInt(obj, mid, ...)
  local r = self.CallIntMethodA(self.env, obj, mid, pack(...))
  self:check("CallIntMethod")
  return tonumber(r)
end

return Jni
