local L=require('core.listview'); local T=require('core.theme'); local C=require('core.realtime')
local M={}
local function offsetText(n) return string.format('UTC%s%02d:%02d',n<0 and '-' or '+',math.floor(math.abs(n)/3600),math.floor(math.abs(n)/60)%60) end
function M.create(os,w)
 local clock=os.realtime; local query=''; local zones=C.zoneNames(); local function tr(s) return os:tr(s) end
 local function result(a,ok,e) a.status=ok and tr('Saved') or tostring(e or 'Failed'); a:refresh(); os.clockText=clock:label(); os.dateText=clock:date(); os:damage(os.w-10,os.h-1,11,2) end
 local a=L.new(os,w,{title=tr('Date & Time'),header='',top=4,rows=function()
  local out={}; local q=query:lower(); for _,z in ipairs(zones) do if z:lower():find(q,1,true) then out[#out+1]={zone=z,label=(z==clock.zone and '* ' or '  ')..z} end end; return out
 end,actions={{tr('Set zone'),function(a,row) if row then result(a,clock:selectZone(row.zone)) end end},{tr('Search'),function(a) a:prompt(tr('Search time zone'),query,function(v) query=v; a.selected=1; a.offset=0 end) end},{tr('Sync now'),function(a) local ok,e=clock:requestSync(); a.status=ok and tr('Synchronizing...') or tostring(e) end},{tr('Manual'),function(a) local p=clock:localParts(); local default=p and string.format('%04d-%02d-%02d %02d:%02d:%02d',p.year,p.month,p.day,p.hour,p.min,p.sec) or '2026-01-01 12:00:00'; a:prompt('YYYY-MM-DD HH:MM:SS',default,function(v) result(a,clock:setLocal(v)) end) end},{tr('Auto sync'),function(a) result(a,clock:setOption('AutoSync',not clock.auto)) end},{tr('12/24 hour'),function(a) result(a,clock:setOption('Use12Hour',not clock.format12)) end},{tr('Calendar'),function() os:open('calendar') end},{'UTC',function(a) result(a,clock:selectZone('Etc/UTC')) end}}})
 for i,row in ipairs(a.rows) do if row.zone==clock.zone then a.selected=i; a:ensure(); break end end
 local draw=a.draw; function a:draw(r,y,x,yy,ww,hh)
  local p=clock:localParts(); local s=p and string.format('%02d:%02d:%02d  %s',p.hour,p.min,p.sec,clock:date()) or '--:--:--  '..tr('Clock not set')
  self.header=s; draw(self,r,y,x,yy,ww,hh)
  r:write(x+1,yy+2,clock.zone..'  '..offsetText(clock:offset()),T.window,T.accent,ww-2)
  r:write(x+1,yy+3,tr('Auto sync')..': '..tr(clock.auto and 'On' or 'Off')..' / '..clock.status,T.window,T.muted,ww-2)
 end
 return a
end
return M
