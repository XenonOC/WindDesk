local S=require('core.scheduler'); local M={}; local key='HKLM/Software/WindDesk/Services'
local definitions={
 {id='memory',name='Memory maintenance',interval=30,fn=function(os) if collectgarbage then collectgarbage('step',32) end end},
 {id='desktop',name='Desktop refresh',interval=10,fn=function(os) if os.capture or os.jobs~=0 then return end; local items=os.hw.fs.list('/WindDeskData/Desktop/') or {}; local names={}; for _,v in ipairs(items) do names[#names+1]=v.name..(v.dir and '/' or '') end; local sig=table.concat(names,'\n'); if sig~=os.desktopSignature then os.desktopSignature=sig; os:refreshIcons() end end},
 {id='backup',name='Registry snapshot',interval=120,fn=function(os) if os.registryBroken then return end; local s=os.registry:encode(); if os.lastBackup==s then return end; local ok,e=os.hw.fs.write('/WindDeskData/System/registry.snapshot',s); if ok then os.lastBackup=s else error(e) end end}
}
function M.init(os) os.services={}; for _,d in ipairs(definitions) do os.services[#os.services+1]={id=d.id,name=d.name,interval=d.interval,fn=d.fn,status='Stopped'} end; M.sync(os) end
function M.sync(os)
 for _,d in ipairs(os.services or {}) do
  local enabled=os.registry:get(key,d.id,d.id=='memory')==true
  if enabled and not d.running then
   d.status='Running'; d.running=true; local id,e=os.scheduler:spawn(d,function()
    while d.running and os.running do S.sleep(d.interval); if not d.running then break end; local ok,e=pcall(d.fn,os); if not ok then d.status='Error: '..tostring(e); d.running=false; os:notify(d.name..': '..tostring(e)); break end; d.last=os.hw.clock() end
   end); if not id then d.running=false; d.status=e end
  elseif not enabled and d.running then d.running=false; os.scheduler:cancel(d); d.status='Stopped' end
 end
end
M.key=key
return M
