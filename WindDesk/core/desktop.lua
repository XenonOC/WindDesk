local R=require('core.render'); local S=require('core.scheduler'); local U=require('core.text'); local W=require('core.widgets'); local T=require('core.theme'); local Icons=require('core.icons')
local A=require("core.animation"); local State=require("core.desktop_state"); local Popup=require("core.popup")
local D={}; D.__index=D
local unpack=table.unpack or unpack
local function hit(x,y,a,b,w,h) return W.inside(x,y,a,b,w,h) end
function D.new(hw,apps)
  local w,h=hw.resolution(); assert(w>=40 and h>=16,'WindDesk requires at least 40x16')
  local self=setmetatable({hw=hw,w=w,h=h,render=R.new(hw,w,h),apps=apps,windows={},nextId=0,active=nil,start=false,menu=false,running=true,errors={},eventLog={},notice=nil,wall=1},D)
  self.animator=A.new(self)
  self.scheduler=S.new(hw.clock,function(owner,err) self:fail(owner,err) end)
  self.scheduler.shouldPause=function(owner,now) return self:isFrozen(owner,now) end
  self.clockText=self:clockLabel()
  self.quickText='Ready'
  self.scheduler:spawn(self,function() while self.running do
    if self.realtime then self.realtime:tick() end
    local n=self:clockLabel(); local date=self.realtime and self.realtime:date() or 'No date'; local changed=n~=self.clockText or date~=self.dateText
    if changed then self.clockText,self.dateText=n,date; self:damage(self.w-10,self.h-1,11,2) end
    for _,w in ipairs(self.windows) do if w.appId=='datetime' and not w.minimized then self:damage(w.x+1,w.y+2,w.w-2,3) elseif changed and w.appId=='calendar' and not w.minimized then self:windowDamage(w) end end
    if self.notice and self.hw.clock()>=self.notice.untilTime then self:clearNotice() end
    S.sleep(1)
  end end)
  State.init(self)
  self.clockText=self:clockLabel(); self.dateText=self.realtime:date()
  return self
end
function D:isFrozen(w,now)
  if not self.freezeEnabled or not w or not w._window or w.closed or w==self.active and not w.minimized then return false end
  if w.minimized then return true,w.minimizedSince or now or self.hw.clock() end
  local since=w.inactiveSince and w.inactiveSince+self.freezeDelay
  if since and (now or self.hw.clock())>=since then return true,since end
  return false
end
function D:tr(key) return require('core.localization').tr(self,key) end
function D:signOut()
 if not self.hw.accountStore then self:notify('Account session unavailable'); return false end
 if self.jobs>0 then self:notify('File operation running'); return false end
 for _,w in ipairs(self.windows) do if w.app and w.app.dirty then self:focus(w); self:notify('Save your changes first'); return false end end
 self.signingOut=true; self.running=false; return true
end
function D:clockLabel() return self.realtime and self.realtime:label() or '--:--' end
function D:damage(x,y,w,h) self.render:invalidate(x,y,w,h) end
function D:all() self:damage(1,1,self.w,self.h) end
function D:taskbar() self:damage(1,self.h-1,self.w,2) end
function D:windowDamage(w) self:damage(w.x,w.y,w.w+2,w.h+2) end
function D:content(w) return w.x+1,w.y+1,w.w-2,w.h-2 end
function D:clearNotice() if self.notice then self:damage(1,self.h-5,self.w,4); self.notice=nil end end
function D:notify(s) self.eventLog[#self.eventLog+1]={time=self.hw.clock(),text=tostring(s):sub(1,400)}; if #self.eventLog>64 then table.remove(self.eventLog,1) end; self.notice={text=U.cut(tostring(s),self.w-6),untilTime=self.hw.clock()+5}; self:damage(1,self.h-5,self.w,4) end
function D:fail(owner,err)
  local msg=tostring(err):gsub('\n.*',''); self.errors[#self.errors+1]=msg; if #self.errors>20 then table.remove(self.errors,1) end
  if owner and owner~=self and owner.id and not owner.closed then owner.failed=msg; self.scheduler:cancel(owner); self:windowDamage(owner) end
  self:notify('Error: '..msg)
end
function D:call(w,method,...)
  if not w or w.failed or not w.app or not w.app[method] then return true end
  local ok,a,b=pcall(w.app[method],w.app,...); if not ok then self:fail(w,a); return false end; return true,a,b
end
function D:fit(win)
  win.w=U.clamp(math.floor(win.w),math.min(win.minw,self.w),self.w)
  win.h=U.clamp(math.floor(win.h),math.min(win.minh,self.h-2),self.h-2)
  win.x=U.clamp(math.floor(win.x),1,self.w-win.w+1); win.y=U.clamp(math.floor(win.y),1,self.h-1-win.h)
end
function D:findApp(id) for _,a in ipairs(self.apps) do if a.id==id then return a end end end
function D:open(id,arg)
  local def=self:findApp(id); if not def then self:notify('Unknown app: '..tostring(id)); return end
  if #self.windows>=U.clamp(tonumber((self.registry:get("HKLM/Software/WindDesk/Limits","MaxWindows",16))) or 16,4,24) then self:notify('Window limit reached'); return end
  self:setStart(false); self:setMenu(false); Popup.close(self)
  self.nextId=self.nextId+1
  local w={_window=true,id=self.nextId,appId=id,title=self:tr(def.title),baseTitle=def.title,icon=def.icon,w=def.w or 48,h=def.h or 17,minw=def.minw or 28,minh=def.minh or 9}
  w.x=math.floor((self.w-w.w)/2)+1+(w.id-1)%4*2; w.y=math.floor((self.h-2-w.h)/2)+1+(w.id-1)%3
  self:fit(w); self.windows[#self.windows+1]=w
  local ok,app=pcall(def.create,self,w,arg); if ok and type(app)=='table' then w.app=app else self:fail(w,app or 'Invalid app') end
  self:focus(w); self:windowDamage(w); self:taskbar(); return w
end
function D:animateFocus(w,active)
 if not w or w.closed then return end
 self.animator:play(w,w,w.focusPhase or (active and 0 or 1),active and 1 or 0,.24,function(p) w.focusPhase=p; if not w.minimized then self:damage(w.x,w.y,w.w,1); self:damage(w.x,w.y+w.h-1,w.w,1); self:damage(w.x,w.y,1,w.h); self:damage(w.x+w.w-1,w.y,1,w.h) end end)
end
function D:focus(w)
  if w and w.closed then return end
  if self.active==w and (not w or not w.minimized) and (not w or self.windows[#self.windows]==w) then return end
  self.scheduler:sync(); local old=self.active; if old then old.inactiveSince=self.hw.clock(); self:call(old,"blur"); self:animateFocus(old,false); self:windowDamage(old) end
  if w then
    w.minimized=false; w.minimizedSince=nil; w.inactiveSince=nil
    for i,v in ipairs(self.windows) do if v==w then table.remove(self.windows,i); break end end
    self.windows[#self.windows+1]=w; self:windowDamage(w)
  end
  self.active=w; if w then self:animateFocus(w,true) end; self.scheduler:sync(); self:taskbar()
end
function D:top() for i=#self.windows,1,-1 do if not self.windows[i].minimized then return self.windows[i] end end end
function D:minimize(w) self:windowDamage(w); w.minimized=true; w.minimizedSince=self.hw.clock(); if self.active==w then self:focus(self:top()) end; self.scheduler:sync(); self:taskbar() end
function D:close(w)
  if w.closed then return end
  local ok,allow=self:call(w,'close'); if ok and allow==false then return end
  self:windowDamage(w); self.scheduler:cancel(w); self.animator:cancelOwner(w); w.closed=true
  for i,v in ipairs(self.windows) do if v==w then table.remove(self.windows,i); break end end
  if self.active==w then self:focus(self:top()) end
  if self.capture and self.capture.win==w then self.capture=nil end; self:taskbar()
end
function D:maximize(w)
  self:windowDamage(w)
  if w.restore then w.x,w.y,w.w,w.h=unpack(w.restore); w.restore=nil
  else w.restore={w.x,w.y,w.w,w.h}; w.x,w.y,w.w,w.h=1,1,self.w,self.h-2 end
  self:fit(w); self:call(w,'resize'); self:windowDamage(w)
end
function D:snap(w,side)
  if w.restore then self:maximize(w) end
  local half=math.floor(self.w/2); if w.minw>half then self:notify('Window too wide for half-screen'); return end
  self:move(w,side=='left' and 1 or half+1,1,side=='left' and half or self.w-half,self.h-2)
end
function D:move(w,x,y,ww,hh)
  self:windowDamage(w); local oldw,oldh=w.w,w.h; w.x,w.y,w.w,w.h=x,y,ww or w.w,hh or w.h; self:fit(w)
  if oldw~=w.w or oldh~=w.h then self:call(w,'resize') end; self:windowDamage(w)
end
function D:startRect() local w=math.min(78,self.w-4); local h=math.min(34,self.h-3); return math.floor((self.w-w)/2)+1,self.h-1-h,w,h end
function D:setStart(v) if self.start~=v then if v then self.startQuery=""; self.startPage=0 end; local x,y,w,h=self:startRect(); self:damage(x,y,w+2,h+2); self.start=v end end
function D:setMenu(v,x,y) if self.menu then self:damage(self.menu.x,self.menu.y,23,8) end; self.menu=v and {x=math.min(x,self.w-22),y=math.min(y,self.h-9)} or false; if self.menu then self:damage(self.menu.x,self.menu.y,23,8) end end
function D:barItems()
  local out={{kind='start',icon='start'}}; local max=math.max(2,math.floor((self.w-26)/5)); local pinned={'files','notes','terminal','settings','apps'}
  local room=math.max(0,max-2-math.min(#self.windows,max-2)); for i=1,math.min(room,#pinned) do local a=self:findApp(pinned[i]); if a then out[#out+1]={kind='app',id=a.id,icon=a.icon} end end
  for i=#self.windows,1,-1 do if #out<max-1 then local w=self.windows[i]; out[#out+1]={kind='window',win=w,icon=w.icon,title=w.title} end end
  if #out<max then out[#out+1]={kind='app',id='monitor',icon='monitor'} end
  local width=#out*5; local x=self.taskAlign=='left' and 2 or math.max(1,math.floor((self.w-11-width)/2)+1); for i,v in ipairs(out) do v.x=x+(i-1)*5 end; return out
end
function D:wallpaper(r,y)
 require("core.background").draw(self,r,y)
 State.drawIcons(self,r,y)
 if y==self.h-2 and self.iconPages>1 then
  local label='< Desktop '..self.iconPage..'/'..self.iconPages..' >'; r:write(self.w-U.len(label),y,label,T.desktop,0xA5B1C2)
 end
end
function D:drawShadow(r,x,y,w,h)
 r:shade(x+w,y+1,1,h,150); r:shade(x+w+1,y+2,1,h,205)
 r:shade(x+1,y+h,w-1,1,150); r:shade(x+2,y+h+1,w-1,1,205)
end
function D:drawWindow(r,y,w)
  if w.minimized or y<w.y or y>w.y+w.h+1 then return end
  local x,yy,ww,hh=w.x,w.y,w.w,w.h
  if not w.restore then self:drawShadow(r,x,yy,ww,hh) end
  if y>=yy+hh then return end
  local active=self.active==w; local phase=w.focusPhase or (active and 1 or 0); local border=A.mix(T.mutedBorder,T.border,phase)
  local edge=y==yy or y==yy+hh-1
  if edge and not w.restore then
   r:fill(x+1,y,ww-2,1,border,border)
   if y==yy then r:pixel(x,nil,border); r:pixel(x+ww-1,nil,border) else r:pixel(x,border,nil); r:pixel(x+ww-1,border,nil) end
  else r:fill(x,y,ww,1,border,border) end
  if not edge then r:fill(x+1,y,ww-2,1,T.window,T.text) end
  local bar=A.mix(T.inactive,T.title,phase)
  r:fill(x+1,yy,ww-2,1,bar,T.text); Icons.drawSmall(r,w.icon,x+2,yy,active); r:write(x+7,yy,U.cut(w.title,ww-20),bar,T.text,ww-20)
  r:label(x+ww-10,yy,' − ',bar,T.text,3); r:label(x+ww-7,yy,w.restore and ' ▣ ' or ' □ ',bar,T.text,3); r:label(x+ww-4,yy,' × ',active and T.red or bar,T.text,3)
  r:write(x+ww-2,yy+hh-1,'/',border,T.muted)
  if y>yy and y<yy+hh-1 then
    r:clip(x+1,ww-2)
    if w.failed then r:write(x+2,yy+2,'Application error',T.window,T.accent,ww-4); r:write(x+2,yy+4,w.failed,T.window,T.text,ww-4)
    else self:call(w,'draw',r,y,x+1,yy+1,ww-2,hh-2) end
    r:unclip()
  end
end
function D:draw(r,y)
  local first=1; local covered=false
  for i=#self.windows,1,-1 do local w=self.windows[i]; if not w.minimized and y>=w.y and y<w.y+w.h and w.x<=r.a and w.x+w.w-1>=r.b and (w.restore or (y>w.y and y<w.y+w.h-1) or (r.a>w.x and r.b<w.x+w.w-1)) then first=i; covered=true; break end end
  if not covered then self:wallpaper(r,y) end
  for i=first,#self.windows do self:drawWindow(r,y,self.windows[i]) end
  if self.start then
    local x,yy,w,h=self:startRect(); self:drawShadow(r,x,yy,w,h); r:fill(x,yy,w,h,T.border,T.border); r:fill(x+1,yy+1,w-2,h-2,T.window,T.text)
    r:write(x+2,yy+1,'WindDesk  /  '..self:tr('Start'),T.window,T.accent,w-4); r:label(x+2,yy+2,self:tr('Search')..': '..self.startQuery,T.input,T.text,w-4)
    local cols,rowH,_,size=State.startLayout(self,w,h); local col=math.floor((w-4)/cols); local list,pages=self.frameStart,self.framePages
    for i,a in ipairs(list) do local bx=x+2+((i-1)%cols)*col; local by=yy+3+math.floor((i-1)/cols)*rowH
     local ix=bx+math.floor((col-size)/2); Icons.draw(r,a.icon,ix,by,size)
     local label=U.cut(self:tr(a.title),col-1); r:write(bx+math.floor((col-U.len(label))/2),by+size/2,label,T.window,T.text,col-1)
    end
    W.button(r,x+2,yy+h-3,8,'< Prev'); W.button(r,x+11,yy+h-3,8,'Next >'); r:write(x+20,yy+h-3,(self.startPage+1)..'/'..pages,T.window,T.muted,w-22)
    W.button(r,x+2,yy+h-2,math.min(17,w-4),self:tr('Power / Exit'))
  end
  if self.menu then local x,yy=self.menu.x,self.menu.y; self:drawShadow(r,x,yy,22,7); r:fill(x,yy,22,7,T.title,T.text); r:write(x+1,yy,'Desktop',T.title,T.accent); r:write(x+1,yy+1,'Refresh icons',T.title,T.text); r:write(x+1,yy+2,'Settings',T.title,T.text); r:write(x+1,yy+3,'New note',T.title,T.text); r:write(x+1,yy+4,'Desktop folder',T.title,T.text); r:write(x+1,yy+5,'Task manager',T.title,T.text); r:write(x+1,yy+6,'All applications',T.title,T.text) end
  Popup.draw(self,r,y)
  if self.notice then local nw=math.min(self.w-2,math.max(20,U.len(self.notice.text)+4)); local nx=self.w-nw; r:fill(nx,self.h-4,nw,3,T.title,T.text); r:write(nx+1,self.h-3,self.notice.text,T.title,T.text,nw-2) end
  if y>=self.h-1 then
    r:fill(1,y,self.w,1,y==self.h-1 and T.taskEdge or T.task,T.text)
    for _,v in ipairs(self.frameBar) do local selected=(v.kind=='start' and self.start) or (v.win and self.active==v.win); local bg=selected and T.accentDark or T.task
     r:fill(v.x,y,5,1,bg,T.text); Icons.draw(r,v.icon,v.x,self.h-1,4)
     if v.win and y==self.h then r:fill(v.x+4,y,1,1,selected and T.accent or T.muted,T.text) end
    end
    r:write(self.w-9,self.h,self.clockText,T.task,T.text,10)
    r:write(self.w-9,self.h-1,self.dateText or 'No date',T.taskEdge,T.muted,10)
  end
end
function D:launchPinned(id) for i=#self.windows,1,-1 do local w=self.windows[i]; if w.appId==id then if self.active==w and not w.minimized then self:minimize(w) else self:focus(w) end; return end end; self:open(id) end
function D:pointer(name,x,y,button,player)
  x,y=math.floor(x),math.floor(y)
  if Popup.pointer(self,name,x,y,button) then return end
  if name=='drop' then if self.capture and self.capture.player==player then local c=self.capture; self.capture=nil; if c.icon and c.moved then self.lastIcon=nil; State.iconDamage(self,c.icon); if not State.saveIcon(self,c.icon) then c.icon.x,c.icon.y=c.ox,c.oy end; State.iconDamage(self,c.icon) elseif c.win and c.mode=='content' and not c.win.closed then local w=c.win; self:call(w,'pointer',name,x-w.x-1,y-w.y-1,button,w.w-2,w.h-2); if not (w.app and w.app.managedDamage) then self:windowDamage(w) end elseif c.win and c.mode=='move' and c.moved then if x<=1 then self:snap(c.win,'left') elseif x>=self.w then self:snap(c.win,'right') end end end; return end
  if name=='drag' then local c=self.capture; if c and c.player==player then
    if c.icon then local v=c.icon; State.iconDamage(self,v); v.x=U.clamp(x-c.dx,1,self.w-self.iconW+1); v.y=U.clamp(y-c.dy,1,self.h-1-self.iconH); c.moved=true; State.iconDamage(self,v)
    else local w=c.win; if w and not w.closed and c.mode=='content' then self:call(w,'pointer',name,x-w.x-1,y-w.y-1,button,w.w-2,w.h-2); if not (w.app and w.app.managedDamage) then self:windowDamage(w) end elseif w and not w.closed and not w.restore then if c.mode=='move' then c.moved=true; self.lastTitle=nil; self:move(w,x-c.dx,y-c.dy) else self:move(w,w.x,w.y,c.ww+x-c.sx,c.hh+y-c.sy) end end end
    end; return end
  if name=='touch' then self.capture=nil end
  if y>=self.h-1 and name=='touch' then
    self:setMenu(false); if x>=self.w-10 then self:setStart(false); if button==1 then self:open('calendar') else self:launchPinned('datetime') end; return end; for _,v in ipairs(self:barItems()) do if x>=v.x and x<v.x+5 then
      if v.kind=='start' then self:setStart(not self.start) else self:setStart(false); if v.win then if self.active==v.win then self:minimize(v.win) else self:focus(v.win) end else self:launchPinned(v.id) end end; return end end; self:setStart(false); return
  end
  if self.start and name=='touch' then local a,b,w,h=self:startRect(); if hit(x,y,a,b,w,h) then
    local cols,rowH=State.startLayout(self,w,h); local col=math.floor((w-4)/cols); local list,pages=State.startPage(self,h)
    if y==b+h-2 and x>=a+2 and x<a+2+math.min(17,w-4) then if self.jobs>0 then self:notify('File operation running'); return end; for _,win in ipairs(self.windows) do if win.app and win.app.dirty then self:focus(win); self:setStart(false); self:notify('Save or close unsaved documents before exit'); return end end; self.running=false; return end
    if y==b+h-3 then if x<a+10 then self.startPage=math.max(0,self.startPage-1) elseif x<a+19 then self.startPage=math.min(pages-1,self.startPage+1) end; self:damage(a,b,w,h); return end
    for i,app in ipairs(list) do local bx=a+2+((i-1)%cols)*col; local by=b+3+math.floor((i-1)/cols)*rowH; if hit(x,y,bx,by,col,rowH) then self:open(app.id); return end end; return
  else self:setStart(false) end end
  if self.menu and name=='touch' then local m=self.menu; self:setMenu(false); if hit(x,y,m.x,m.y,22,7) then if y==m.y+1 then self:refreshIcons() elseif y==m.y+2 then self:open('settings') elseif y==m.y+3 then self:open('notes') elseif y==m.y+4 then self:open('files',{path='/WindDeskData/Desktop'}) elseif y==m.y+5 then self:open('monitor') elseif y==m.y+6 then self:open('apps') end; return end end
  for i=#self.windows,1,-1 do local w=self.windows[i]; if not w.minimized and hit(x,y,w.x,w.y,w.w,w.h) then
    if name=='touch' then self:focus(w)
      if y==w.y and button==0 then
        if x>=w.x+w.w-4 then self:close(w) elseif x>=w.x+w.w-7 then self:maximize(w) elseif x>=w.x+w.w-10 then self:minimize(w)
        else local now=self.hw.clock(); if self.lastTitle==w and now-(self.lastTitleTime or -10)<0.4 then self.lastTitle=nil; self:maximize(w) else self.lastTitle,self.lastTitleTime=w,now; if not w.restore then self.capture={win=w,mode='move',dx=x-w.x,dy=y-w.y,player=player} end end end; return
      elseif y==w.y+w.h-1 and x>=w.x+w.w-3 and button==0 and not w.restore then self.capture={win=w,mode='resize',sx=x,sy=y,ww=w.w,hh=w.h,player=player}; return end
    end
    if hit(x,y,w.x+1,w.y+1,w.w-2,w.h-2) then if name=='touch' and button==0 then self.capture={win=w,mode='content',player=player} end; self:call(w,'pointer',name,x-w.x-1,y-w.y-1,button,w.w-2,w.h-2); if not (w.app and w.app.managedDamage) then self:windowDamage(w) end end; return
  end end
  if name=='touch' and y==self.h-2 and self.iconPages>1 and x>=self.w-18 then self.iconPage=self.iconPage%self.iconPages+1; self:refreshIcons(); return end
  if name=='touch' then self:focus(nil); local v=State.iconAt(self,x,y); if self.selectedIcon then State.iconDamage(self,self.selectedIcon) end; self.selectedIcon=v
    if v then State.iconDamage(self,v); if button==0 then local now=self.hw.clock(); if self.lastIcon==v and now-(self.lastIconTime or -10)<0.45 then self.lastIcon=nil; State.openIcon(self,v); return end; self.lastIcon,self.lastIconTime=v,now; self.capture={icon=v,dx=x-v.x,dy=y-v.y,ox=v.x,oy=v.y,player=player} elseif button==1 then self:iconMenu(v,x,y) end
    elseif button==1 then self:desktopMenu(x,y) end
  end
end
function D:event(name,address,a,b,c,d)
  if name=='touch' or name=='drag' or name=='drop' or name=='scroll' then if self.hw.screen and address~=self.hw.screen then return end; if type(a)=='number' and type(b)=='number' then self:pointer(name,a,b,c,d) end
  elseif name=='key_down' then
    if self.hw.keyboard and not self.hw.keyboard(address) then return end
    if Popup.key(self,b) then return end
    if self.start and b~=219 and b~=220 then
      if b==1 then self:setStart(false) elseif b==14 then self.startQuery=U.cut(self.startQuery,U.len(self.startQuery)-1); self.startPage=0 elseif b==28 then local list=State.startList(self); if list[1] then self:open(list[1].id) end else local c=U.encode(a); if c and #self.startQuery<48 then self.startQuery=self.startQuery..c; self.startPage=0 end end; self:all()
    elseif b==1 and self.menu then self:setMenu(false) elseif b==219 or b==220 then self:setStart(not self.start) elseif b==87 and self.active then self:snap(self.active,self.active.x>self.w/2 and 'left' or 'right') elseif b==88 then local target=self.windows[1]; if target then self:focus(target) end elseif self.active then local w=self.active; self:call(w,'key',a,b,c); if not (w.app and w.app.managedDamage) then self:windowDamage(w) end end
  elseif name=='clipboard' then if self.start and type(a)=='string' and (not self.hw.keyboard or self.hw.keyboard(address)) then self.startQuery=(self.startQuery..a:gsub('[%c]',' ')):sub(1,48); self.startPage=0; self:all() elseif self.active and (not self.hw.keyboard or self.hw.keyboard(address)) then local w=self.active; self:call(w,'paste',a); if not (w.app and w.app.managedDamage) then self:windowDamage(w) end end end
end
function D:context(x,y,items) Popup.open(self,x,y,items) end
function D:desktopMenu(x,y)
 self:context(x,y,{
  {'Refresh',function() self:refreshIcons() end,'apps'},
  {'Sort / reset positions',function() if self:commit(function(r) r:delete('HKCU/Software/WindDesk/Desktop/Icons'); return r:ensure('HKCU/Software/WindDesk/Desktop/Icons') end) then self:refreshIcons() end end,'folder'},
  {'New text document',function() self:open('notes') end,'note'},
  {'Open desktop folder',function() self:open('files',{path='/WindDeskData/Desktop'}) end,'folder'},
  {'Application catalog',function() self:open('apps') end,'apps'},
  {'Personalize',function() self:open('settings') end,'settings'},
  {'Task manager',function() self:open('monitor') end,'monitor'}})
end
function D:iconMenu(v,x,y)
 local list={{'Open',function() State.openIcon(self,v) end,v.icon}, {'Create shortcut',function() local ok,e=require('core.shortcut').create(self.hw.fs,v.title,v.path and 'path' or 'app',v.path or v.id); if ok then self:refreshIcons() else self:notify(e) end end,'shortcut'}}
 if v.path then list[#list+1]={'Properties',function() self:open('properties',{path=v.path}) end,'properties'}; list[#list+1]={'Manage in Explorer',function() self:open('files',{path='/WindDeskData/Desktop'}) end,'folder'} end
 self:context(x,y,list)
end
function D:openPath(p) return State.openPath(self,p) end
function D:commit(fn) return State.commit(self,fn) end
function D:refreshIcons() return State.icons(self) end
function D:frame()
  if next(self.render.left)==nil then self.render.runs,self.render.cells,self.render.composed,self.render.gpuCalls=0,0,0,0; return false end
  self.render.finePixels=self.finePixels; self.frameBar=self:barItems(); if self.start then local _,_,_,h=self:startRect(); self.frameStart,self.framePages=State.startPage(self,h) end
  local changed=self.render:present(function(r,y) self:draw(r,y) end); self.frameBar,self.frameStart=nil,nil; return changed
end
function D:run()
  local ok,e=pcall(function() while self.running do self.scheduler:tick(); self.animator:tick(); self:frame(); local ev={self.hw.pull(self.animator:timeout(self.scheduler:timeout(1)))}; if ev[1] then self:event(unpack(ev)) end end end)
  if self.realtime then self.realtime:shutdown() end; if not ok then error(e,0) end
end
return D
