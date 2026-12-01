local P=require('core.path'); local U=require('core.text'); local T=require('core.theme'); local W=require('core.widgets'); local Icons=require('core.icons')
local M={}; local base='HKCU/Software/WindDesk/'; local iconKey=base..'Desktop/Icons'
function M.init(os)
  local R=require('core.registry'); os.registry=R.new(os.hw.fs); local ok,e=os.registry:load(); if not ok then os.registryBroken=true; os:notify('Registry recovery needed: '..tostring(e)) end
  require('core.defaults')(os.registry)
  for _,p in ipairs({'/WindDeskData/System','/WindDeskData/Notes','/WindDeskData/Files','/WindDeskData/Desktop','/WindDeskData/Recycle'}) do local made,why=os.hw.fs.mkdir(p); if not made then os:notify(tostring(why)) end end
  if os.hw.profile then os.registry:set(base..'Profile','Name','REG_SZ',os.hw.profile.name) end
  if not os.registryBroken and not os.hw.fs.exists(os.registry.file) then local saved,why=os.registry:save(); if not saved then os:notify(tostring(why)) end end
  os.fileops=require('core.fileops').new(os.hw.fs,os.registry); os.startQuery=''; os.startPage=0; os.icons={}; os.hidden=false; os.jobs=0
  os.realtime=require("core.realtime").new(os.hw,os.registry); os.realtime.readOnly=os.registryBroken
  M.apply(os); M.icons(os); require("core.services").init(os)
end
function M.apply(os)
  local r=os.registry
  local code=r:get(base..'International','Language','en'); if code~=os.language then
   os.locale,os.language=require('core.localization').load(code); U.allowWide=os.language=='zh'; os.render.wideText=U.allowWide
   for _,w in ipairs(os.windows) do if w.baseTitle then w.title=os:tr(w.baseTitle) end end
   if os.icons then M.icons(os) end
  end
  os.background=U.clamp(tonumber((r:get(base..'Personalization','Background',1))) or 1,1,4)
  local accent=r:get(base..'Personalization','Accent',0x65B5FF); if type(accent)=='number' and accent>=0 and accent<=0xFFFFFF then T.accent=accent end
  local light=r:get(base..'Personalization','Theme')=='light'; require('core.palette').apply(light)
  os.scheduler.limit=U.clamp(tonumber((r:get('HKLM/Software/WindDesk/Limits','MaxTasks',32))) or 32,4,48)
  os.taskAlign=r:get(base..'Taskbar','Alignment','center'); os.showIcons=r:get(base..'Desktop','ShowIcons',true)~=false
  os.freezeEnabled=r:get(base..'Performance','FreezeBackground',true)==true
  os.freezeDelay=U.clamp(tonumber((r:get(base..'Performance','FreezeDelay',5))) or 5,0,60)
  os.animations=r:get(base..'Personalization','Animations',true)==true
  os.finePixels=r:get(base..'Personalization','FinePixels',false)==true
  if os.realtime then os.realtime:apply() end
  os.scheduler:sync()
  if not os.animations then os.animator:tick() end
  os:all()
end
function M.commit(os,fn)
  if os.registryBroken then os:notify('Registry is in recovery mode'); return nil end
  local ok,e=os.registry:transaction(fn); if not ok then os:notify(tostring(e)); return nil end; M.apply(os); require("core.services").sync(os); return true
end
function M.icons(os)
  local list={}; os.selectedIcon=nil; os.lastIcon=nil
  for _,id in ipairs({'files','notes','calc','settings','recycle','regedit','terminal','monitor','paint','search','calendar','apps','devices','disks','events','help'}) do
   local a=os:findApp(id); if a then list[#list+1]={id=id,title=os:tr(a.title),icon=a.icon} end
  end
  local items=os.hw.fs.list('/WindDeskData/Desktop/') or {}
  for _,item in ipairs(items) do if #list>=96 then break end; if item.name~='' then list[#list+1]={id='file:'..item.name,title=item.name,icon=Icons.forFile(item.name,item.dir),path='/WindDeskData/Desktop/'..item.name} end end
  os.iconSize=os.w>=130 and os.h>=40 and 10 or os.h>=26 and 8 or 6
  os.iconW=os.iconSize+4; os.iconH=os.iconSize/2+2
  local rows=math.max(1,math.floor((os.h-3)/os.iconH)); local cols=math.max(1,math.floor(os.w/os.iconW)); os.icons={}; os.iconPages=math.max(1,math.ceil(#list/(rows*cols))); os.iconPage=U.clamp(os.iconPage or 1,1,os.iconPages)
  local first=(os.iconPage-1)*rows*cols+1
  for i=first,math.min(#list,first+rows*cols-1) do local v=list[i]; local j=i-first
   local x,y=tostring(os.registry:get(iconKey,v.id,'') or ''):match('^(%d+),(%d+)$')
   v.x=U.clamp(tonumber(x) or 1+math.floor(j/rows)*os.iconW,1,os.w-os.iconW+1); v.y=U.clamp(tonumber(y) or 1+(j%rows)*os.iconH,1,os.h-1-os.iconH); local cap=os.iconW-1; local title=v.title; local first=U.cut(title,cap); local rest=table.concat(U.cells(title),'',U.len(first)+1)
   if rest~='' and first:find(' ',1,true) then local prefix=first:match('^(.*) [^ ]*$'); if prefix and #prefix>0 then first=prefix; rest=table.concat(U.cells(title),'',U.len(first)+2) end end
   if U.len(rest)>cap then rest=U.cut(rest,cap-1)..'…' end
   v.label1,v.label2=first,rest; os.icons[#os.icons+1]=v
  end; os:all()
end
function M.iconDamage(os,v) os:damage(v.x,v.y,os.iconW,os.iconH) end
function M.drawIcons(os,r,y)
 if not os.showIcons then return end
 for _,v in ipairs(os.icons) do if y>=v.y and y<v.y+os.iconH then
  local sel=os.selectedIcon==v; local bg=sel and T.accentDark or nil
  if sel then r:fill(v.x,y,os.iconW,1,bg,T.text) end
  Icons.draw(r,v.icon,v.x+2,v.y,os.iconSize)
  local iy=y-v.y-os.iconSize/2
  if iy==0 or iy==1 then
   local first,rest=v.label1,v.label2
   local txt=iy==0 and first or rest
   r:write(v.x+math.floor((os.iconW-U.len(txt))/2),y,txt,bg,0xF0F4FC,os.iconW)
  end
 end end
end
function M.iconAt(os,x,y) if not os.showIcons then return end; for i=#os.icons,1,-1 do local v=os.icons[i]; if W.inside(x,y,v.x,v.y,os.iconW,os.iconH) then return v end end end
function M.openPath(os,p,depth)
  depth=depth or 0; if depth>8 then os:notify("Shortcut loop"); return end
  if p:lower():sub(-4)==".lnk" then local kind,target=require("core.shortcut").read(os.hw.fs,p); if kind=="app" then return os:open(target) elseif kind=="path" then return M.openPath(os,target,depth+1) else os:notify(target); return end end
  if os.hw.fs.isDirectory and os.hw.fs.isDirectory(p) then return os:open('files',{path=p}) end
  local ext=p:match('(%.[^./]+)$'); local app=ext and os.registry:get('HKCR/'..ext,'OpenWith') or 'hex'; if not os:findApp(app) then app='hex' end; return os:open(app,{path=p})
end
function M.openIcon(os,v) if v.path then M.openPath(os,v.path) else os:open(v.id) end end
function M.saveIcon(os,v)
 if os.registry:get(base..'Desktop','SnapToGrid',false) then v.x=U.clamp(1+math.floor((v.x-1+os.iconW/2)/os.iconW)*os.iconW,1,os.w-os.iconW+1); v.y=U.clamp(1+math.floor((v.y-1+os.iconH/2)/os.iconH)*os.iconH,1,os.h-1-os.iconH) end
 if os.registryBroken then os:notify('Registry recovery mode'); return false end
 local ok,e=os.registry:transaction(function(r) return r:set(iconKey,v.id,'REG_SZ',v.x..','..v.y) end)
 if not ok then os:notify(tostring(e)); return false end
 return true
end
function M.startList(os)
  local out={}; local q=os.startQuery:lower(); for _,a in ipairs(os.apps) do if a.title:lower():find(q,1,true) or os:tr(a.title):lower():find(q,1,true) or a.id:find(q,1,true) then out[#out+1]=a end end
  return out
end
function M.startLayout(os,w,h)
 local size=h>=20 and 8 or h>=14 and 6 or 4
 local cols=math.max(2,math.floor((w-4)/14)); local rowH=size/2+1
 local rows=math.max(1,math.floor((h-6)/rowH))
 return cols,rowH,rows,size
end
function M.startPage(os,h)
 local _,_,w=os:startRect(); local cols,_,rows=M.startLayout(os,w,h)
 local all=M.startList(os); local size=cols*rows; local pages=math.max(1,math.ceil(#all/size)); os.startPage=U.clamp(os.startPage,0,pages-1); local out={}; for i=os.startPage*size+1,math.min(#all,(os.startPage+1)*size) do out[#out+1]=all[i] end; return out,pages
end
return M
