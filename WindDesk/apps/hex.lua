local L=require('core.listview'); local P=require('core.path'); local M={id='hex',title='Hex Viewer',icon='[H]',w=70,h=22,minw=36,minh=11}
function M.create(os,w,arg)
 local path=arg and arg.path; local page=0; local data=''; local err; if path then data,err=os.hw.fs.read(path,32768); data=data or '' end
 return L.new(os,w,{title='Hex Viewer | '..(path or '(no file)'),header='Offset    Hex bytes                ASCII',rows=function(a) local out={}; for i=page*1024+1,math.min(#data,(page+1)*1024),8 do local s=data:sub(i,i+7); local hex=s:gsub('.',function(c) return string.format('%02X ',c:byte()) end); out[#out+1]={label=string.format('%06X  %-24s %s',i-1,hex,s:gsub('[^ -~]','.'))} end; a.status=err or (#data..' bytes | page '..(page+1)..'/'..math.max(1,math.ceil(#data/1024))); return out end,actions={{'Open',function(a) a:prompt('Absolute file path',path or '/',function(p) p=P.clean(p); if p then os:open('hex',{path=p}) end end) end},{'Prev',function(a) page=math.max(0,page-1);a.selected,a.offset=1,0;a:refresh() end},{'Next',function(a) page=math.min(math.max(0,math.ceil(#data/1024)-1),page+1);a.selected,a.offset=1,0;a:refresh() end}}})
end
return M
