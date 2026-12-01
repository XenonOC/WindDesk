local text=require('core.text')
local R={}; R.__index=R
local BASE=16777216
local G=require("core.graphics")
local Micro=require("core.micro")
function R.new(hw,w,h)
  local self=setmetatable({hw=hw,w=w,h=h,frontColor={},frontChar={},left={},right={},spans={},color={},char={},runs=0,frames=0,cells=0,shadeCache=G.cache(256),gpuCalls=0,totalGPUCalls=0},R)
  self:invalidate(1,1,w,h); return self
end
function R:invalidate(x,y,w,h)
  if w<=0 or h<=0 then return end
  local a,b=math.max(1,x),math.min(self.w,x+w-1)
  if self.wideText then a,b=1,self.w end
  if a>b then return end
  for j=math.max(1,y),math.min(self.h,y+h-1) do
    self.left[j]=math.min(self.left[j] or a,a); self.right[j]=math.max(self.right[j] or b,b)
    local list=self.spans[j] or {}; self.spans[j]=list
    local i=1; local lo,hi=a,b
    while i<=#list and list[i+1]<lo-1 do i=i+2 end
    while i<=#list and list[i]<=hi+1 do
      lo=math.min(lo,list[i]); hi=math.max(hi,list[i+1]); table.remove(list,i); table.remove(list,i)
    end
    table.insert(list,i,hi); table.insert(list,i,lo)
    if #list>16 then self.spans[j]={self.left[j],self.right[j]} end
  end
end
function R:reset(w,h)
  self.w,self.h=w,h; self.frontColor,self.frontChar,self.left,self.right={},{},{},{}
  self.spans={}; self.lastBG,self.lastFG=nil,nil; self:invalidate(1,1,w,h)
end
function R:clip(x,w)
  self.clipL=math.max(self.a,x); self.clipR=math.min(self.b,x+w-1)
end
function R:unclip() self.clipL,self.clipR=self.a,self.b end
function R:fill(x,y,w,h,bg,fg,ch)
  if self.row<y or self.row>=y+h or w<=0 then return end
  local a,b=math.max(self.clipL,x),math.min(self.clipR,x+w-1)
  local color=bg*BASE+(fg or bg); ch=ch or ' '
  for i=a,b do self.color[i],self.char[i]=color,ch end
end
function R:write(x,y,s,bg,fg,maxw)
  if self.row~=y then return end
  s=tostring(s or '')
  if not s:find('[%z\1-\31\128-\255]') then
   local a,b=math.max(1,self.clipL-x+1),math.min(#s,self.clipR-x+1,maxw or #s)
   if bg and fg then local c=bg*BASE+fg; for i=a,b do local j=x+i-1; self.color[j],self.char[j]=c,s:sub(i,i) end
   else for i=a,b do local j=x+i-1; local old=self.color[j] or 0; self.color[j]=(bg or math.floor(old/BASE))*BASE+(fg or old%BASE); self.char[j]=s:sub(i,i) end end
   return
  end
  local pos=x; local limit=math.min(self.clipR,x+(maxw or self.w)-1)
  for _,c in ipairs(text.cells(s)) do
   local width=self.wideText and text.width(c) or 1
   if pos>limit then break end
   if pos>=self.clipL and pos+width-1<=limit then local old=self.color[pos] or 0; local color=(bg or math.floor(old/BASE))*BASE+(fg or old%BASE); self.color[pos],self.char[pos]=color,c; if width==2 then self.color[pos+1],self.char[pos+1]=color,'' end end
   pos=pos+width
  end
end
function R:label(x,y,s,bg,fg,w)
  self:fill(x,y,w,1,bg,fg); self:write(x,y,s,bg,fg,w)
end
function R:pixel(x,top,bottom)
 if x<self.clipL or x>self.clipR then return end
 local old=self.color[x] or 0; local bg=math.floor(old/BASE); local fg=old%BASE
 local ch=self.char[x]; if ch=='▀' then top,bottom=top or fg,bottom or bg elseif ch=='▄' then top,bottom=top or bg,bottom or fg else top,bottom=top or bg,bottom or bg end
 if top==bottom then self.color[x],self.char[x]=top*BASE+top,' ' else self.color[x],self.char[x]=bottom*BASE+top,'▀' end
end
function R:quadrant(x,y,a,b,c,d)
 if self.row~=y or x<self.clipL or x>self.clipR then return end
 local bg,fg,ch=Micro.quad(a,b,c,d); if self.hw.charWidth and text.width(ch)~=1 then ch="▀"; bg=d; fg=a end; self.color[x],self.char[x]=bg*BASE+fg,ch
end
function R:quadOver(x,y,a,b,c,d)
 if self.row~=y or x<self.clipL or x>self.clipR then return end
 local old=self.color[x] or 0; local bg,fg=math.floor(old/BASE),old%BASE; local ch=self.char[x]; local mask=0
 if ch=='▀' then mask=3 elseif ch=='▄' then mask=12 else for i=2,16 do if Micro.glyph[i]==ch then mask=i-1; break end end end
 local function under(n) return math.floor(mask/n)%2==1 and fg or bg end
 self:quadrant(x,y,a or under(1),b or under(2),c or under(4),d or under(8))
end
function R:braille(x,y,mask,bg,fg)
 if self.row~=y or x<self.clipL or x>self.clipR then return end
 local ch=mask==0 and ' ' or Micro.braille(mask); if self.hw.charWidth and text.width(ch)~=1 then ch=mask==0 and ' ' or '·' end; self.color[x],self.char[x]=bg*BASE+fg,ch
end
local function dark(c,k)
 local r=math.floor(c/65536); local g=math.floor(c/256)%256; local b=c%256
 return math.floor(r*k/256)*65536+math.floor(g*k/256)*256+math.floor(b*k/256)
end
function R:shade(x,y,w,h,k)
 if self.row<y or self.row>=y+h then return end
 local a,b=math.max(x,self.clipL),math.min(x+w-1,self.clipR)
 local prev,result
 for i=a,b do local c=self.color[i] or 0; if c~=prev then local bg,fg=math.floor(c/BASE),c%BASE; result=self.shadeCache:get(bg*257+k,dark,bg,k)*BASE+self.shadeCache:get(fg*257+k,dark,fg,k);prev=c end; self.color[i]=result end
end
function R:present(draw)
 local changed=false; local hw=self.hw; local runs,cells,composed=0,0,0; local gpuCalls=0
 local dirty=self.spans; self.spans={}; self.left,self.right={},{}
 for y=1,self.h do
  local spans=dirty[y]
  if spans then for j=1,#spans,2 do
   local a,b=spans[j],spans[j+1]; self.row,self.a,self.b=y,a,b; self:unclip(); composed=composed+b-a+1
   for x=a,b do self.color[x],self.char[x]=0,' ' end
   draw(self,y)
   if self.wideText then
    for x=a,b do local c=self.char[x]; if c=='' then if x==a or text.width(self.char[x-1])~=2 then self.char[x]=' ' end
     elseif text.width(c)==2 and (x==b or self.char[x+1]~='' or self.color[x+1]~=self.color[x]) then self.char[x]=' ' end end
   end
   for x=a,b do if self.char[x]==' ' then local bg=math.floor(self.color[x]/BASE); self.color[x]=bg*BASE+bg end end
   local off=(y-1)*self.w; local x=a; local force=false
   if self.wideText then for i=a,b do if self.frontColor[off+i]~=self.color[i] or self.frontChar[off+i]~=self.char[i] then force=true; break end end end
   while x<=b do
    local color,c=self.color[x],self.char[x]; local k=off+x
    if not force and self.frontColor[k]==color and self.frontChar[k]==c then x=x+1 else
     local last=x
     while last<b and self.color[last+1]==color and (force or self.frontColor[off+last+1]~=color or self.frontChar[off+last+1]~=self.char[last+1]) do last=last+1 end
     local bg,fg=math.floor(color/BASE),color%BASE
     if self.lastBG~=bg then hw.background(bg); gpuCalls=gpuCalls+1; self.lastBG=bg end
     local str=table.concat(self.char,'',x,last)
     if str:find('[^ ]') and self.lastFG~=fg then hw.foreground(fg); gpuCalls=gpuCalls+1; self.lastFG=fg end
     hw.set(x,y,str); gpuCalls=gpuCalls+1
     for i=x,last do self.frontColor[off+i],self.frontChar[off+i]=self.color[i],self.char[i] end
     runs=runs+1; cells=cells+last-x+1; x=last+1; changed=true
    end
   end
  end end
 end
 self.gpuCalls=gpuCalls; self.totalGPUCalls=self.totalGPUCalls+gpuCalls
 self.runs,self.cells,self.composed=runs,cells,composed; if changed then self.frames=self.frames+1 end
 return changed
end
return R
