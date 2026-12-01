local G=require('WindGUI'); local T=G.theme; local U=require('core.text')
local M={}; local base='HKCU/Software/WindDesk/'
local pages={{'Home','settings'},{'System','devices'},{'Personalization','paint'},{'Performance','monitor'},{'Apps','apps'},{'Accounts','properties'},{'Storage','disks'},{'About','about'},{'Time & language','clock'}}
function M.create(os,w,arg)
 local a=G.window.attach(os,w); local function tr(v) return os:tr(v) end; local profile=os.hw.profile and os.hw.profile.name or 'Local User'; a.page=1; a.query=''; local nav,body,heading,search
 local function get(k,n,d) return os.registry:get(base..k,n,d) end
 local function save(k,n,t,v) return os:commit(function(r) return r:set(base..k,n,t,v) end)==true end
 local function label(parent,x,y,ww,text,muted) return parent:addChild(G.label.create(x,y,ww,1,{text=tr(text),fg=muted and T.muted or nil})) end
 local function button(parent,x,y,ww,hh,text,fn,icon) return parent:addChild(G.button.create(x,y,ww,hh,{text=tr(text),onClick=fn,icon=icon,align=icon and 'left' or nil})) end
 function a:buildPage()
  if not body then return end; body:clear(); body.offset=0; heading:setText(tr(pages[self.page][1])); local bw=body.w; local y=1
  local function card(title,desc,icon,height)
   local h=height or 5; local c=body:addChild(G.card.create(1,y,bw-1,h)); y=y+h+1
   if icon and bw>=32 then c:addChild(G.icon.create(2,2,4,2,{icon=icon,size=4})) end
   local left=icon and bw>=32 and 7 or 2; label(c,left,2,bw-left-1,title); label(c,left,3,bw-left-1,desc,true); return c,left,h
  end
  local function switch(title,desc,k,n,default,icon)
   local c,l,h=card(title,desc,icon,bw>=58 and 5 or 6)
   local xx=bw>=58 and bw-13 or l; local yy=bw>=58 and 2 or 4
   if bw>=58 then c.children[#c.children-1].w=math.max(1,xx-l-1); c.children[#c.children].w=math.max(1,xx-l-1) end
   c:addChild(G.switch.create(xx,yy,12,2,{value=get(k,n,default)==true,onChange=function(_,v) return save(k,n,'REG_BOOL',v) end}))
  end
  local function link(title,desc,icon,fn)
   local c,l=card(title,desc,icon,5); c.onClick=fn; c:addChild(G.button.create(bw-5,2,4,2,{text='>',onClick=fn}))
   c.children[#c.children-2].w=math.max(1,bw-l-6); c.children[#c.children-1].w=math.max(1,bw-l-6)
  end
  local function go(i) return function() self:select(i) end end
  local function open(id) return function() os:open(id) end end
  if self.page==1 then
   local c,l=card('WindDesk Pro',profile..'  /  '..tr('Local account'),'properties',6); label(c,l,4,bw-l-1,os.w..' x '..os.h..'   |   Version 0.6.1',true)
   link('System','Display, devices and information','devices',go(2)); link('Personalization','Themes, colors and desktop','paint',go(3)); link('Performance','Background freeze and effects','monitor',go(4)); link('Apps','Startup and default applications','apps',go(5)); link('Storage','Disks and file management','disks',go(7)); link('Date & Time','Internet time and time zone','clock',open('datetime'))
  elseif self.page==2 then
   local c,l=card('Display',os.w..' x '..os.h..' character cells','devices',6); label(c,l,4,bw-l-1,'Hardware resolution is selected at boot.',true)
   switch('Fine pixel graphics','Quadrant icons and micro controls','Personalization','FinePixels',true,'image'); link('Device Manager','Connected OpenComputers components','devices',open('devices')); link('System information','RAM, architecture and version','about',open('about'))
  elseif self.page==3 then
   local c,l=card('Choose your mode','Light or dark system appearance','paint',6)
   local mode=get('Personalization','Theme','dark'); local d=c:addChild(G.dropdown.create(l,4,math.min(22,bw-l-1),1,{text=mode,items={'dark','light'},value=mode=='light' and 2 or 1,onChange=function(_,v) local ok=save('Personalization','Theme','REG_SZ',v==2 and 'light' or 'dark'); if ok then self:rebuild() end; return ok end}))
   local c2,l2=card('Accent color','Select a system accent','paint',7); local colors={0x65B5FF,0x59C9A5,0xB58CFF,0xE9A452,0xE67591,0x7B9DFF}; local gap=math.max(2,math.min(5,math.floor((bw-l2-1)/#colors)))
   for i,col in ipairs(colors) do local v=col; c2:addChild(G.button.create(l2+(i-1)*gap,4,gap-1,2,{text=get('Personalization','Accent',0)==v and '*' or '',bg=v,onClick=function() if save('Personalization','Accent','REG_DWORD',v) then self:buildPage() end end})) end
   local cb,lb=card('Background','Four lightweight procedural backgrounds','image',6); local bg=get('Personalization','Background',1); local names={}; for i,n in ipairs(require('core.background').names) do names[i]=tr(n) end; cb:addChild(G.dropdown.create(lb,4,math.min(24,bw-lb-1),1,{text=names[bg] or names[1],items=names,value=bg,onChange=function(_,i) return save('Personalization','Background','REG_DWORD',i) end}))
   switch('Animation effects','Smooth focus and switch transitions','Personalization','Animations',true,'clock'); switch('Desktop icons','Show application and file shortcuts','Desktop','ShowIcons',true,'apps'); switch('Align icons to grid','Snap after dragging','Desktop','SnapToGrid',false,'apps'); switch('Centered taskbar','Align taskbar icons in the center','Taskbar','CenterProxy',true,'apps')
   local last=body.children[#body.children]; local sw=last.children[#last.children]; sw.value=os.taskAlign~='left'; sw.phase=sw.value and 1 or 0; sw.onChange=function(_,v) return save('Taskbar','Alignment','REG_SZ',v and 'center' or 'left') end
   link('Reset icon positions','Restore the default desktop layout','folder',function() if os:commit(function(r) r:delete(base..'Desktop/Icons'); return r:ensure(base..'Desktop/Icons') end) then os:refreshIcons() end end)
  elseif self.page==4 then
   switch('Freeze background windows','Suspend inactive window-owned tasks','Performance','FreezeBackground',true,'monitor')
   local c,l=card('Freeze delay','Seconds before an inactive window freezes','clock',7); local value=get('Performance','FreezeDelay',5); local valueLabel=label(c,l,4,bw-l-1,tostring(value)..' seconds',true)
   local sl=c:addChild(G.slider.create(l,5,math.max(4,bw-l-2),1,{min=0,max=60,value=value,step=1,onChange=function(_,v) local n=math.floor(v+.5); valueLabel:setText(n..' seconds'); return true end})); button(c,bw-10,4,9,1,'Apply',function() if save('Performance','FreezeDelay','REG_DWORD',math.floor(sl.value+.5)) then os:notify('Freeze delay saved') end end)
   switch('Animation effects','Disable to reduce GPU updates','Personalization','Animations',true,'clock'); switch('Fine pixel graphics','Two-color quadrant rendering','Personalization','FinePixels',true,'image'); link('Task Manager','View frozen windows and tasks','monitor',open('monitor')); link('Services','Manage system background services','services',open('services'))
  elseif self.page==5 then link('Installed apps','Browse and launch local programs','apps',open('apps')); link('Startup apps','Choose what starts at login','startup',open('startup')); link('Default apps','File type associations','associations',open('associations')); link('WindGUI Gallery','SDK controls and graphics demo','apps',open('sdkdemo'))
  elseif self.page==6 then local c,l=card(profile,'Local account','properties',6); label(c,l,4,bw-l-1,'Profile data: HKEY_CURRENT_USER',true); link('Sign out','Switch or create another local profile','properties',function() os:signOut() end)
   local cl,ll=card('Language','Choose your display language','settings',7); local langs=require('core.localization').languages; local names,idx={},1; for i,v in ipairs(langs) do names[i]=v[2]; if os.language==v[1] then idx=i end end
   cl:addChild(G.dropdown.create(ll,4,math.min(24,bw-ll-1),2,{text=names[idx],items=names,value=idx,onChange=function(_,i) local ok=save('International','Language','REG_SZ',langs[i][1]); if ok then self:rebuild() end; return ok end})); link('Registry Editor','Inspect persistent system settings','regedit',open('regedit'))
  elseif self.page==7 then link('Disk usage','Storage capacity and free space','disks',open('disks')); link('File Explorer','Manage documents and folders','folder',open('files')); link('Recycle Bin','Restore deleted files','recycle',open('recycle')); switch('Show hidden files','Include hidden entries in Explorer','Explorer','ShowHidden',false,'folder')
  elseif self.page==9 then link('Date & Time','Internet time and time zone','clock',open('datetime')); link('Language','Choose your display language','settings',go(6))
  else local c,l=card('WindDesk 0.6.1','WindGUI SDK 1.1 / OpenComputers','about',7); label(c,l,4,bw-l-1,'Cooperative tasks / dirty compositor',true); label(c,l,5,bw-l-1,'HAL ready for a future BDS adapter',true); link('System information','Hardware and memory','about',open('about')); link('Help Center','Keyboard shortcuts and documentation','help',open('help')) end
  body.contentHeight=y-1; self.layoutDirty=true; self:invalidate()
 end
 function a:select(i) self.page=i; for _,n in ipairs(nav.children) do if n.page then n.selected=n.page==i; n:invalidate() end end; self:buildPage() end
 function a:rebuild()
  self.root:clear(); local ww,hh=self.width,self.height; local wide=ww>=65 and hh>=25; local sidebar=wide and math.min(27,math.floor(ww*.29)) or 0
  nav=self:addChild(G.container.create(1,1,wide and sidebar or ww,wide and hh or 3,{bg=T.sidebar}))
  if wide then
   nav:addChild(G.icon.create(2,2,6,3,{icon='properties',size=6})); label(nav,9,2,sidebar-9,profile); label(nav,9,3,sidebar-9,'Local account',true)
   search=nav:addChild(G.textbox.create(2,6,sidebar-3,2,{placeholder=tr('Find a setting'),limit=32,text=self.query,onEdit=function(_,v) self.query=v; local q=v:lower(); for _,n in ipairs(nav.children) do if n.page then n:setVisible(q=='' or tr(pages[n.page][1]):lower():find(q,1,true)~=nil) end end end}))
   for i,p in ipairs(pages) do local idx=i; local n=button(nav,2,8+(i-1)*2,sidebar-3,2,p[1],function() self:select(idx) end,p[2]); n.page=i; n.selected=i==self.page; n.visible=self.query=='' or tr(p[1]):lower():find(self.query:lower(),1,true)~=nil end
  else
   local names={}; for i,p in ipairs(pages) do names[i]=tr(p[1]) end
   nav:addChild(G.dropdown.create(2,1,ww-3,2,{text=tr(pages[self.page][1]),items=names,value=self.page,onChange=function(_,v) self:select(v) end}))
  end
  local left=sidebar+2; local bw=ww-left-1
  local bodyY=wide and 5 or 4
  heading=label(self.root,left,wide and 2 or 3,bw,pages[self.page][1]); heading.fg=T.accent; if wide then label(self.root,left,3,bw,'Settings  /  WindDesk',true) end
  body=self:addChild(G.scrollview.create(left,bodyY,bw,math.max(1,hh-bodyY+1),{bg=T.window})); self:buildPage(); self.layoutDirty=true
 end
 a.onLayout=function(self) self:rebuild() end; a:prepare(); return a
end
return M
