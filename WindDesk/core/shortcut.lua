local P=require('core.path'); local M={}
function M.read(fs,path)
 local s,e=fs.read(path,1024); if not s then return nil,e end
 local kind,target=s:match('^WDL1\n([%a]+)\n([^\n]+)\n$')
 if kind=='path' and P.clean(target)==target then return kind,target end
 if kind=='app' and target:match('^[%w_]+$') then return kind,target end
 return nil,'Invalid shortcut'
end
function M.create(fs,name,kind,target)
 if kind=='path' and (type(target)~='string' or P.clean(target)~=target) or kind=='app' and (type(target)~='string' or not target:match('^[%w_]+$')) or kind~='app' and kind~='path' then return nil,'Invalid target' end
 name=tostring(name):gsub('[/\\%c]','_'):sub(1,70); if name=='' then name='Shortcut' end
 for i=1,99 do local filename=name..(i==1 and '' or ' ('..i..')')..'.lnk'; local dst=P.join('/WindDeskData/Desktop',filename)
  if dst and not fs.exists(dst) then return fs.write(dst,'WDL1\n'..kind..'\n'..target..'\n') end
 end
 return nil,'Too many shortcuts with this name'
end
return M
