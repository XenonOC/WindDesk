local L=require('core.listview'); local M={id='recycle',title='Recycle Bin',icon='[B]',w=60,h=19,minw=34,minh=11}
function M.create(os,w)
 return L.new(os,w,{title='Recycle Bin',header='Original location',rows=function() local out={}; for _,v in ipairs(os.fileops:recycled()) do out[#out+1]={id=v.name,label=tostring(v.value)} end; return out end,actions={{'Restore',function(a,r) if r and not os.registryBroken then a:message(os.fileops:restore(r.id)); os:refreshIcons() end end},{'Refresh',function(a) a:refresh() end},{'Recovery',function() os:open('files',{path='/WindDeskData/Recycle'}) end}}})
end
return M
