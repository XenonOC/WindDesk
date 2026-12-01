local A={}; A.__index=A
function A.new(os) return setmetatable({os=os,tracks={},limit=32,interval=0.10},A) end
function A:cancel(key) self.tracks[key]=nil end
function A:cancelOwner(owner) for k,t in pairs(self.tracks) do if t.owner==owner then self.tracks[k]=nil end end end
function A:play(key,owner,from,to,duration,apply)
 self:cancel(key)
 if not self.os.animations or owner.closed or owner.minimized or from==to then apply(to); return end
 local n=0; for _ in pairs(self.tracks) do n=n+1 end
 if n>=self.limit then apply(to); return end
 local now=self.os.hw.clock(); self.tracks[key]={owner=owner,from=from,to=to,start=now,duration=math.max(.05,duration),due=now,apply=apply}; apply(from)
end
function A:tick()
 local now=self.os.hw.clock()
 for k,t in pairs(self.tracks) do
  if t.owner.closed or t.owner.failed then self.tracks[k]=nil
  elseif now>=t.due or not self.os.animations or t.owner.minimized or self.os:isFrozen(t.owner,now) then
   local p=(not self.os.animations or t.owner.minimized or self.os:isFrozen(t.owner,now)) and 1 or math.min(1,math.max(0,(now-t.start)/t.duration))
   if p==1 then self.tracks[k]=nil else t.due=now+self.interval end
   local ok,e=pcall(t.apply,t.from+(t.to-t.from)*(1-(1-p)^2)); if not ok then self.tracks[k]=nil; self.os:fail(t.owner,e) end
  end
 end
end
function A:timeout(max) local now=self.os.hw.clock(); for _,t in pairs(self.tracks) do max=math.min(max,math.max(0,t.due-now)) end; return max end
function A.mix(a,b,p)
 local function c(div) local x=math.floor(a/div)%256; return math.floor(x+(math.floor(b/div)%256-x)*p+.5) end
 return c(65536)*65536+c(256)*256+c(1)
end
return A
