local P=require('core.path'); local F={}; F.__index=F
function F.new(fs,reg) return setmetatable({fs=fs,reg=reg,serial=0},F) end
function F:mkdir(p) if P.clean(p)~=p or not P.user(p) then return nil,'Protected directory' end; if self.fs.exists(p) then return nil,'Already exists' end; return self.fs.mkdir(p) end
function F:rename(a,b) if P.clean(a)~=a or P.clean(b)~=b or not P.user(a) or not P.user(b) or P.inside(b,a) then return nil,'Protected or recursive destination' end; return self.fs.rename(a,b) end
function F:copy(a,b,yieldFn)
  local fs=self.fs
  if P.clean(a)~=a or P.clean(b)~=b or not P.user(b) or P.inside(b,a) or fs.exists(b) then return nil,'Invalid or existing destination' end
  local stage=b..'.wd-part'; if fs.exists(stage) then return nil,'Partial copy exists' end
  local count=0
  local function rec(src,dst,depth)
    count=count+1; if depth>32 or count>4096 then return nil,'Copy limit' end
    if fs.isDirectory(src) then local ok,e=fs.mkdir(dst); if not ok then return nil,e end; local list,err=fs.list(src=='/' and '/' or src..'/'); if not list then return nil,err end; for _,item in ipairs(list) do local sa,sb=P.join(src,item.name),P.join(dst,item.name); if not sa or not sb then return nil,'Invalid entry' end; local good,why=rec(sa,sb,depth+1); if not good then return nil,why end end
    else local ok,e=fs.copyFile(src,dst,yieldFn); if not ok then return nil,e end end
    if yieldFn then yieldFn() end; return true
  end
  local ok,e=rec(a,stage,0); if not ok then return nil,tostring(e)..' (partial copy may remain: '..stage..')' end
  return fs.rename(stage,b)
end
local trash='HKCU/Software/WindDesk/Recycle'
function F:trash(p)
  if P.clean(p)~=p or not P.user(p) then return nil,'Protected path' end
  local fs=self.fs; local id; repeat self.serial=self.serial+1; id='item-'..self.serial until not fs.exists('/WindDeskData/Recycle/'..id) and not self.reg:get(trash,id)
  local dest='/WindDeskData/Recycle/'..id; local ok,e=fs.rename(p,dest); if not ok then return nil,e end
  ok,e=self.reg:transaction(function(r) return r:set(trash,id,'REG_SZ',p) end)
  if not ok then local back=fs.rename(dest,p); return nil,tostring(e)..(back and '' or '; recovery item: '..dest) end; return true
end
function F:restore(id)
  id=id:lower(); local p=self.reg:get(trash,id); if not p or P.clean(p)~=p or not P.user(p) then return nil,'Invalid original path' end
  local dest='/WindDeskData/Recycle/'..id; local ok,e=self.fs.rename(dest,p); if not ok then return nil,e end
  ok,e=self.reg:transaction(function(r) return r:delete(trash,id) end); if not ok then local back=self.fs.rename(p,dest); return nil,tostring(e)..(back and '' or '; restored file needs manual reconciliation') end; return true
end
function F:recycled() return self.reg:values(trash) end
return F
