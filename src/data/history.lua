-- Desfazer/refazer: cada ação guarda (índice, valor antigo, valor novo) em arrays paralelos
local History = {}
History.MAX_PIXELS = 1000000 -- soma de pixels em todas as ações guardadas
History.__index = History

function History.new(limit)
  return setmetatable({ undoStack = {}, redoStack = {}, limit = limit or 64 }, History)
end

function History:clear()
  self.undoStack, self.redoStack, self.cur = {}, {}, nil
end

function History:begin(target, frame)
  if self.cur and self.cur.n > 0 then self:commit() end
  self.cur = { idx = {}, old = {}, new = {}, n = 0, target = target, frame = frame }
end

function History:record(i, old, new)
  local c = self.cur
  if not c then return end
  local n = c.n + 1
  c.n = n
  c.idx[n], c.old[n], c.new[n] = i, old, new
end

-- Desfaz o que a ação em andamento já fez (usado na prévia do movimento)
function History:rollback(project)
  local c = self.cur
  if not c then return end
  for n = c.n, 1, -1 do project:setIndex(c.idx[n], c.old[n], c.target) end
  c.n = 0
end

-- Retorna true se a ação alterou algo
function History:commit()
  local c = self.cur
  self.cur = nil
  if not c or c.n == 0 then return false end
  self:push(c)
  return true
end

-- Ação de pixels ou de estrutura ({before, after, n = custo em pixels})
function History:push(c)
  self.undoStack[#self.undoStack + 1] = c
  self.redoStack = {}
  local total = 0
  for _, a in ipairs(self.undoStack) do total = total + a.n end
  while #self.undoStack > 1 and (#self.undoStack > self.limit or total > History.MAX_PIXELS) do
    total = total - table.remove(self.undoStack, 1).n
  end
end

function History:canUndo() return #self.undoStack > 0 end
function History:canRedo() return #self.redoStack > 0 end

function History:undo(project)
  local a = table.remove(self.undoStack)
  if not a then return false end
  if a.frame and a.frame ~= project.frame then project:goFrame(a.frame) end
  if a.before then
    project:restore(a.before)
  else
    for n = a.n, 1, -1 do project:setIndex(a.idx[n], a.old[n], a.target) end
  end
  self.redoStack[#self.redoStack + 1] = a
  return a
end

function History:redo(project)
  local a = table.remove(self.redoStack)
  if not a then return false end
  if a.frame and a.frame ~= project.frame then project:goFrame(a.frame) end
  if a.before then
    project:restore(a.after)
  else
    for n = 1, a.n do project:setIndex(a.idx[n], a.new[n], a.target) end
  end
  self.undoStack[#self.undoStack + 1] = a
  return a
end

return History
