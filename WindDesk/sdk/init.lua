local T=require('core.theme'); local U=require('core.text'); local I=require('core.icons'); local A=require('core.animation'); local Micro=require('core.micro')
local G={version='1.0'}; local Node={}; Node.__index=Node; local App={}; App.__index=App
local floor,max,min=math.floor,math.max,math.min
local function rect(x,y,w,h) return {x=x,y=y,w=max(0,w),h=max(0,h)} end
local function intersect(a,b) local x,y=max(a.x,b.x),max(a.y,b.y); return rect(x,y,min(a.x+a.w,b.x+b.w)-x,min(a.y+a.h,b.y+b.h)-y) end
local function inside(a,x,y) return a and a.w>0 and a.h>0 and x>=a.x and y>=a.y and x<a.x+a.w and y<a.y+a.h end
local function int(v,d) return floor(tonumber(v) or d) end
local function attach(n,app) n.app=app; if n.children then for _,c in ipairs(n.children) do attach(c,app) end end end
function Node:invalidate() local a=self.app; local c=self.clip; if a and c and not a.win.closed and not a.win.minimized then a.os:damage(a.win.x+c.x,a.win.y+c.y,c.w,c.h) end; return self end
function Node:setText(s) self.text=tostring(s or ''); if self.kind=='textbox' then self.text=U.cut(self.text,self.limit or 128); self.cursor=U.clamp(self.cursor or U.len(self.text),0,U.len(self.text)) end; return self:invalidate() end
function Node:setBounds(x,y,w,h) self.x,self.y,self.w,self.h=int(x,1),int(y,1),max(0,int(w,0)),max(0,int(h,0)); if self.app then self.app.layoutDirty=true; self.app:invalidate() end; return self end
function Node:setVisible(v) self.visible=not not v; if self.app then if not self.visible then self.app:forget(self) end; self.app.layoutDirty=true; self.app:invalidate() end; return self end
function Node:setEnabled(v) self.enabled=not not v; if not self.enabled and self.app then self.app:forget(self) end; return self:invalidate() end
function Node:addChild(n)
 assert(self.children and type(n)=='table' and not n.parent and n~=self and n~=self.app,'Invalid child'); local p=self; while p do assert(p~=n,'GUI cycle'); p=p.parent end
 assert(#self.children<256,'Child limit'); self.children[#self.children+1]=n; n.parent=self; attach(n,self.app); if self.app then self.app.layoutDirty=true; self.app:invalidate() end; return n
end
function Node:remove(n)
 if not self.children then return end
 for i,c in ipairs(self.children) do if c==n then
  local app=self.app; if app then app:forget(n); app.layoutDirty=true; app:invalidate() end
  table.remove(self.children,i); n.parent=nil; attach(n,nil); return n
 end end
end
function Node:clear() if self.children then for i=#self.children,1,-1 do self:remove(self.children[i]) end end end
function Node:setValue(v,silent)
 if self.kind=='switch' or self.kind=='checkbox' then v=not not v elseif self.kind=='slider' or self.kind=='progress' then v=U.clamp(tonumber(v) or 0,self.min or 0,self.max or 1) end
 local old=self.value; if old==v then return self end; self.value=v
 if not silent and self.onChange and self.onChange(self,v,old)==false then self.value=old; self:invalidate(); return self end
 if self.kind=='switch' then local to=self.value and 1 or 0; local a=self.app
  if a then a.os.animator:play(self,a.win,self.phase or (old and 1 or 0),to,.24,function(p) self.phase=p; self:invalidate() end) else self.phase=to end
 end
 return self:invalidate()
end
function Node:scrollTo(v) self.offset=U.clamp(int(v,0),0,max(0,(self.contentHeight or 0)-self.h)); if self.app then self.app.layoutDirty=true; self:invalidate() end; return self end
local function create(kind,x,y,w,h,opts)
 local n=setmetatable({kind=kind,x=int(x,1),y=int(y,1),w=max(0,int(w,12)),h=max(0,int(h,1)),visible=true,enabled=true,text=''},Node)
 if type(opts)=='string' then n.text=opts elseif type(opts)=='table' then for k,v in pairs(opts) do if k~='parent' and k~='app' and k~='children' and k~='kind' then n[k]=v end end end
 if kind=='container' or kind=='scrollview' or kind=='card' then n.children={} end
 if kind=='switch' or kind=='checkbox' then n.value=n.value==true; n.phase=n.value and 1 or 0 end
 if kind=='slider' or kind=='progress' then n.min=tonumber(n.min) or 0; n.max=max(n.min,tonumber(n.max) or 1); n.value=U.clamp(tonumber(n.value) or n.min,n.min,n.max) end
 if kind=='textbox' then n.text=U.cut(n.text,n.limit or 128); n.cursor=U.len(n.text) end
 if kind=='listview' then n.offset=0; n.selected=0 end
 return n
end
for _,kind in ipairs({'container','card','scrollview','label','button','switch','checkbox','slider','progress','textbox','icon','listview','canvas','dropdown'}) do G[kind]={create=function(x,y,w,h,opts) return create(kind,x,y,w,h,opts) end} end
local function layout(n,x,y,clip,depth)
 assert(depth<=24,'GUI depth limit'); local b=rect(x+n.x-1,y+n.y-1,n.w,n.h); n.bounds=b; n.clip=intersect(b,clip)
 if not n.visible then n.clip.w=0 end
 if n.children then local offset=n.kind=='scrollview' and (n.offset or 0) or 0; for _,c in ipairs(n.children) do layout(c,b.x,b.y-offset,n.clip,depth+1) end end
end
function App:invalidate() if not self.win.minimized and not self.win.closed then self.os:damage(self.win.x+1,self.win.y+1,self.win.w-2,self.win.h-2) end end
function App:prepare()
 local w,h=self.win.w-2,self.win.h-2
 if self.width~=w or self.height~=h then self.width,self.height=w,h; self.root.w,self.root.h=w,h; self.layoutDirty=true; if self.onLayout then self.onLayout(self,w,h) end end
 if self.layoutDirty then layout(self.root,1,1,rect(1,1,w,h),1); self.layoutDirty=false end
end
function App:resize() self:prepare() end
function App:forget(n)
 local function desc(v) while v do if v==n then return true end; v=v.parent end end
 if desc(self.focused) then self.focused=nil end; if desc(self.captured) then self.captured=nil end
 local function cancel(v) self.os.animator:cancel(v); v.press=nil; if v.kind=="switch" then v.phase=v.value and 1 or 0 end; if v.children then for _,c in ipairs(v.children) do cancel(c) end end end; cancel(n)
end
function App:focus(n) if self.focused~=n then local old=self.focused; self.focused=n; if old then old:invalidate() end; if n then n:invalidate() end end end
function App:blur() self.captured=nil end
function App:close() if self.onClose and self:onClose()==false then return false end; self.os.animator:cancelOwner(self.win); return true end
local interactive={button=true,switch=true,checkbox=true,slider=true,textbox=true,listview=true,canvas=true,dropdown=true}
local function drawNode(n,r,ox,oy,y,app)
 local c,b=n.clip,n.bounds; if not c or c.w<=0 or c.h<=0 or y<oy+c.y-1 or y>=oy+c.y+c.h-1 then return end
 local l,rr=r.clipL,r.clipR; r.clipL=max(l,ox+c.x-1); r.clipR=min(rr,ox+c.x+c.w-2); if r.clipL>r.clipR then r.clipL,r.clipR=l,rr; return end
 local x,yy,w,h=ox+b.x-1,oy+b.y-1,b.w,b.h; local k=n.kind; local fg=n.enabled and (n.fg or T.text) or T.muted; local focused=app.focused==n; local bg=n.bg
 if k=='container' or k=='scrollview' or k=='card' then
  if bg or k=='card' then r:fill(x,yy,w,h,bg or T.card,fg) end
  if k=='card' then
   if h>=3 then
    r:fill(x,yy,w,1,T.window,T.card,'▄'); r:fill(x,yy+h-1,w,1,T.window,T.card,'▀')
    if app.os.finePixels and w>=2 then r:quadrant(x,yy,T.window,T.window,T.window,T.card); r:quadrant(x+w-1,yy,T.window,T.window,T.card,T.window); r:quadrant(x,yy+h-1,T.window,T.card,T.window,T.window); r:quadrant(x+w-1,yy+h-1,T.card,T.window,T.window,T.window) end
   else r:fill(x,yy,w,1,T.cardEdge,fg) end
  end
 elseif k=='label' then r:write(x,yy,n.text,bg,fg,w)
 elseif k=='button' or k=='dropdown' then
  bg=bg or (n.accent and T.accentDark or T.button); if n.selected then bg=T.accentDark end
  if n.press then bg=A.mix(bg,T.accent,n.press*.45) end
  r:fill(x,yy,w,h,bg,fg); if n.selected or focused then r:fill(x,yy,1,h,T.accent,fg) end
  if n.icon then I.drawSmall(r,n.icon,x+1,yy+floor((h-1)/2),n.selected) end
  local text=U.cut(n.text,w-(n.icon and 7 or 2)); local tx=n.icon and x+6 or n.align=='left' and x+1 or x+floor((w-U.len(text))/2)
  r:write(tx,yy+floor((h-1)/2),text,bg,fg,w-(tx-x)); if k=='dropdown' then r:write(x+w-2,yy+floor((h-1)/2),'v',bg,fg,1) end
 elseif k=='switch' then
  local p=n.phase or (n.value and 1 or 0); local track=A.mix(T.switchOff,T.accent,p); local width=min(w,7); local knob=U.clamp(floor(p*(width-2)+.5),0,max(0,width-2)); local row=yy+floor((h-1)/2)
  r:fill(x,row,width,1,track,fg); if app.os.finePixels then r:quadrant(x,row,T.window,track,T.window,track); r:quadrant(x+width-1,row,track,T.window,track,T.window) end
  r:write(x+knob,row,'●',track,0xFFFFFF,1); if w>width+1 then r:write(x+width+1,row,app.os:tr(n.value and 'On' or 'Off'),bg,fg,w-width-1) end
  if focused and h>1 then r:fill(x,yy+h-1,width,1,T.accent,fg) end
 elseif k=='checkbox' then r:write(x,yy,n.value and '[x] ' or '[ ] ',bg,n.value and T.accent or fg,w); r:write(x+4,yy,n.text,bg,fg,w-4)
 elseif k=='slider' or k=='progress' then
  local p=(n.value-n.min)/max(1e-9,n.max-n.min); local row=yy+floor((h-1)/2); r:fill(x,row,w,1,T.input,fg); r:fill(x,row,floor(p*w+.5),1,T.accent,fg); if k=='slider' then r:write(x+floor(p*max(0,w-1)+.5),row,'●',nil,0xFFFFFF,1) end
 elseif k=='textbox' then
  r:fill(x,yy,w,h,T.input,fg); local cap=max(1,w-2); local cells=U.cells(n.text); local start=max(1,(n.cursor or #cells)-cap+2); local txt=table.concat(cells,'',start,min(#cells,start+cap-1)); r:write(x+1,yy,txt~='' and txt or (n.placeholder or ''),T.input,txt~='' and fg or T.muted,cap)
  if focused then local cx=x+1+U.clamp((n.cursor or 0)-start+1,0,cap-1); r:write(cx,yy,cells[(n.cursor or 0)+1] or ' ',T.accentDark,T.text,1) end
  if h>1 then r:fill(x,yy+h-1,w,1,focused and T.accent or T.cardEdge,fg) end
 elseif k=='icon' then I.draw(r,n.icon or 'file',x,yy,n.size or 6)
 elseif k=='listview' then
  local idx=y-yy+1+(n.offset or 0); local count=n.count and n.count() or #(n.items or {}); if idx>=1 and idx<=count then local item=n.item and n.item(idx) or n.items[idx]; r:label(x,y,tostring(item),idx==n.selected and T.accentDark or T.window,fg,w) end
 elseif k=='canvas' then if n.onDraw then n.onDraw(n,r,x,yy,w,h,y) end end
 if n.children then for _,child in ipairs(n.children) do drawNode(child,r,ox,oy,y,app) end end
 if k=='scrollview' and (n.contentHeight or 0)>h then
  local thumb=max(1,floor(h*h/n.contentHeight)); local offset=floor((h-thumb)*(n.offset or 0)/max(1,n.contentHeight-h)+.5)
  r:fill(x+w-1,yy,1,h,T.input,T.muted); r:fill(x+w-1,yy+offset,1,thumb,T.cardEdge,T.accent)
 end
 r.clipL,r.clipR=l,rr
end
function App:draw(r,y,x,yy) self:prepare(); drawNode(self.root,r,x,yy,y,self) end
local function pick(n,x,y,scroll)
 if not n.visible or not n.enabled or not inside(n.clip,x,y) then return end
 if not scroll and n.kind=='scrollview' and (n.contentHeight or 0)>n.h and x==n.bounds.x+n.w-1 then return n end
 if n.children then for i=#n.children,1,-1 do local c=pick(n.children[i],x,y,scroll); if c then return c end end end
 if (scroll and (n.kind=='scrollview' or n.kind=='listview' or n.onScroll)) or (not scroll and (interactive[n.kind] or n.onClick)) then return n end
end
local function activate(n,app,x,y)
 if n.kind=='switch' or n.kind=='checkbox' then n:setValue(not n.value)
 elseif n.kind=='button' then app.os.animator:play(n,app.win,1,0,.18,function(p) n.press=p; n:invalidate() end); if n.onClick then n.onClick(n) end
 elseif n.kind=='dropdown' then local items={}; for i,v in ipairs(n.items or {}) do local idx=i; items[#items+1]={tostring(v),function() if n.app then n:setValue(idx); if n.value==idx then n.text=tostring(v) end; n:invalidate() end end} end; if #items>0 then app.os:context(app.win.x+n.bounds.x,app.win.y+n.bounds.y+n.h,items) end
 elseif n.onClick then n.onClick(n,x,y) end
end
function App:pointer(name,x,y,b)
 self:prepare(); x,y=x+1,y+1
 if name=='scroll' then local n=pick(self.root,x,y,true); if n then if n.kind=='scrollview' then n:scrollTo((n.offset or 0)-b*3) elseif n.kind=='listview' then local count=n.count and n.count() or #(n.items or {}); n.offset=U.clamp(n.offset-b,0,max(0,count-n.h)); n:invalidate() elseif n.onScroll then n.onScroll(n,b) end end; return end
 if name=='touch' then local n=pick(self.root,x,y,false); self.captured=nil; self:focus(n); if not n or b~=0 then return end; self.captured=n
  if n.kind=='scrollview' then n:scrollTo((n.contentHeight-n.h)*U.clamp((y-n.bounds.y)/max(1,n.h-1),0,1))
  elseif n.kind=='slider' then n:setValue(n.min+(n.max-n.min)*U.clamp((x-n.bounds.x)/max(1,n.w-1),0,1))
  elseif n.kind=='listview' then local idx=y-n.bounds.y+1+n.offset; local count=n.count and n.count() or #(n.items or {}); if idx<=count then n.selected=idx; n:invalidate(); if n.onSelect then n.onSelect(n,idx) end end
  elseif n.kind=='textbox' then n.cursor=U.len(n.text); n:invalidate()
  elseif n.kind=='canvas' then if n.onPointer then n.onPointer(n,name,x-n.bounds.x+1,y-n.bounds.y+1,b) end
  else activate(n,self,x,y) end
 elseif name=='drag' or name=='drop' then local n=self.captured; if name=='drop' then self.captured=nil end; if not n or n.app~=self or not n.enabled then return end
  if n.kind=='scrollview' then n:scrollTo((n.contentHeight-n.h)*U.clamp((y-n.bounds.y)/max(1,n.h-1),0,1)) elseif n.kind=='slider' then n:setValue(n.min+(n.max-n.min)*U.clamp((x-n.bounds.x)/max(1,n.w-1),0,1)) elseif n.kind=='canvas' and n.onPointer then n.onPointer(n,name,x-n.bounds.x+1,y-n.bounds.y+1,b) end
 end
end
local function edit(n,s,back,delete)
 local cells=U.cells(n.text); local pos=U.clamp(n.cursor or #cells,0,#cells)
 if back and pos>0 then table.remove(cells,pos); pos=pos-1 elseif delete then table.remove(cells,pos+1) elseif s then local add=U.cells(s); for i=1,min(#add,(n.limit or 128)-#cells) do table.insert(cells,pos+1,add[i]); pos=pos+1 end end
 n.text=table.concat(cells); n.cursor=pos; n:invalidate(); if n.onEdit then n.onEdit(n,n.text) end
end
function App:key(ch,k)
 self:prepare(); if self.onKey and self.onKey(self,ch,k) then return end
 if k==15 then local list={}; local function walk(n) if n.visible and n.enabled and n.clip.w>0 and n.clip.h>0 then if interactive[n.kind] then list[#list+1]=n end; for _,c in ipairs(n.children or {}) do walk(c) end end end; walk(self.root); local idx=0; for i,n in ipairs(list) do if n==self.focused then idx=i end end; if #list>0 then self:focus(list[idx%#list+1]) end; return end
 local n=self.focused; if not n or not n.enabled or not n.visible or n.app~=self or n.clip.w<=0 or n.clip.h<=0 then return end
 if n.kind=='textbox' then if k==14 then edit(n,nil,true) elseif k==211 then edit(n,nil,false,true) elseif k==203 then n.cursor=max(0,n.cursor-1); n:invalidate() elseif k==205 then n.cursor=min(U.len(n.text),n.cursor+1); n:invalidate() elseif k==28 then if n.onSubmit then n.onSubmit(n,n.text) end else local s=U.encode(ch); if s then edit(n,s) end end
 elseif n.kind=='slider' and (k==203 or k==205) then n:setValue(n.value+(k==203 and -1 or 1)*(n.step or (n.max-n.min)/10))
 elseif k==28 or k==57 then if n.kind=='listview' and n.selected>0 and n.onSelect then n.onSelect(n,n.selected) else activate(n,self,0,0) end end
end
function App:paste(s) local n=self.focused; if n and n.enabled and n.visible and n.kind=='textbox' and type(s)=='string' then edit(n,(s:sub(1,1024):gsub('[%c]',' '))) end end
G.window={}
function G.window.attach(os,w) local app=setmetatable({os=os,win=w,managedDamage=true,layoutDirty=true},App); app.root=create('container',1,1,w.w-2,w.h-2); attach(app.root,app); return app end
function App:addChild(n) return self.root:addChild(n) end
function App:task(fn,opts) return self.os.scheduler:spawn(self.win,fn,opts) end
function G.register(os,def) assert(type(def.id)=='string' and type(def.create)=='function' and not os:findApp(def.id),'Invalid or duplicate app'); os.apps[#os.apps+1]=def; return def end
function G.window.create(os,opts,build) assert(type(build)=='function','Window builder required'); local id=opts.id or ('sdk_'..tostring(os.nextId+1)); local def={id=id,title=opts.title or id,icon=opts.icon or 'apps',w=opts.width or 60,h=opts.height or 20,minw=opts.minWidth or 28,minh=opts.minHeight or 10,create=function(o,w,arg) local a=G.window.attach(o,w); build(a,arg); a:prepare(); return a end}; G.register(os,def); local w=os:open(id); for i,v in ipairs(os.apps) do if v==def then table.remove(os.apps,i); break end end; return w and w.app,w end
G.theme=T; G.micro=Micro; G.surface=require('sdk.surface'); require('sdk.extra')(G)
return G
