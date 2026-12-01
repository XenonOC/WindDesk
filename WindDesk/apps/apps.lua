local T=require('core.theme'); local I=require('core.icons'); local U=require('core.text'); local W=require('core.widgets')
local M={id='apps',title='All Apps',icon='apps',w=84,h=30,minw=34,minh=12}
local groups={files='System',notes='Productivity',calc='Productivity',settings='System',monitor='System',regedit='System',recycle='System',search='System',terminal='Tools',paint='Productivity',hex='Tools',calendar='Productivity',events='Tools',startup='System',properties='Tools',about='System',help='System',services='System',associations='System',devices='Tools',disks='Tools',clock='Productivity',apps='System',studio='Tools',sdkdemo='Tools'}
local desc={files='Browse, copy and organize files',notes='Create and edit text documents',calc='Evaluate arithmetic expressions',settings='Personalize your desktop',monitor='Monitor RAM and tasks',regedit='Edit typed HKEY values',recycle='Restore deleted files',search='Search files in background',terminal='Built-in file commands',paint='Create compact pixel drawings',hex='Inspect binary files',calendar='Browse dates',events='Review system messages',startup='Manage startup applications',properties='Inspect file information',about='View system information',help='Learn WindDesk controls',services='Manage background services',associations='Choose default file handlers',devices='Inspect hardware components',disks='Monitor storage usage',clock='Uptime and stopwatch',apps='Browse installed applications'}
function M.create(os,win)
 local a={query='',category='All',page=1,selected=1,status='Local catalog | no network needed',categories={'All','System','Productivity','Tools'}}
 function a:items() local out={}; for _,d in ipairs(os.apps) do if (self.category=='All' or groups[d.id]==self.category) and (d.title:lower():find(self.query:lower(),1,true) or os:tr(d.title):lower():find(self.query:lower(),1,true) or d.id:find(self.query:lower(),1,true)) then out[#out+1]=d end end; return out end
 function a:layout(ww,hh) local side=ww>=60 and 16 or 0; local cols=math.max(1,math.floor((ww-side)/29)); local rows=math.max(1,math.floor((hh-4)/6)); return side,cols,rows,math.floor((ww-side)/cols) end
 function a:pageItems(ww,hh) local side,cols,rows,cw=self:layout(ww,hh); local all=self:items(); local pages=math.max(1,math.ceil(#all/(cols*rows))); self.page=U.clamp(self.page,1,pages); return all,pages,side,cols,rows,cw end
 function a:draw(r,y,x,yy,ww,hh)
  local all,pages,side,cols,rows,cw=self:pageItems(ww,hh)
  r:label(x,yy,' Application catalog   /   Installed',T.title,T.accent,ww)
  r:label(x+1,yy+1,os:tr('Search')..': '..self.query,T.input,T.text,ww-2)
  if side>0 then r:fill(x,yy+2,side,hh-3,T.inactive,T.text); for i,c in ipairs(self.categories) do r:label(x+1,yy+2+i,c,c==self.category and T.accentDark or T.inactive,T.text,side-2) end; r:write(x+1,yy+8,'Local apps',T.inactive,T.muted,side-2) end
  for i=1,cols*rows do local d=all[(self.page-1)*cols*rows+i]; if d then local bx=x+side+((i-1)%cols)*cw; local by=yy+2+math.floor((i-1)/cols)*6; local bg=T.inactive
   r:fill(bx,by,cw-1,5,bg,T.text); I.draw(r,d.icon,bx+1,by,8)
   r:write(bx+10,by,os:tr(d.title),bg,T.text,cw-11); r:write(bx+10,by+1,groups[d.id] or 'App',bg,T.muted,cw-11)
   local detail=desc[d.id] or ''; if U.len(detail)>cw-11 then detail=U.cut(detail,cw-12)..'…' end; r:write(bx+10,by+2,detail,bg,T.muted,cw-11)
   W.button(r,bx+10,by+3,8,'Open',true); W.button(r,bx+19,by+3,math.min(8,cw-20),'Pin'); r:write(bx+1,by+4,'Installed',bg,T.green,9)
  end end
  W.button(r,x,yy+hh-2,7,'Prev'); W.button(r,x+8,yy+hh-2,7,'Next'); r:write(x+16,yy+hh-2,self.page..'/'..pages..'  '..#all..' apps',T.window,T.text,ww-16)
  r:label(x,yy+hh-1,self.status,T.title,T.muted,ww)
 end
 function a:pointer(n,x,y,b,ww,hh)
  local all,pages,side,cols,rows,cw=self:pageItems(ww,hh)
  if n=='scroll' then self.page=U.clamp(self.page-b,1,pages); return end
  if n~='touch' then return end
  if y==hh-2 then self.page=U.clamp(self.page+(x<8 and -1 or 1),1,pages); return end
  if x<side and y>=3 and y<=6 then self.category=self.categories[y-2]; self.page=1; return end
  if x>=side and y>=2 and y<hh-2 then local col=math.floor((x-side)/cw); local row=math.floor((y-2)/6); if col>=cols or row>=rows then return end
   local d=all[(self.page-1)*cols*rows+row*cols+col+1]; if not d then return end
   if (x-side)%cw>=19 and (y-2)%6==3 then local ok,e=require('core.shortcut').create(os.hw.fs,d.title,'app',d.id); self.status=ok and 'Shortcut created' or tostring(e); if ok then os:refreshIcons() end else os:open(d.id) end
  end
 end
 function a:key(char,k) if k==14 then self.query=U.cut(self.query,U.len(self.query)-1); self.page=1 elseif k==1 then self.query=''; self.page=1 elseif k==28 then local d=self:items()[1]; if d then os:open(d.id) end else local c=U.encode(char); if c and #self.query<64 then self.query=self.query..c;self.page=1 end end end
 return a
end
return M
