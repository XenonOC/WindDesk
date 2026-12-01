local M = {}
function M.cells(s)
  local t = {}
  for c in tostring(s or ''):gmatch('[%z\1-\127\194-\244][\128-\191]*') do
    if #c == 1 and c:byte() < 32 then c = ' ' elseif #c>1 and M.charWidth then local w=M.width(c); if w~=1 and not (M.allowWide and w==2) then c='?' end end
    t[#t+1] = c
  end
  return t
end
local widths={}; local count=0; local prev
function M.width(c)
 if #c<=1 then return 1 end
 if prev~=M.charWidth then widths={}; count=0; prev=M.charWidth end
 local v=widths[c]; if v then return v end
 local ok,w=pcall(M.charWidth or function() return 1 end,c); v=ok and (w==1 or w==2) and w or 0
 if count>=256 then widths={}; count=0 end; widths[c]=v; count=count+1; return v
end
function M.displayWidth(s) local n=0; for _,c in ipairs(M.cells(s)) do n=n+(M.allowWide and M.width(c) or 1) end; return n end
function M.len(s) return #M.cells(s) end
function M.cut(s, n) local t=M.cells(s); return table.concat(t, '', 1, math.min(#t,math.max(0,n))) end
function M.encode(n)
  if type(n)~='number' or n<32 or n>0x10FFFF or (n>=0xD800 and n<=0xDFFF) then return nil end
  local f=math.floor; local c=string.char
  if n<128 then return c(n) elseif n<2048 then return c(192+f(n/64),128+n%64)
  elseif n<65536 then return c(224+f(n/4096),128+f(n/64)%64,128+n%64)
  else return c(240+f(n/262144),128+f(n/4096)%64,128+f(n/64)%64,128+n%64) end
end
function M.clamp(n, a,b) return math.max(a,math.min(b,n)) end
return M
