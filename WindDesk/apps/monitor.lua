local T=require('core.theme'); local W=require('core.widgets'); local S=require('core.scheduler')
local M={id='monitor',title='Task Manager',icon='[M]',w=54,h=19,minw=34,minh=11}
function M.create(os,w)
  local total,free=os.hw.memory(); local a={selected=nil,offset=0,runs=0,cells=0,total=total,free=free}
  os.scheduler:spawn(w,function() while not w.closed do a.total,a.free=os.hw.memory(); a.runs=os.render.runs; a.cells=os.render.cells; if not w.minimized then os:windowDamage(w) end; S.sleep(1) end end)
  function a:pointer(n,x,y,b,ww,hh) if n=='scroll' then self.offset=math.max(0,math.min(math.max(0,#os.windows-(hh-6)),self.offset-b)) elseif n=='touch' then if y>=4 and y<hh-2 then local v=os.windows[self.offset+y-3]; self.selected=v and v.id elseif y==hh-2 then for _,v in ipairs(os.windows) do if v.id==self.selected then if x<12 then os:focus(v) elseif x<24 and v~=w then os:close(v) end; break end end end end end
  function a:draw(r,y,x,yy,ww,hh)
    local total,free=self.total,self.free; r:write(x+1,yy,string.format('RAM: %.0f / %.0f KiB',(total-free)/1024,total/1024),T.window,T.accent,ww-2)
    local bar=math.max(1,ww-24); local usage=math.max(0,math.min(bar,math.floor((total-free)/math.max(1,total)*bar))); r:fill(x+1,yy+1,bar,1,T.input,T.text); r:fill(x+1,yy+1,usage,1,T.accent,T.text); r:write(x+bar+2,yy+1,'Win '..#os.windows..' / Task '..#os.scheduler.tasks,T.window,T.text,ww-bar-2)
    r:write(x+1,yy+2,'Last frame: '..self.runs..' GPU runs / '..self.cells..' cells',T.window,T.muted,ww-2)
    r:label(x,yy+3,' ID   Name                 State',T.title,T.text,ww)
    if y>=yy+4 and y<yy+hh-2 then local v=os.windows[self.offset+y-yy-3]; if v then local bg=v.id==self.selected and T.accentDark or T.window; r:label(x,y,string.format('%3d   %-19s %s',v.id,v.title,v.failed and 'Error' or os:isFrozen(v) and 'Frozen*' or v.minimized and 'Hidden' or 'Running'),bg,T.text,ww) end end
    W.button(r,x,yy+hh-2,11,'Activate'); W.button(r,x+12,yy+hh-2,11,'Close'); r:write(x+1,yy+hh-1,'* foreground tasks paused | F12 cycle',T.window,T.muted,ww-2)
  end
  return a
end
return M
