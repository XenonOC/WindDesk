local L=require('core.listview'); local M={id='startup',title='Startup Apps',icon='[U]',w=58,h=20,minw=34,minh=11}
local key='HKCU/Software/WindDesk/Run'
function M.create(os,w) return L.new(os,w,{title='Startup applications',header='Enabled apps open after next boot',rows=function() local out={}; for _,a in ipairs(os.apps) do if a.id~='startup' then out[#out+1]={id=a.id,label=(os.registry:get(key,a.id,false)==true and '[ON]  ' or '[OFF] ')..a.title} end end; return out end,actions={{'Toggle',function(a,r) if r then os:commit(function(reg) return reg:set(key,r.id,'REG_BOOL',not reg:get(key,r.id,false)) end); a:refresh() end end},{'Launch',function(a,r) if r then os:open(r.id) end end}}}) end
return M
