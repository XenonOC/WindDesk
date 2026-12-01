local M={names={'Solid','Blue','Emerald','Violet'}}
local palettes={{0x101D39,0x101D39,0x101D39},{0x11243F,0x234B76,0x366C99},{0x122C30,0x235552,0x3F8674},{0x251B40,0x4B346C,0x6E4D94}}
function M.draw(os,r,y)
 local p=palettes[os.background or 1] or palettes[1]
 if os.background==1 or not os.background then r:fill(1,y,os.w,1,require('core.theme').desktop); return end
 r:fill(1,y,os.w,1,p[1]); local center=math.floor(os.w*.69+math.sin(y/os.h*3.14159)*os.w*.15)
 local width=math.floor(os.w*.36); r:fill(center-width,y,width*2,1,p[2]); local inner=math.floor(os.w*.18); r:fill(center-inner,y,inner*2,1,p[3])
end
return M
