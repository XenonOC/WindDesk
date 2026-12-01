local M={}; M.__index=M
M.key='HKCU/Software/WindDesk/International/Time'
local file='/WindDeskData/System/clock.dat'
local minEpoch,maxEpoch=1577836800,4133980799
local function valid(v) return type(v)=='number' and v>=minEpoch and v<=maxEpoch and v==math.floor(v) end
local function checksum(s) local a,b=1,0; for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end; return string.format('%08x',b*65536+a) end
local function readState(fs)
 if not fs.exists(file) then return nil end
 local s=fs.read(file,128); if type(s)~='string' then return nil end
 local body,hash=s:match('^(WDT1|%d+|%d+\n)([0-9a-f]+)\n$'); if not body or checksum(body)~=hash then return nil end
 local e,h=body:match('^WDT1|(%d+)|(%d+)'); e,h=tonumber(e),tonumber(h); if valid(e) and (h==0 or valid(h)) then return e,h end
end
local function host(hw)
 if not hw.wallTime then return nil end
 local ok,v=pcall(hw.wallTime); if ok and valid(v) then return v end
end
local function leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
local function monthDays(y,m) return ({31,leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m] end
function M.parts(t)
 local day=math.floor(t/86400); local s=math.floor(t%86400); local y=1970
 local n=day; while n>= (leap(y) and 366 or 365) do n=n-(leap(y) and 366 or 365); y=y+1 end
 while n<0 do y=y-1; n=n+(leap(y) and 366 or 365) end
 local m=1; while n>=monthDays(y,m) do n=n-monthDays(y,m); m=m+1 end
 return {year=y,month=m,day=n+1,hour=math.floor(s/3600),min=math.floor(s/60)%60,sec=s%60,weekday=(day+3)%7+1}
end
function M.epoch(y,m,d,h,mi,s)
 if not y or y<2020 or y>2100 or not m or m<1 or m>12 or not d or d<1 or d>monthDays(y,m) or not h or h<0 or h>23 or not mi or mi<0 or mi>59 or not s or s<0 or s>59 then return nil end
 local n=d-1; for i=1970,y-1 do n=n+(leap(i) and 366 or 365) end; for i=1,m-1 do n=n+monthDays(y,i) end; return n*86400+h*3600+mi*60+s
end
function M.zoneNames()
 local db=require('core.timezones'); local out={}; for z in pairs(db.zones) do out[#out+1]=z end; table.sort(out); return out
end
local function rules(zone)
 local db=require('core.timezones'); local id=db.zones[zone]; if not id then return nil end
 local out={}; for n in db.rules[id]:gmatch('[%-]?%d+') do out[#out+1]=tonumber(n) end; return out
end
function M.offsetFor(rule,utc)
 local lo,hi=1,math.floor((#rule-1)/2); local result=rule[1]
 while lo<=hi do local mid=math.floor((lo+hi)/2); if rule[mid*2]<=utc then result=rule[mid*2+1]; lo=mid+1 else hi=mid-1 end end; return result
end
function M.new(hw,registry)
 local self=setmetatable({hw=hw,reg=registry,baseAt=hw.clock(),status='Offline',nextSync=0,nextHost=hw.clock()+60,nextSave=hw.clock()+300},M)
 local epoch,oldHost=readState(hw.fs); local h=host(hw); self.hostBase=h; self.hostAt=self.baseAt
 if epoch then self.base=epoch; if h and oldHost and oldHost>0 and h>=oldHost then self.base=epoch+h-oldHost; self.status='Saved + host clock' else self.status='Saved estimate (downtime unknown)' end
 elseif h then self.base=h; self.status='Host clock' else self.status='Clock not set' end
 if self.base and not valid(math.floor(self.base)) then self.base=nil; self.status='Clock not set' end
 self:apply(); return self
end
function M:apply()
 local z=self.reg:get(M.key,'TimeZone','Etc/UTC'); if z~=self.zone then local r=rules(z); self.zone=r and z or 'Etc/UTC'; self.rule=r or {0} end
 local auto=self.reg:get(M.key,'AutoSync',false)==true; if auto and not self.auto then self.nextSync=self.hw.clock() end; self.auto=auto
 self.format12=self.reg:get(M.key,'Use12Hour',false)==true
end
function M:utc() if self.base then return math.floor(self.base+math.max(0,self.hw.clock()-self.baseAt)) end end
function M:offset(utc) return M.offsetFor(self.rule or {0},utc or self:utc() or minEpoch) end
function M:localParts() local t=self:utc(); if not valid(t) then return nil end; local localEpoch=t+self:offset(t); if self.cachedEpoch~=localEpoch then self.cachedEpoch=localEpoch; self.cachedParts=M.parts(localEpoch) end; return self.cachedParts end
function M:label()
 local p=self:localParts(); if not p then return '--:--' end
 if self.format12 then return string.format('%02d:%02d%s',(p.hour-1)%12+1,p.min,p.hour<12 and 'a' or 'p') end
 return string.format('%02d:%02d',p.hour,p.min)
end
function M:date(short) local p=self:localParts(); if not p then return 'No date' end; return short and string.format('%02d.%02d',p.day,p.month) or string.format('%04d-%02d-%02d',p.year,p.month,p.day) end
function M:save(epoch)
 if self.readOnly then return nil,'Registry recovery mode' end
 epoch=epoch or self:utc(); if not valid(epoch) then return nil,'Clock not set' end
 local h=self.hostBase and math.floor(self.hostBase+math.max(0,self.hw.clock()-self.hostAt)) or 0
 if not valid(h) then h=0 end
 local body=string.format('WDT1|%d|%d\n',epoch,h); local ok,a,b=pcall(self.hw.fs.write,file,body..checksum(body)..'\n'); if not ok then return nil,a end; return a,b
end
function M:setUTC(v,source)
 if self.readOnly then return nil,'Registry recovery mode' end
 if not valid(v) then return nil,'Invalid UTC timestamp' end
 local h=host(self.hw); local oldH,oldAt=self.hostBase,self.hostAt; if h then self.hostBase,self.hostAt=h,self.hw.clock() end
 local ok,e=self:save(v); if not ok then self.hostBase,self.hostAt=oldH,oldAt; return nil,e end
 self.base,self.baseAt=v,self.hw.clock(); self.status=source or 'Manual time'; self.nextSave=self.baseAt+300; return true
end
function M:setLocal(s)
 local y,m,d,h,mi,sec=s:match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$'); if not y then y,m,d,h,mi=s:match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$'); sec='0' end
 local t=M.epoch(tonumber(y),tonumber(m),tonumber(d),tonumber(h),tonumber(mi),tonumber(sec)); if not t then return nil,'Use YYYY-MM-DD HH:MM[:SS]' end
 local best; local seen={}; for i=1,#self.rule,2 do local off=self.rule[i]; if not seen[off] then seen[off]=true; local u=t-off; if self:offset(u)==off then if best and best~=u then return nil,'Ambiguous DST hour; set UTC or sync' end; best=u end end end
 if not best then return nil,'Local time does not exist (DST transition)' end; return self:setUTC(best,'Manual time')
end
function M:selectZone(zone)
 if self.readOnly then return nil,'Registry recovery mode' end
 if not rules(zone) then return nil,'Unknown time zone' end
 local ok,e=self.reg:transaction(function(r) return r:set(M.key,'TimeZone','REG_SZ',zone) end); if ok then self:apply() end; return ok,e
end
function M:setOption(name,value)
 if self.readOnly then return nil,'Registry recovery mode' end
 if name~='AutoSync' and name~='Use12Hour' then return nil,'Invalid option' end
 local ok,e=self.reg:transaction(function(r) return r:set(M.key,name,'REG_BOOL',value) end); if ok then self:apply() end; return ok,e
end
local endpoints={'https://worldtime.timezone.io/api/timezone/Etc/UTC.txt','https://gateway.timeapi.world/timezone/Etc/UTC'}
function M.parse(s)
 if type(s)~='string' or #s>4096 then return nil end
 local n=s:match('^unixtime:%s*(%d+)%s*\n') or s:match('\nunixtime:%s*(%d+)%s*\n') or s:match('"unixtime"%s*:%s*(%d+)%s*[,}]'); n=tonumber(n); if valid(n) then return n end
end
function M:closeRequest() if self.request then pcall(self.request.close); self.request=nil end; self.chunks=nil end
function M:requestSync()
 if self.request then return nil,'Sync already running' end
 if self.readOnly then return nil,'Registry recovery mode' end
 if not self.hw.internetRequest then self.status='Internet Card unavailable'; self.nextSync=self.hw.clock()+300; return nil,self.status end
 self.endpoint=1; return self:connect()
end
function M:connect()
 self:closeRequest(); local ok,h,e=pcall(self.hw.internetRequest,endpoints[self.endpoint]); if not ok or not h then return self:networkError(ok and e or h) end
 self.request=h; self.chunks={}; self.bytes=0; self.deadline=self.hw.clock()+15; self.status='Synchronizing...'; return true
end
function M:networkError(e)
 self:closeRequest(); if self.endpoint==1 then self.endpoint=2; return self:connect() end
 self.status='Sync failed: '..tostring(e or 'Network unavailable'):sub(1,80); self.nextSync=self.hw.clock()+300; return nil,self.status
end
function M:poll()
 local h=self.request; if not h then return end
 if self.hw.clock()>=self.deadline then return self:networkError('Timeout') end
 local ok,done,e=pcall(function()
  if not h.finishConnect() then return false end
  local code=h.response(); if code~=200 then return nil,'HTTP '..tostring(code) end
  for i=1,4 do local s,why=h.read(1024); if s==nil then if why then return nil,why end; return true elseif s=='' then return false end
   self.bytes=self.bytes+#s; if self.bytes>4096 then return nil,'Response too large' end; self.chunks[#self.chunks+1]=s
  end; return false
 end)
 if not ok or done==nil then return self:networkError(ok and e or done) end
 if done then local epoch=M.parse(table.concat(self.chunks)); if not epoch then return self:networkError('Invalid time response') end
  self:closeRequest(); local saved,why=self:setUTC(epoch,'Internet synchronized'); if not saved then self.status='Save failed: '..tostring(why); self.nextSync=self.hw.clock()+300 else self.nextSync=self.hw.clock()+21600 end
 end
end
function M:tick()
 local now=self.hw.clock()
 if now>=self.nextHost then
  self.nextHost=now+60; local h=host(self.hw)
  if h then if self.hostBase and h>=self.hostBase then local current=self:utc(); if current then self.base=current+h-(self.hostBase+math.floor(now-self.hostAt)); self.baseAt=now end elseif not self.base then self.base=h; self.baseAt=now; self.status='Host clock' end; self.hostBase,self.hostAt=h,now end
 end
 if self.request then self:poll() elseif self.auto and not self.readOnly and now>=self.nextSync then self:requestSync() end
 if now>=self.nextSave then self.nextSave=now+300; if self.base then self:save() end end
end
function M:shutdown() self:closeRequest(); if self.base then self:save() end end
return M
