local U=require('core.text'); local R=require('core.render'); local Icons=require('core.icons')
local M={}
local bg,card,fg,muted,accent=0x10141C,0x202936,0xF0F4FC,0x9CACBE,0x65B5FF
local function center(r,w,y,s,color,b) r:write(math.max(1,math.floor((w-U.displayWidth(s))/2)+1),y,s,b or bg,color or fg,w) end
function M.splash(hw,steps,fn)
 local w,h=hw.resolution(); local r=R.new(hw,w,h); local done=0; local label='Starting WindDesk'; local mid=math.floor(h/2); local bw=math.min(32,w-6); local bx=math.floor((w-bw)/2)+1
 local function frame()
  r:present(function(r,y)
   r:fill(1,y,w,1,bg,bg); Icons.draw(r,'start',math.floor((w-10)/2)+1,mid-6,10)
   center(r,w,mid,'WindDesk',fg); center(r,w,mid+2,label,muted); r:fill(bx,mid+4,bw,1,card,card); r:fill(bx,mid+4,math.floor(done*bw/steps),1,accent,accent)
   center(r,w,mid+6,math.floor(done*100/steps)..'%',muted)
  end)
 end
 frame(); local function update(n,s) done=math.min(steps,n); label=s; r:invalidate(1,mid+2,w,5); frame() end
 fn(update); return r
end
function M.select(hw,store)
 local w,h=hw.resolution(); local r=R.new(hw,w,h); local create=#store.list==0; local selected=1; local name=''; local status=''; local offset=0
 local cw=math.min(56,w-4); local x=math.floor((w-cw)/2)+1; local top=math.max(1,math.floor((h-14)/2)); local rows=math.min(5,h-10)
 while true do
  r:invalidate(1,1,w,h)
  r:present(function(r,y)
   r:fill(1,y,w,1,bg,bg); r:fill(x,top,cw,13,card,fg); Icons.draw(r,'properties',x+math.floor((cw-6)/2),top+1,6)
   center(r,w,top+4,create and 'Create your local account' or 'Choose your account',fg,card)
   if create then r:label(x+3,top+6,name=='' and 'Enter account name' or name,0x131B26,fg,cw-6); center(r,w,top+8,'[ Create / Enter ]',accent,card); center(r,w,top+10,#store.list>0 and 'Esc - Back' or 'Local account, no password',muted,card)
   else for i=1,rows do local v=store.list[offset+i]; if v then r:label(x+3,top+5+i,(offset+i==selected and '> ' or '  ')..v.name,offset+i==selected and 0x304B69 or card,fg,cw-6) end end
    center(r,w,top+11,'Enter - Sign in   |   N - New account',accent,card)
   end
   center(r,w,top+12,U.cut(status,cw-2),0xF6AF93,card)
  end)
  local ev,addr,a,b,c=hw.pull(); local submit=false
  if ev=='key_down' and (not hw.keyboard or hw.keyboard(addr)) then
   if create then if b==28 then submit=true elseif b==1 and #store.list>0 then create=false; status='' elseif b==14 then name=name:sub(1,-2) elseif a and a>=32 and a<127 and #name<24 then name=name..string.char(a) end
   elseif b==28 then return store.list[selected] elseif b==200 then selected=math.max(1,selected-1) elseif b==208 then selected=math.min(#store.list,selected+1) elseif a==110 or a==78 then create=true; name=''; status='' end
  elseif ev=='touch' and (not hw.screen or addr==hw.screen) and a>=x and a<x+cw then
   if create and b==top+8 then submit=true elseif not create and b==top+11 then create=true; name=''; status='' elseif not create and b>=top+6 and b<top+6+rows then local i=offset+b-top-5; if store.list[i] then return store.list[i] end end
  end
  if submit then local profile,e=store:create(name); if profile then return profile end; status=tostring(e) end
  offset=math.max(0,math.min(selected-1,math.max(selected-rows,offset)))
 end
end
function M.welcome(hw,name,word)
 local w,h=hw.resolution(); local r=R.new(hw,w,h); local mid=math.floor(h/2); r.wideText=U.allowWide; r:present(function(r,y) r:fill(1,y,w,1,bg,bg); Icons.draw(r,'properties',math.floor((w-10)/2)+1,mid-6,10); center(r,w,mid,word or 'Welcome',accent); center(r,w,mid+2,name,fg) end)
 hw.pull(.35)
end
return M
