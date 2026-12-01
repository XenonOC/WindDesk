local T=require('core.theme'); local U=require('core.text'); local I=require('core.icons'); local W=require('core.widgets')
local M={}
function M.open(os,x,y,items)
 M.close(os); local width=22
 for _,v in ipairs(items) do width=math.max(width,U.len(v[1])+8) end
 width=math.min(width,os.w-2); local height=#items+2
 local q={x=U.clamp(x,1,os.w-width+1),y=U.clamp(y,1,math.max(1,os.h-2-height+1)),w=width,h=height,items=items,selected=1}; os.popup=q
 os:damage(q.x,q.y,q.w+2,q.h+2)
end
function M.close(os) local q=os.popup; if q then os.popup=nil; os:damage(q.x,q.y,q.w+2,q.h+2) end end
function M.draw(os,r,y)
 local q=os.popup; if not q then return end
 os:drawShadow(r,q.x,q.y,q.w,q.h); r:fill(q.x,q.y,q.w,q.h,T.border,T.text); r:fill(q.x+1,q.y+1,q.w-2,q.h-2,T.title,T.text)
 local idx=y-q.y; local v=q.items[idx]; if v then local bg=q.selected==idx and T.accentDark or T.title; r:fill(q.x+1,y,q.w-2,1,bg,T.text); if v[3] then I.drawSmall(r,v[3],q.x+2,y,false) end; r:write(q.x+7,y,v[1],bg,T.text,q.w-8) end
end
function M.activate(os,i)
 local q=os.popup; if not q then return end; local v=q.items[i]; M.close(os)
 if v then local ok,e=pcall(v[2]); if not ok then os:notify(tostring(e)) end; if os.active then os:windowDamage(os.active) end end
end
function M.pointer(os,name,x,y,b)
 local q=os.popup; if not q then return false end
 if name=='touch' then if W.inside(x,y,q.x+1,q.y+1,q.w-2,q.h-2) then M.activate(os,y-q.y) else M.close(os) end
 elseif name=='scroll' then q.selected=U.clamp(q.selected-b,1,#q.items); os:damage(q.x,q.y,q.w,q.h) end
 return true
end
function M.key(os,k)
 local q=os.popup; if not q then return false end
 if k==1 then M.close(os) elseif k==28 then M.activate(os,q.selected) elseif k==200 or k==208 then q.selected=U.clamp(q.selected+(k==200 and -1 or 1),1,#q.items); os:damage(q.x,q.y,q.w,q.h) end
 return true
end
return M
