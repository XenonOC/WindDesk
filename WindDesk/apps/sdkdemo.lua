local G=require('WindGUI'); local T=G.theme; local M={}
function M.create(os,w)
 local a=G.window.attach(os,w); local function add(n) return a:addChild(n) end
 function a:onLayout(ww,hh)
  self.root:clear(); local col=math.floor(ww/2); local wide=ww>=55
  add(G.label.create(2,1,ww-3,1,'WindGUI / Component gallery'))
  local status=add(G.label.create(2,hh,ww-3,1,'Ready - Tab to navigate'))
  local btn=add(G.button.create(2,3,math.min(20,col-2),2,{text='Click me',accent=true,onClick=function() status:setText('Button activated') end}))
  add(G.switch.create(2,6,12,2,{value=true,onChange=function(_,v) status:setText('Switch: '..tostring(v)) end}))
  add(G.checkbox.create(2,9,col-2,1,{text='Checkbox',value=true,onChange=function(_,v) status:setText('Checkbox: '..tostring(v)) end}))
  local progress=add(G.progress.create(2,12,col-2,1,{min=0,max=100,value=45})); add(G.slider.create(2,11,col-2,1,{min=0,max=100,value=45,onChange=function(_,v) progress:setValue(v,true) end}))
  local x=col+1; add(G.textbox.create(x,3,ww-x,2,{placeholder='Type here',onSubmit=function(_,s) status:setText(s) end})); add(G.dropdown.create(x,6,ww-x,2,{text='Option A',items={'Option A','Option B','Option C'},value=1,onChange=function(_,v) status:setText('Selected '..v) end}))
  add(G.label.create(x,9,ww-x,1,'Micro graphics (2x2 / 2x4)'))
  add(G.canvas.create(x,10,ww-x,math.max(1,hh-11),{onDraw=function(n,r,xx,yy,cw,ch,row)
   local dy=row-yy; if dy<0 or dy>=ch then return end
   for i=0,cw-1 do
    if dy==0 then r:quadrant(xx+i,row,0x23425C,T.accent,T.accent,0x23425C)
    else local mask=0; for sy=1,4 do for sx=1,2 do local px=i*2+sx; local py=dy*4+sy; local target=math.floor(6+4*math.sin(px/6)); if math.abs(py-target)<=1 then mask=G.micro.dot(mask,sx,sy,true) end end end; r:braille(xx+i,row,mask,T.input,T.accent) end
   end
  end}))
 end
 a:prepare(); return a
end
return M
