local T=require('core.theme'); local W=require('core.widgets'); local U=require('core.text'); local M={id='paint',title='Paint',icon='[P]',w=52,h=22,minw=34,minh=12}
local colors={0x172237,0xF0F4FC,0xDD3948,0xEEAA45,0xF4D75C,0x34B879,0x438DE5,0x9868DE}
function M.create(os,w,arg)
 local a={pixels={},color=7,dirty=false,status='Click canvas | F2 save',width=32,height=12}; local fs=os.hw.fs
 if arg and arg.path then local s=fs.read(arg.path,512); if s and #s==390 and s:sub(1,6)=='WDPNT1' then for i=1,384 do a.pixels[i]=U.clamp(s:byte(i+6),1,8) end end end
 function a:save() local t={'WDPNT1'}; for i=1,384 do t[#t+1]=string.char(self.pixels[i] or 1) end; local p='/WindDeskData/Files/paint-'..w.id..'.wpaint'; if fs.exists(p) and self.path~=p then self.status='Name exists; rename previous drawing'; return end; local ok,e=fs.write(p,table.concat(t)); if ok then self.path=p; self.dirty=false; self.confirm=false; self.status='Saved '..p else self.status=tostring(e) end end
 function a:close() if self.dirty and not self.confirm then self.confirm=true; self.status='Unsaved: close again to discard'; os:windowDamage(w); return false end; return true end
 function a:key(_,k) if k==60 then self:save() end end
 function a:pointer(n,x,y,b,ww,hh) if n=='touch' or n=='drag' then if n=='touch' and y==0 and x<8 then self:save() elseif n=='touch' and y==1 and x>=0 and x<24 then self.color=math.floor(x/3)+1 elseif y>=3 and y<hh-1 and x>=0 and x<self.width and y-3<self.height then self.pixels[(y-3)*self.width+x+1]=b==1 and 1 or self.color; self.dirty=true;self.confirm=false end end end
 function a:draw(r,y,x,yy,ww,hh) W.button(r,x,yy,8,'Save F2'); for i,col in ipairs(colors) do r:fill(x+(i-1)*3,yy+1,3,1,col,col); if self.color==i then r:write(x+(i-1)*3+1,yy+1,'*',col,i==2 and 0 or 0xFFFFFF) end end; if y>=yy+3 and y<yy+3+math.min(self.height,hh-4) then for i=1,math.min(self.width,ww) do local c=colors[self.pixels[(y-yy-3)*self.width+i] or 1];r:fill(x+i-1,y,1,1,c,c) end end;r:write(x+1,yy+hh-1,self.status,T.window,T.muted,ww-2) end
 return a
end
return M
