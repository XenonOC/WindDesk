local L=require('core.listview'); local P=require('core.path'); local S=require('core.scheduler')
local T=require('core.theme'); local U=require('core.text'); local W=require('core.widgets'); local I=require('core.icons')
local M={id='files',title='Explorer',icon='[F]',w=68,h=23,minw=34,minh=12}
function M.create(os,w,arg)
  local fs= os.hw.fs; local path=P.clean(arg and arg.path or '/WindDeskData/Files') or '/'; local history={}; local filter=''; local busy=false; local sort='name'; local grid=false
  local function refresh(a) a.title='Explorer  |  '..path; a.header='Name                           Type'; a:refresh() end
  local function go(a,p,back) p=P.clean(p); if not p then a.status='Invalid path'; return end; local list,e=fs.list(p=='/' and '/' or p..'/'); if not list then a.status=tostring(e); return end; if not back then history[#history+1]=path; if #history>32 then table.remove(history,1) end end; path=p; filter=''; a.selected,a.offset=1,0; refresh(a) end
  local function picked(row) return row and row.path end
  local actions={
    {'Open',function(a,row) if row then if row.dir then go(a,row.path) else os:openPath(row.path) end end end},
    {'Up',function(a) go(a,P.parent(path)) end},
    {'Copy',function(a,row) if row then os.fileClipboard={path=row.path,cut=false}; a.status='Copied to clipboard' end end},
    {'Paste',function(a) local c=os.fileClipboard; if not c or busy then return end; local dst,e=P.join(path,P.name(c.path)); if not dst then a.status=e; return end
      if c.cut then local ok,why=os.fileops:rename(c.path,dst); if ok then os.fileClipboard=nil; os:refreshIcons() end; a:message(ok,why); return end
      busy=true; os.jobs=os.jobs+1; local id,why=os.scheduler:spawn(os,function()
        local ran,ok,e=pcall(os.fileops.copy,os.fileops,c.path,dst,function() S.sleep(0) end)
        busy=false; os.jobs=os.jobs-1; if not ran then e=ok; ok=false end; if not w.closed then a:message(ok,e); os:windowDamage(w) end; os:refreshIcons(); os:notify(ok and 'Copy complete' or tostring(e))
      end); if not id then busy=false; os.jobs=os.jobs-1; a.status=why else a.status='Copying in background...' end
    end},
    {'New folder',function(a) a:prompt('Folder name','',function(n) local p,e=P.join(path,n); if not p then a:message(nil,e); return end; a:message(os.fileops:mkdir(p)); os:refreshIcons() end) end},
    {'Rename',function(a,row) if row then a:prompt('New name',P.name(row.path),function(n) local p,e=P.join(path,n); if not p then a:message(nil,e); return end; a:message(os.fileops:rename(row.path,p)); os:refreshIcons() end) end end},
    {'Recycle',function(a,row) if row then a:prompt('Type YES to recycle '..P.name(row.path),'',function(n) if n=='YES' then if os.registryBroken then a.status='Registry recovery mode'; return end; a:message(os.fileops:trash(row.path)); os:refreshIcons() end end) end end},
    {'Location',function(a) a:prompt('Absolute path',path,function(n) go(a,n) end) end}}
  local a=L.new(os,w,{title='Explorer | '..path,header='Name                           Type',actions=actions,rows=function(a)
    local items,e=fs.list(path=='/' and '/' or path..'/'); local out={}; if not items then a.status=tostring(e); return out end
    for _,v in ipairs(items) do if (os.registry:get('HKCU/Software/WindDesk/Explorer','ShowHidden',false) or v.name:sub(1,1)~='.') and v.name:lower():find(filter:lower(),1,true) then local p=P.join(path,v.name); if p then out[#out+1]={path=p,dir=v.dir,name=v.name,icon=I.forFile(v.name,v.dir),label=v.name} end end end
    table.sort(out,function(a,b) if a.dir~=b.dir then return a.dir end; if sort=='type' and a.icon~=b.icon then return a.icon<b.icon end; return a.name:lower()<b.name:lower() end)
    a.items=out; a.path=path; if not busy then a.status=#out..' items | F9 Cut / F10 Search / Backspace Up' end; return out
  end,key=function(a,char,key)
    if key==14 then go(a,P.parent(path)) elseif key==67 then local r=a:current(); if r and P.user(r.path) then os.fileClipboard={path=r.path,cut=true}; a.status='Cut: paste to move' end
    elseif key==68 then a:prompt('Filter this folder',filter,function(v) filter=v end)
    elseif key==211 then a:activate(7) elseif key==199 then go(a,'/WindDeskData/Files') elseif key==203 then local p=table.remove(history); if p then go(a,p,true) end elseif key==207 then local r=a:current(); if r then os:open('properties',{path=r.path}) end end end})
  local base=a.key; function a:key(char,key) if not self.input and (key==67 or key==68) then if key==67 then local r=self:current(); if r and P.user(r.path) then os.fileClipboard={path=r.path,cut=true}; self.status='Cut: paste to move' end else self:prompt('Filter this folder',filter,function(v) filter=v end) end else base(self,char,key) end end
  local oldDraw=a.draw; local oldKey=a.key
  local shortcuts={{'Home','/WindDeskData/Files','folder'},{'Desktop','/WindDeskData/Desktop','start'},{'Notes','/WindDeskData/Notes','note'},{'This PC','/','disks'},{'WindDesk','/WindDesk','apps'}}
  local function layout(ww,hh)
   local side=ww>=56 and 16 or 0; local cw=ww-side; local cols=grid and math.max(1,math.floor(cw/13)) or 1
   local rh=grid and 5 or 1; local rows=math.max(1,math.floor((hh-5)/rh)); return side,cw,cols,rh,rows
  end
  function a:ensure()
   local _,_,cols,_,rows=layout(w.w-2,w.h-2); local capacity=cols*rows
   self.selected=U.clamp(self.selected,1,math.max(1,#self.rows)); self.offset=math.floor(U.clamp(self.offset,0,math.max(0,#self.rows-1))/cols)*cols
   if self.selected<=self.offset then self.offset=math.floor((self.selected-1)/cols)*cols elseif self.selected>self.offset+capacity then self.offset=math.floor((self.selected-1)/cols)*cols-(rows-1)*cols end
  end
  local function shortcut(row) if not row then return end; local ok,e=require('core.shortcut').create(fs,row.name,'path',row.path); a:message(ok,e); if ok then os:refreshIcons() end end
  local function context(row,xx,yy)
   local items={{'Open',function() a:activate(1) end,row.icon},{'Copy',function() a:activate(3) end,'file'},{'Cut',function() if P.user(row.path) then os.fileClipboard={path=row.path,cut=true}; a.status='Cut to clipboard' else a.status='Protected path' end end,'file'},{'Rename',function() a:activate(6) end,'note'},{'Create shortcut',function() shortcut(row) end,'shortcut'},{'Recycle',function() a:activate(7) end,'recycle'},{'Properties',function() os:open('properties',{path=row.path}) end,'properties'}}
   os:context(xx,yy,items); os:windowDamage(w)
  end
  function a:draw(r,y,x,yy,ww,hh)
   if self.input then oldDraw(self,r,y,x,yy,ww,hh); return end
   local side,cw,cols,rh,rows=layout(ww,hh); local bx=x+side
   r:fill(x,yy,ww,1,T.title,T.text)
   W.button(r,x,yy,4,'<'); W.button(r,x+5,yy,4,'Up'); r:label(x+10,yy,path,T.input,T.text,ww-10)
   local actions={{'New',5},{'Copy',3},{'Paste',4},{'Rename',6},{'Delete',7},{grid and 'List' or 'Grid',9},{'Sort',10}}
   local tw=math.floor(ww/#actions); for i,v in ipairs(actions) do W.button(r,x+(i-1)*tw,yy+1,tw-1,v[1]) end
   if side>0 then r:fill(x,yy+2,side,hh-3,T.inactive,T.text); r:write(x+1,yy+2,'Quick access',T.inactive,T.muted,side-2)
    for i,v in ipairs(shortcuts) do local sy=yy+2+i; local bg=path==v[2] and T.accentDark or T.inactive; r:fill(x,sy,side,1,bg,T.text); I.drawSmall(r,v[3],x+1,sy,false); r:write(x+6,sy,v[1],bg,T.text,side-6) end
    r:fill(x+side-1,yy+2,1,hh-3,T.mutedBorder,T.mutedBorder)
   end
   r:label(bx,yy+2,grid and 'Icons' or ('Name'..string.rep(' ',math.max(1,cw-22))..'Type'),T.title,T.muted,cw)
   if y>=yy+3 and y<yy+3+rows*rh then
    local rownum=math.floor((y-yy-3)/rh); local cellw=math.floor(cw/cols)
    for j=0,cols-1 do local idx=self.offset+rownum*cols+j+1; local row=self.rows[idx]; if row then
     local px=bx+j*cellw; local py=yy+3+rownum*rh; local bg=idx==self.selected and T.accentDark or T.window; r:fill(px,py,cellw-1,rh,bg,T.text)
     if grid then I.draw(r,row.icon,px+math.floor((cellw-8)/2),py,8); local label=U.cut(row.name,cellw-1); r:write(px+math.floor((cellw-U.len(label))/2),py+4,label,bg,T.text,cellw-1)
     else I.drawSmall(r,row.icon,px,py,false); local namew=math.max(7,cw-16); r:write(px+5,py,row.name,bg,T.text,namew-5); r:write(px+namew+1,py,row.dir and 'Folder' or (row.name:match('%.([^%.]+)$') or 'File'),bg,T.muted,cw-namew-2) end
    end end
   end
   local capacity=cols*rows; if #self.rows>capacity then local len=rows*rh; local thumb=math.max(1,math.floor(len*capacity/#self.rows)); local pos=math.floor((len-thumb)*self.offset/math.max(1,#self.rows-capacity)); r:fill(x+ww-1,yy+3,1,len,T.input,T.input); r:fill(x+ww-1,yy+3+pos,1,thumb,T.muted,T.muted) end
   r:label(x,yy+hh-1,self.status,T.title,T.muted,ww)
  end
  local previousIndex,previousTime
  local function indexAt(self,x,y,ww,hh)
   local side,cw,cols,rh,rows=layout(ww,hh); if x<side or x>=ww or y<3 or y>=3+rows*rh then return end
   local col=math.floor((x-side)/math.floor(cw/cols)); if col>=cols then return end
   return self.offset+math.floor((y-3)/rh)*cols+col+1
  end
  function a:pointer(n,x,y,b,ww,hh)
   if self.input then self.drag=nil; return end
   if n=='drag' and self.drag then
    local d=self.drag; if math.abs(x-d.x)+math.abs(y-d.y)>=2 then d.moved=true; local row=self.rows[indexAt(self,x,y,ww,hh) or 0]; self.status=row and row.dir and ('Drop into '..row.name) or 'Drop onto a folder to move'; end; return
   elseif n=='drop' then
    local d=self.drag; self.drag=nil; if d and d.moved then
     local row=self.rows[indexAt(self,x,y,ww,hh) or 0]; local dest=row and row.dir and P.join(row.path,P.name(d.path))
     if dest and P.user(d.path) and P.user(dest) and not P.inside(dest,d.path) then self:prompt('Move to '..row.name..'? Type YES','',function(v) if v=='YES' then self:message(os.fileops:rename(d.path,dest)); os:refreshIcons() end end) else self.status='Move cancelled' end
    end; return
   end
   local side,cw,cols,rh,rows=layout(ww,hh)
   if n=='scroll' then self.selected=self.selected-b*cols; self:ensure(); return end
   if n~='touch' then return end
   if y==0 then if x<5 then local q=table.remove(history); if q then go(self,q,true) end elseif x<10 then self:activate(2) else self:activate(8) end; return end
   if y==1 then local tw=math.floor(ww/7); local idx=math.floor(x/tw)+1; local map={5,3,4,6,7}; if map[idx] then self:activate(map[idx]) elseif idx==6 then grid=not grid; self.offset=0; self:ensure() elseif idx==7 then sort=sort=='name' and 'type' or 'name'; self:refresh() end; return end
   if x<side and y>=3 and y<=7 then go(self,shortcuts[y-2][2]); return end
   if x>=side and y>=3 and y<3+rows*rh then local col=math.floor((x-side)/math.floor(cw/cols)); if col>=cols then return end; local idx=self.offset+math.floor((y-3)/rh)*cols+col+1
    if self.rows[idx] then self.selected=idx; local now=os.hw.clock(); if b==0 then self.drag={path=self.rows[idx].path,x=x,y=y} end; if b==1 then context(self.rows[idx],w.x+1+x,w.y+1+y) elseif previousIndex==idx and now-(previousTime or -10)<.45 then self.drag=nil; self:activate(1); previousIndex=nil else previousIndex,previousTime=idx,now end end
   end
  end
  function a:key(char,key)
   if self.input then return oldKey(self,char,key) end
   local _,_,cols=layout(w.w-2,w.h-2)
   if key==200 or key==208 then self.selected=self.selected+(key==200 and -cols or cols); self:ensure()
   elseif grid and (key==203 or key==205) then self.selected=self.selected+(key==203 and -1 or 1); self:ensure()
   elseif key==63 then self:activate(5) elseif key==64 then self:activate(6) else oldKey(self,char,key) end
  end
  a:ensure()
  return a
end
return M
