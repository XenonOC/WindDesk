local atlas=require('core.icon_atlas'); local T=require('core.theme'); local M={}
local byte=string.byte; local palette=atlas.palette; local detail=require('core.icon_detail')
function M.draw(r,name,x,y,size)
 local row=r.row-y; if row<0 or row>=size/2 then return end
 local sprite=atlas.sprites[name] or atlas.sprites.file
 if r.finePixels then
  local data=detail[name] or detail.file; local function sample(px,py) return palette[byte(data,math.min(9,math.floor(py*10/size))*20+math.min(19,math.floor(px*20/(size*2)))+1)] end
  for i=math.max(0,r.clipL-x),math.min(size-1,r.clipR-x) do
   local a,b,c,d=sample(i*2,row*2),sample(i*2+1,row*2),sample(i*2,row*2+1),sample(i*2+1,row*2+1)
   if a or b or c or d then r:quadOver(x+i,r.row,a,b,c,d) end
  end; return
 end
 local s=sprite[size]
 local a,b=math.max(0,r.clipL-x),math.min(size-1,r.clipR-x)
 local off=row*2*size+1
 for i=a,b do
  local top,bot=byte(s,off+i),byte(s,off+i+size)
  if top~=0 or bot~=0 then r:pixel(x+i,palette[top],palette[bot]) end
 end
end
function M.drawSmall(r,name,x,y,selected)
 if r.row~=y then return end
 r:fill(x,y,4,1,selected and T.accentDark or T.title,T.text)
 local sprite=atlas.sprites[name] or atlas.sprites.file
 if r.finePixels then
  local s=sprite[8]; local base=selected and T.accentDark or T.title
  for i=0,3 do local j=i*2+1; local a,b,c,d=byte(s,17+j),byte(s,18+j),byte(s,41+j),byte(s,42+j); r:quadrant(x+i,y,palette[a] or base,palette[b] or base,palette[c] or base,palette[d] or base) end
  return
 end
 local s=sprite[4]
 for i=0,3 do local a,b=byte(s,5+i),byte(s,9+i); if a~=0 or b~=0 then r:pixel(x+i,palette[a],palette[b]) end end
end
function M.forFile(name,dir)
 if dir then return 'folder' end
 local ext=name:lower():match('%.([^%.]+)$') or ''
 return ({lua='code',txt='note',md='note',log='events',wreg='regedit',bin='hex',wpaint='image',lnk='shortcut',png='image',cfg='settings'})[ext] or 'file'
end
return M
