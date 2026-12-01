local L=require('core.listview'); local R=require('core.registry')
local M={id='regedit',title='Registry Editor',icon='[R]',w=75,h=24,minw=36,minh=12}
function M.create(os,w)
  local current=nil; local reg=os.registry
  local function refresh(a) a.title='Registry | '..(current or 'Computer'); a.selected,a.offset=1,0; a:refresh() end
  local function commit(a,fn) if os:commit(fn) then a.status='Committed'; a:refresh() else a.status='Transaction failed; see notification' end end
  local function valuePrompt(a,row)
    a:prompt('Value name',row and row.name or '',function(n) a:prompt('Type: REG_SZ / REG_DWORD / REG_BOOL / REG_BINARY',row and row.type or 'REG_SZ',function(t) a:prompt('Data',row and tostring(row.value) or '',function(v) commit(a,function(r) return r:set(current,n,t:upper(),v) end) end) end) end)
  end
  return L.new(os,w,{title='Registry | Computer',header='Key / value                              Data',rows=function(a)
    local out={}; for _,k in ipairs(reg:children(current)) do out[#out+1]={key=k,icon='folder',label=''..(k:match('([^/]+)$') or k)} end
    if current then for _,v in ipairs(reg:values(current)) do out[#out+1]={name=v.name,type=v.type,value=v.value,icon='properties',label=''..v.name..'  '..v.type..'  '..tostring(v.value)} end end; return out
  end,actions={{'Open/Edit',function(a,row) if row then if row.key then current=row.key; refresh(a) else valuePrompt(a,row) end end end},
    {'Up',function(a) current=current and current:match('^(.*)/[^/]+$'); refresh(a) end},
    {'New key',function(a) if current then a:prompt('Subkey name','',function(n) if n~='' then commit(a,function(r) return r:ensure(current..'/'..n) end) end end) end end},
    {'New value',function(a) if current then valuePrompt(a) end end},
    {'Delete',function(a,row) if row then a:prompt('Type YES to delete registry entry','',function(v) if v=='YES' then commit(a,function(r) if row.key then return r:delete(row.key) end; return r:delete(current,row.name) end) end end) end end},
    {'Go to',function(a) a:prompt('HKEY path',current or 'HKCU',function(p) local k=R.path(p); if k and reg.keys[k] then current=k; refresh(a) else a.status='Key not found' end end) end},
    {'Refresh',function(a) a:refresh() end},
    {'Export',function(a) local ok,s=pcall(reg.encode,reg); if not ok then a.status=s; return end; local p='/WindDeskData/Files/registry-export.wreg'; if os.hw.fs.exists(p) then a.status='Export exists; rename it first'; return end; a:message(os.hw.fs.write(p,s)) end}}})
end
return M
