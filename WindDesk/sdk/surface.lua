local Micro=require('core.micro'); local S={}; S.__index=S
function S.new(w,h,mode,bg,fg)
 assert(type(w)=='number' and type(h)=='number' and w==math.floor(w) and h==math.floor(h) and w>=1 and h>=1 and w*h<=8000,'Invalid surface dimensions')
 return setmetatable({w=w,h=h,mode=mode=='quad' and 'quad' or 'braille',bg=bg or 0,fg=fg or 0xFFFFFF,cells={}},S)
end
function S:clear() self.cells={} end
function S:setPixel(x,y,on)
 local sy=self.mode=='quad' and 2 or 4
 if x~=math.floor(x) or y~=math.floor(y) or x<1 or y<1 or x>self.w*2 or y>self.h*sy then return false end
 local cx,cy=math.floor((x-1)/2),math.floor((y-1)/sy); local i=cy*self.w+cx+1; local mask=self.cells[i] or 0
 local lx,ly=(x-1)%2+1,(y-1)%sy+1; local new
 if self.mode=='quad' then local b=2^((ly-1)*2+lx-1); local old=math.floor(mask/b)%2==1; new=old==not not on and mask or mask+(on and b or -b) else new=Micro.dot(mask,lx,ly,not not on) end
 self.cells[i]=new~=0 and new or nil; return true
end
function S:draw(r,x,y)
 local row=r.row-y; if row<0 or row>=self.h then return end
 for i=math.max(0,r.clipL-x),math.min(self.w-1,r.clipR-x) do local mask=self.cells[row*self.w+i+1] or 0
  if self.mode=='quad' then local function c(b) return math.floor(mask/b)%2==1 and self.fg or self.bg end; r:quadrant(x+i,r.row,c(1),c(2),c(4),c(8)) else r:braille(x+i,r.row,mask,self.bg,self.fg) end
 end
end
function S:line(x1,y1,x2,y2,on)
 local sy=self.mode=='quad' and 2 or 4
 local function cl(v,m) return math.max(1,math.min(m,math.floor(v))) end
 x1,x2=cl(x1,self.w*2),cl(x2,self.w*2); y1,y2=cl(y1,self.h*sy),cl(y2,self.h*sy)
 local dx,dy=math.abs(x2-x1),-math.abs(y2-y1); local sx,sy2=x1<x2 and 1 or -1,y1<y2 and 1 or -1; local err=dx+dy
 while true do self:setPixel(x1,y1,on~=false); if x1==x2 and y1==y2 then break end; local e=2*err; if e>=dy then err=err+dy;x1=x1+sx end; if e<=dx then err=err+dx;y1=y1+sy2 end end
end
function S:rectangle(x,y,w,h,on,filled)
 if w<=0 or h<=0 then return end
 if filled then local bottom=math.min(self.h*(self.mode=='quad' and 2 or 4),y+h-1); for j=math.max(1,y),bottom do self:line(x,j,x+w-1,j,on) end else self:line(x,y,x+w-1,y,on); self:line(x,y+h-1,x+w-1,y+h-1,on); self:line(x,y,x,y+h-1,on); self:line(x+w-1,y,x+w-1,y+h-1,on) end
end
function S:circle(cx,cy,r,on)
 r=math.max(0,math.min(640,math.floor(r))); local x,y,e=r,0,1-r
 while x>=y do for _,p in ipairs({{x,y},{y,x},{-x,y},{-y,x},{x,-y},{y,-x},{-x,-y},{-y,-x}}) do self:setPixel(cx+p[1],cy+p[2],on~=false) end; y=y+1; if e<0 then e=e+2*y+1 else x=x-1;e=e+2*(y-x)+1 end end
end
return S
