local T=require('core.theme'); local U=require('core.text'); local M={}
function M.label(r,x,y,s,w,color,bg) r:write(x,y,s,bg,color or T.text,w) end
function M.button(r,x,y,w,s,active)
  if w<=0 then return end; s=U.cut(s,w)
  local bg=active and T.accentDark or T.button
  r:fill(x,y,w,1,bg,T.text); r:write(x+math.max(0,math.floor((w-U.len(s))/2)),y,s,bg,T.text,w)
end
function M.inside(x,y,a,b,w,h) return x>=a and x<a+w and y>=b and y<b+h end
function M.split(s)
  local t={}; for line in (s..'\n'):gmatch('(.-)\n') do t[#t+1]=line end; return t
end
return M
