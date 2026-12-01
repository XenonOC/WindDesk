local S={}; S.__index=S
function S.new(clock,onError) return setmetatable({clock=clock,onError=onError,tasks={},nextId=0,limit=32},S) end
function S:spawn(owner,fn,opts)
  if #self.tasks>=self.limit then return nil,'Task limit' end
  if type(fn)~='function' then return nil,'Invalid task' end
  self.nextId=self.nextId+1
  local now=self.clock(); local t={id=self.nextId,owner=owner,co=coroutine.create(fn),due=now,created=now,background=opts and opts.background==true}; self.tasks[#self.tasks+1]=t; return t.id
end
function S.sleep(seconds) return coroutine.yield(math.max(0,tonumber(seconds) or 0)) end
function S:cancel(owner) for i=#self.tasks,1,-1 do if self.tasks[i].owner==owner then table.remove(self.tasks,i) end end end
function S:sync(now)
  now=now or self.clock()
  for _,t in ipairs(self.tasks) do
    local pause,since; if not t.background and self.shouldPause then pause,since=self.shouldPause(t.owner,now) end
    if pause then if t.pausedAt==nil then t.pausedAt=math.max(t.created or now,since or now) end
    elseif t.pausedAt~=nil then t.due=t.due+math.max(0,now-t.pausedAt); t.pausedAt=nil end
  end
end
function S:tick()
  local now=self.clock(); self:sync(now); local snapshot={}
  for i=1,#self.tasks do snapshot[i]=self.tasks[i] end
  for _,t in ipairs(snapshot) do
    local index; for i,v in ipairs(self.tasks) do if v==t then index=i; break end end
    if index and t.pausedAt==nil and t.due<=now then
      local ok,delay=coroutine.resume(t.co)
      local dead=not ok or coroutine.status(t.co)=='dead'
      if dead then
        for i,v in ipairs(self.tasks) do if v==t then table.remove(self.tasks,i); break end end
        if not ok then self.onError(t.owner,delay) end
      else t.due=self.clock()+math.max(0.05,tonumber(delay) or 0.05) end
    end
  end
end
function S:timeout(max)
  local now=self.clock(); self:sync(now); local n=max or 1
  for _,t in ipairs(self.tasks) do if t.pausedAt==nil then n=math.min(n,math.max(0,t.due-now)) end end
  return n
end
return S
