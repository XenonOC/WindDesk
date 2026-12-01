local M={version='1.0'}; local C={}; C.__index=C
local floor,max,min=math.floor,math.max,math.min
function M.commands(limit) return setmetatable({items={},limit=min(1024,max(1,floor(limit or 256)))},C) end
function C:clear() self.items={} end
local function add(self,kind,x,y,w,h,a,b,c)
 assert(type(x)=='number' and type(y)=='number' and type(w)=='number' and type(h)=='number' and w>=0 and h>=0,'Invalid geometry')
 if #self.items>=self.limit then return nil,'Command limit' end
 self.items[#self.items+1]={kind,floor(x),floor(y),floor(w),floor(h),a,b,c}; return true
end
function C:rect(x,y,w,h,color) return add(self,1,x,y,w,h,color) end
function C:text(x,y,w,s,fg,bg) return add(self,2,x,y,w,1,s,fg,bg) end
function C:shade(x,y,w,h,strength) return add(self,3,x,y,w,h,max(0,min(256,floor(strength)))) end
function C:surface(x,y,s) return add(self,4,x,y,s.w,s.h,s) end
function C:draw(r,ox,oy)
 for _,v in ipairs(self.items) do local k,x,y,w,h,a,b,c=v[1],ox+v[2]-1,oy+v[3]-1,v[4],v[5],v[6],v[7],v[8]
  if r.row>=y and r.row<y+h and x<=r.clipR and x+w-1>=r.clipL then
   if k==1 then r:fill(x,y,w,h,a) elseif k==2 then r:write(x,y,a,c,b,w) elseif k==3 then r:shade(x,y,w,h,a) else a:draw(r,x,y) end
  end
 end
end
function M.cache(limit) local c={values={},count=0,limit=limit or 256,hits=0,misses=0}; function c:get(k,fn,...) local v=self.values[k]; if v~=nil then self.hits=self.hits+1; return v end; self.misses=self.misses+1; v=fn(...); if self.count>=self.limit then self.values={}; self.count=0 end; self.values[k]=v; self.count=self.count+1; return v end; return c end
return M
