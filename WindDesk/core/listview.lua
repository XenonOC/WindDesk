local T=require('core.theme'); local W=require('core.widgets'); local U=require('core.text')
local I=require('core.icons'); local M={}
function M.new(os,win,opts)
  local a={rows={},selected=1,offset=0,status='',input=nil,actions=opts.actions or {},header=opts.header or '',title=opts.title or '',top=opts.top or 2}
  function a:refresh() self.rows=opts.rows(self) or {}; self:ensure() end
  function a:ensure() local n=math.max(1,win.h-2-self.top-3); self.selected=U.clamp(self.selected,1,math.max(1,#self.rows)); self.offset=U.clamp(self.offset,0,math.max(0,#self.rows-n)); if self.selected<=self.offset then self.offset=self.selected-1 elseif self.selected>self.offset+n then self.offset=self.selected-n end end
  function a:resize() self:ensure() end
  function a:current() return self.rows[self.selected] end
  function a:message(ok,e) self.status=ok and 'Done' or tostring(e or 'Operation failed'); self:refresh() end
  function a:prompt(label,initial,fn) self.input={label=label,value=initial or '',fn=fn} end
  function a:submit() local i=self.input; if not i then return end; self.input=nil; i.fn(i.value); self:refresh() end
  function a:activate(i) local action=self.actions[i]; if action then action[2](self,self:current()); self:ensure() end end
  function a:key(char,key)
    if self.input then if key==1 then self.input=nil elseif key==28 then self:submit() elseif key==14 then self.input.value=U.cut(self.input.value,U.len(self.input.value)-1) else local c=U.encode(char); if c and #self.input.value<512 then self.input.value=self.input.value..c end end; return end
    if key==200 then self.selected=self.selected-1; self:ensure() elseif key==208 then self.selected=self.selected+1; self:ensure() elseif key==28 then self:activate(1) elseif key>=59 and key<=66 then self:activate(key-58) elseif opts.key then opts.key(self,char,key) end
  end
  function a:paste(s) if self.input and type(s)=='string' then self.input.value=(self.input.value..s:gsub('[%c]',' ')):sub(1,512) end end
  function a:pointer(n,x,y,b,ww,hh)
    if self.input then return end
    if n=='scroll' then self.selected=U.clamp(self.selected-b,1,math.max(1,#self.rows)); self:ensure()
    elseif n=='touch' then if y>=self.top and y<hh-3 then local i=self.offset+y-self.top+1; if self.rows[i] then if self.selected==i and b==0 then self:activate(1) else self.selected=i end end
      elseif y==hh-2 or y==hh-3 then local line=y==hh-3 and 0 or 1; local width=math.max(1,math.floor(ww/4)); local i=line*4+math.floor(x/width)+1; if x<width*4 then self:activate(i) end end end
  end
  function a:draw(r,y,x,yy,ww,hh)
    r:write(x+1,yy,self.title,T.window,T.accent,ww-2); r:label(x,yy+1,self.header,T.title,T.text,ww)
    if y>=yy+self.top and y<yy+hh-3 then local i=self.offset+y-yy-self.top+1; local row=self.rows[i]; if row then local bg=i==self.selected and T.accentDark or (i%2==0 and T.inactive or T.window); r:fill(x,y,ww,1,bg,T.text); if row.icon then I.drawSmall(r,row.icon,x,y,false); r:write(x+5,y,row.label or tostring(row),bg,T.text,ww-6) else r:write(x+1,y,row.label or tostring(row),bg,T.text,ww-2) end end end
    local n=math.max(1,hh-self.top-3); if #self.rows>n then local thumb=math.max(1,math.floor(n*n/#self.rows)); local pos=math.floor((n-thumb)*self.offset/math.max(1,#self.rows-n)); r:fill(x+ww-1,yy+self.top,1,n,T.input,T.input); r:fill(x+ww-1,yy+self.top+pos,1,thumb,T.muted,T.muted) end
    local width=math.max(1,math.floor(ww/4)); for i,action in ipairs(self.actions) do if i<=8 then W.button(r,x+((i-1)%4)*width,yy+hh-3+math.floor((i-1)/4),width-1,action[1]) end end
    r:write(x+1,yy+hh-1,self.status,T.window,T.muted,ww-2)
    if self.input then local mid=yy+math.floor(hh/2); r:fill(x+1,mid-1,ww-2,4,T.title,T.text); r:write(x+2,mid-1,self.input.label,T.title,T.accent,ww-4); r:label(x+2,mid,self.input.value:sub(-math.max(1,ww-4)),T.input,T.text,ww-4); r:write(x+2,mid+1,'Enter: OK / Esc: cancel',T.title,T.text,ww-4) end
  end
  a:refresh(); return a
end
return M
