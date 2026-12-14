-- Salva bytes na pasta pública Downloads via MediaStore (Android 10+/API 29+, sem permissões).
-- Equivalente em Java:
--   values.put(DISPLAY_NAME, nome); values.put(MIME_TYPE, mime); values.put(RELATIVE_PATH, "Download/");
--   uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values);
--   os = resolver.openOutputStream(uri); os.write(bytes); os.close();
local Jni = require("src.export.jni")

local Android = {}
Android.jni = nil -- injetável (testes); em produção abre a ponte FFI sob demanda

local DOWNLOADS_URI = "content://media/external/downloads"

local function send(j, filename, mime, bytes)
  local activity = j:activity()
  local resolver = j:callObject(activity,
    j:method(j:classOf(activity), "getContentResolver", "()Landroid/content/ContentResolver;"))
  if resolver == nil then error("getContentResolver devolveu null", 0) end
  local resolverCls = j:classOf(resolver)

  -- ContentValues com nome, tipo e pasta de destino
  local cvCls = j:findClass("android/content/ContentValues")
  local cv = j:newObject(cvCls, j:method(cvCls, "<init>", "()V"))
  local put = j:method(cvCls, "put", "(Ljava/lang/String;Ljava/lang/String;)V")
  j:callVoid(cv, put, j:string("_display_name"), j:string(filename))
  j:callVoid(cv, put, j:string("mime_type"), j:string(mime))
  j:callVoid(cv, put, j:string("relative_path"), j:string("Download/"))

  local uriCls = j:findClass("android/net/Uri")
  local base = j:callStaticObject(uriCls,
    j:staticMethod(uriCls, "parse", "(Ljava/lang/String;)Landroid/net/Uri;"), j:string(DOWNLOADS_URI))
  if base == nil then error("Uri.parse devolveu null", 0) end

  local uri = j:callObject(resolver, j:method(resolverCls, "insert",
    "(Landroid/net/Uri;Landroid/content/ContentValues;)Landroid/net/Uri;"), base, cv)
  if uri == nil then error("MediaStore recusou criar o arquivo (insert devolveu null)", 0) end

  -- grava os bytes; se algo falhar, remove a entrada vazia para não deixar lixo em Downloads
  local ok, err = pcall(function()
    local os_ = j:callObject(resolver,
      j:method(resolverCls, "openOutputStream", "(Landroid/net/Uri;)Ljava/io/OutputStream;"), uri)
    if os_ == nil then error("openOutputStream devolveu null", 0) end
    local osCls = j:classOf(os_)
    j:callVoid(os_, j:method(osCls, "write", "([B)V"), j:bytes(bytes))
    j:callVoid(os_, j:method(osCls, "close", "()V"))
  end)
  if not ok then
    pcall(function()
      j:callInt(resolver, j:method(resolverCls, "delete",
        "(Landroid/net/Uri;Ljava/lang/String;[Ljava/lang/String;)I"), uri, nil, nil)
    end)
    error(err, 0)
  end

  -- Confirmação: consulta o MediaStore e lê de volta nome real e pasta. Só vira "verified"
  -- se a entrada existir e estiver em Download/ (o Android pode renomear: "nome (1).png").
  local info = { name = filename, location = "Download/" .. filename, method = "MediaStore", verified = false }
  pcall(function()
    local cur = j:callObject(resolver, j:method(resolverCls, "query",
      "(Landroid/net/Uri;[Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;)Landroid/database/Cursor;"),
      uri, nil, nil, nil, nil)
    if cur == nil then return end
    local curCls = j:classOf(cur)
    if j:callBool(cur, j:method(curCls, "moveToFirst", "()Z")) then
      local idx = j:method(curCls, "getColumnIndex", "(Ljava/lang/String;)I")
      local getS = j:method(curCls, "getString", "(I)Ljava/lang/String;")
      local function col(name)
        local i = j:callInt(cur, idx, j:string(name))
        if i < 0 then return nil end
        return j:readString(j:callObject(cur, getS, i))
      end
      local dn, rp, data = col("_display_name"), col("relative_path"), col("_data")
      if dn and dn ~= "" and rp and rp:lower():sub(1, 8) == "download" then
        info.name, info.location, info.path, info.verified = dn, rp .. dn, data, true
      end
    end
    j:callVoid(cur, j:method(curCls, "close", "()V"))
  end)
  return info
end

-- Retorna true, info  |  false, "motivo". Nunca lança erro.
function Android.saveToDownloads(filename, mime, bytes)
  local j, why = Android.jni, nil
  if not j then j, why = Jni.open() end
  if not j then return false, "ponte JNI indisponível: " .. tostring(why) end
  j:pushFrame(128)
  local ok, res = pcall(send, j, filename, mime, bytes)
  j:popFrame()
  if ok then return true, res end
  return false, tostring(res)
end

return Android
