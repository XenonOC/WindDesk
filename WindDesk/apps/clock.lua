local S=require('core.scheduler'); local T=require('core.theme'); local W=require('core.widgets'); local M={id='clock',title='Clock & Stopwatch',icon='[T]',w=38,h=13,minw=30,minh=10}
function M.create(os,w)
 local a={elapsed=0,started=nil}; local function current() return a.elapsed+(a.started and os.hw.clock()-a.started or 0) end
 function a:toggle() if self.started then self.elapsed=current();self.started=nil else self.started=os.hw.clock() end; os:windowDamage(w) end
 function a:reset() self.elapsed=0; if self.started then self.started=os.hw.clock() end end
 function a:pointer(n,x,y) if n=='touch' and y==5 then if x<14 then self:toggle() else self:reset() end end end
 function a:key(_,k) if k==28 then self:toggle() elseif k==14 then self:reset() end end
 os.scheduler:spawn(w,function() while not w.closed do if a.started and not w.minimized then os:windowDamage(w) end; S.sleep(.25) end end)
 function a:draw(r,y,x,yy,ww,hh) local s=math.floor(current());r:write(x+1,yy,'Local: '..os.realtime:label()..'  '..os.realtime:date(),T.window,T.accent,ww-2);r:write(x+2,yy+2,string.format('%02d:%02d:%02d',math.floor(s/3600),math.floor(s/60)%60,s%60),T.window,T.text,ww-4);W.button(r,x+1,yy+5,12,self.started and 'Pause' or 'Start');W.button(r,x+15,yy+5,12,'Reset');r:write(x+1,yy+hh-1,'Uptime: '..math.floor(os.hw.clock())..' s',T.window,T.muted,ww-2) end
 return a
end
return M
