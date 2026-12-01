local T=require('core.theme'); local W=require('core.widgets'); local M={id='calendar',title='Calendar',icon='[C]',w=42,h=16,minw=32,minh=12}
local months={'January','February','March','April','May','June','July','August','September','October','November','December'}
local function leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
local function days(y,m) return ({31,leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m] end
local function first(y,m) local n=y-1; local d=n*365+math.floor(n/4)-math.floor(n/100)+math.floor(n/400); for i=1,m-1 do d=d+days(y,i) end; return d%7 end
function M.create(os,w)
 local today=os.realtime:localParts(); local a={year=today and today.year or 2026,month=today and today.month or 1}; local function step(n) a.month=a.month+n; if a.month<1 then a.month=12;a.year=a.year-1 elseif a.month>12 then a.month=1;a.year=a.year+1 end; a.year=math.max(1,math.min(9999,a.year)) end
 function a:pointer(n,x,y) if n=='touch' and y==0 then step(x<8 and -1 or 1) end end
 function a:key(_,k) if k==203 then step(-1) elseif k==205 then step(1) end end
 function a:draw(r,y,x,yy,ww,hh) local today=os.realtime:localParts(); W.button(r,x,yy,6,'<'); W.button(r,x+ww-6,yy,6,'>'); r:write(x+8,yy,months[self.month]..' '..self.year,T.window,T.accent,ww-16); r:write(x+1,yy+2,' Mo Tu We Th Fr Sa Su',T.window,T.muted,ww-2); local offset=first(self.year,self.month); for d=1,days(self.year,self.month) do local pos=offset+d-1; r:write(x+1+(pos%7)*3,yy+3+math.floor(pos/7),string.format('%3d',d),today and today.year==self.year and today.month==self.month and today.day==d and T.accentDark or T.window,pos%7>=5 and T.accent or T.text,3) end; r:write(x+1,yy+hh-1,'Today: '..os.realtime:date(),T.window,T.muted,ww-2) end
 return a
end
return M
