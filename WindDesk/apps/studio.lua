local G=require('WindGUI'); local T=G.theme; local M={}
function M.create(os,w)
 local a=G.window.attach(os,w)
 function a:onLayout(ww,hh)
  self.root:clear(); local function add(n) return self:addChild(n) end
  local status=add(G.label.create(2,hh,ww-3,1,'WindGUI SDK 1.1 / WindGX'))
  add(G.menubar.create(2,1,ww-3,2,{{title='File',items={{'Close',function() os:close(w) end}}},{title='Help',items={{'About',function() G.dialog.info(os,'WindGUI','Retained UI + micro graphics') end}}}}))
  add(G.tabs.create(2,4,ww-3,math.max(3,hh-5),{tabs={{title='Controls',build=function(p)
   p:addChild(G.treeview.create(1,1,math.floor(p.w/2),math.max(2,p.h-1),{nodes={{text='HKEY_CURRENT_USER',children={{text='Software',children={{text='WindDesk'}}}}},{text='HKEY_LOCAL_MACHINE',children={{text='Services'},{text='Devices'}}}},onSelect=function(n) status:setText(n.text) end}))
   local x=math.floor(p.w/2)+1; local width=p.w-x+1
   p:addChild(G.radio.create(x,1,width,3,{items={'Balanced','Quality','Performance'},onChange=function(_,i) status:setText('Mode '..i) end})); p:addChild(G.stepper.create(x,5,math.min(width,18),1,{value=5,onChange=function(_,n) status:setText('Value '..n) end})); p:addChild(G.colorpicker.create(x,7,width,2,{colors={0x65B5FF,0xE5AE50,0x70D7A0,0xB58CFF},onChange=function(_,n) status:setText(string.format('#%06X',n)) end}))
  end},{title='Graphics',build=function(p)
   local ww,hh=math.max(1,p.w-2),math.max(1,p.h-2); local s=G.surface.new(ww,hh,'braille',T.input,T.accent)
   for i=1,ww*2 do s:setPixel(i,math.max(1,math.min(hh*4,math.floor(hh*2+math.sin(i/7)*hh*1.2))),true) end
   s:rectangle(1,1,ww*2,hh*4,true,false); s:circle(math.floor(ww),math.floor(hh*2),math.floor(math.min(ww,hh*2)/2),true)
   local cmd=G.graphics.commands(8); cmd:surface(1,1,s); p:addChild(G.canvas.create(1,1,ww,hh,{onDraw=function(_,r,x,y) cmd:draw(r,x,y) end}))
  end},{title='Metrics',build=function(p)
   p:addChild(G.tableview.create(1,1,p.w,math.max(2,p.h),{columns={{title='Metric',width=math.floor(p.w*.65)},{title='Value',width=math.floor(p.w*.35)}},count=function() return 5 end,row=function(i) local r=os.render; return ({ {'GPU calls (total)',r.totalGPUCalls},{'Last frame runs',r.runs},{'Composed cells',r.composed or 0},{'Shadow cache hits',r.shadeCache.hits},{'Shadow cache misses',r.shadeCache.misses} })[i] end}))
  end}}}))
 end
 a:prepare(); return a
end
return M
