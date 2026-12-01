local U=require('core.text'); local M={}
local glyph={' ','▘','▝','▀','▖','▌','▞','▛','▗','▚','▐','▜','▄','▙','▟','█'}
local bits={1,2,4,8}; local braille={1,8,2,16,4,32,64,128}
local function bit(mask,b) return math.floor(mask/b)%2==1 end
local function distance(a,b) local r=math.floor(a/65536)-math.floor(b/65536); local g=math.floor(a/256)%256-math.floor(b/256)%256; local z=a%256-b%256; return r*r+g*g+z*z end
function M.quad(a,b,c,d)
 if a==b and b==c and c==d then return a,a,' ' end
 local second=a~=b and b or a~=c and c or d
 if (b==a or b==second) and (c==a or c==second) and (d==a or d==second) then
  local mask=(b==second and 2 or 0)+(c==second and 4 or 0)+(d==second and 8 or 0); return a,second,glyph[mask+1]
 end
 local function err(v,x,y) return math.min(distance(v,x),distance(v,y)) end
 local bg,fg,best=a,b,math.huge
 local function pair(x,y) if x==y then return end; local e=err(a,x,y)+err(b,x,y)+err(c,x,y)+err(d,x,y); if e<best then best,bg,fg=e,x,y end end
 pair(a,b);pair(a,c);pair(a,d);pair(b,c);pair(b,d);pair(c,d)
 local mask=0; if distance(a,fg)<distance(a,bg) then mask=mask+1 end; if distance(b,fg)<distance(b,bg) then mask=mask+2 end; if distance(c,fg)<distance(c,bg) then mask=mask+4 end; if distance(d,fg)<distance(d,bg) then mask=mask+8 end
 return bg,fg,glyph[mask+1]
end
function M.braille(mask) return U.encode(0x2800+mask) end
function M.dot(mask,x,y,on) local b=braille[(y-1)*2+x]; if not b then return mask end; local old=bit(mask,b); if old==on then return mask end; return mask+(on and b or -b) end
function M.mask(a,b,c,d) return (a and 1 or 0)+(b and 2 or 0)+(c and 4 or 0)+(d and 8 or 0) end
M.glyph=glyph; M.bits=bits
return M
