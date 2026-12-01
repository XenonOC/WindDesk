local L=require('core.listview'); local P=require('core.path'); local S=require('core.scheduler'); local M={id='search',title='File Search',icon='[?]',w=66,h=22,minw=34,minh=12}
function M.create(os,w)
 local results={}; local running=false; local query=''; local root='/WindDeskData/Files'
 local function start(a)
  if running then a.status='Search running'; return end; a:prompt('Name contains',query,function(q) query=q; if q=='' then return end; results={}; running=true; local id,e=os.scheduler:spawn(w,function()
    local queue={root}; local nextIndex=1; local seen=0
    while nextIndex<=#queue and seen<2048 and #results<256 do local p=queue[nextIndex]; nextIndex=nextIndex+1; local list=os.hw.fs.list(p=='/' and '/' or p..'/') or {}; for _,v in ipairs(list) do seen=seen+1; local f=P.join(p,v.name); if f then if v.dir and #queue<512 then queue[#queue+1]=f end; if v.name:lower():find(query:lower(),1,true) and #results<256 then results[#results+1]={path=f,label=f} end end; if seen>=2048 then break end end; a.status='Scanned '..seen..' | results '..#results; a:refresh(); if not w.minimized then os:windowDamage(w) end; S.sleep(0) end
    running=false; a.status='Done | '..seen..' scanned, '..#results..' found (bounded)'; a:refresh(); os:windowDamage(w)
  end,{background=true}); if not id then running=false; a.status=e end end)
 end
 return L.new(os,w,{title='File Search',header='Results (max 256)',rows=function() return results end,actions={{'Open',function(a,r) if r then os:openPath(r.path) else start(a) end end},{'Search',start},{'Root',function(a) if not running then a:prompt('Search root',root,function(p) root=P.clean(p) or root end) end end},{'Folder',function(a,r) if r then os:open('files',{path=P.parent(r.path)}) end end}}})
end
return M
