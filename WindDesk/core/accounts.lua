local P=require('core.path')
local M={}; M.__index=M
local root='/WindDeskData'; local dir=root..'/Accounts'; local file=dir..'/profiles.dat'
local function checksum(s) local a,b=1,0; for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end; return string.format('%08x',b*65536+a) end
local function valid(s) return type(s)=='string' and #s>=1 and #s<=24 and s:match('^[%w _%-]+$') and s:match('%S') end
function M.new(fs)
 local self=setmetatable({fs=fs,list={}},M)
 if fs.exists(file) then
  local s,e=fs.read(file,4096); if not s then return nil,e end
  if s:sub(1,5)=='WDA2\n' then local body,hash=s:match('^(.*\n)C|([0-9a-f]+)\n$'); if not body or checksum(body)~=hash then return nil,'Account catalog checksum mismatch' end; s=body elseif s:sub(1,5)~='WDA1\n' or s:sub(-1)~='\n' then return nil,'Invalid account catalog' end
  local seen={}; for line in s:sub(6):gmatch('([^\n]+)\n') do
   local id,legacy,name=line:match('^(%d+)|([01])|(.+)$'); id=tonumber(id)
   if not id or id<1 or id>32 or seen[id] or not valid(name) or #self.list>=8 then return nil,'Invalid account record' end
   if legacy=='1' and (#self.list~=0 or id~=1) then return nil,'Invalid legacy account' end
   for _,v in ipairs(self.list) do if v.name:lower()==name:lower() then return nil,'Duplicate account' end end
   seen[id]=true; self.list[#self.list+1]={id=id,name=name,legacy=legacy=='1'}
  end
 elseif fs.exists(file..'.bak') or fs.exists(file..'.tmp') then return nil,'Account catalog needs recovery' end
 return self
end
function M:create(name)
 if not valid(name) then return nil,'Use 1-24 letters, numbers, spaces, _ or -' end
 if #self.list>=8 then return nil,'Account limit reached' end
 for _,v in ipairs(self.list) do if v.name:lower()==name:lower() then return nil,'Name already exists' end end
 local id=1; for _,v in ipairs(self.list) do id=math.max(id,v.id+1) end
 local legacy=#self.list==0 and (self.fs.exists(root..'/System/registry.wreg') or self.fs.exists(root..'/System/registry.wreg.bak') or self.fs.exists(root..'/Files') or self.fs.exists(root..'/Desktop'))
 local a={id=id,name=name,legacy=legacy}; local base=legacy and root or root..'/Profiles/p'..id
 local ok,e=self.fs.mkdir(dir); if not ok then return nil,e end
 ok,e=self.fs.mkdir(base); if not ok then return nil,e end
 local out={'WDA2\n'}; for _,v in ipairs(self.list) do out[#out+1]=v.id..'|'..(v.legacy and '1' or '0')..'|'..v.name..'\n' end
 out[#out+1]=id..'|'..(legacy and '1' or '0')..'|'..name..'\n'
 local body=table.concat(out); ok,e=self.fs.write(file,body..'C|'..checksum(body)..'\n'); if not ok then return nil,e end
 self.list[#self.list+1]=a; return a
end
function M:session(a,hw)
 local base=a.legacy and root or root..'/Profiles/p'..a.id; local raw=self.fs; local fs={}
 local function map(p)
  local clean=P.clean(p); if not clean then return nil end
  if P.inside(clean,root..'/Accounts') or P.inside(clean,root..'/Profiles') then return nil end
  if P.inside(clean,root) then return base..clean:sub(#root+1) end
  return clean
 end
 for _,key in ipairs({'exists','mkdir','read','write','isDirectory','size','remove','rename','copyFile','list'}) do
  local fn=raw[key]; if fn then fs[key]=function(p,b,c)
   local dst=map(p); if not dst then return nil,'Protected account store' end
   if key=='rename' or key=='copyFile' then local other=map(b); if not other then return nil,'Protected account store' end; return fn(dst,other,c) end
   if key=='list' then local items,e=fn(dst=='/' and '/' or dst..'/'); if not items then return nil,e end; if a.legacy and dst==root then local filtered={}; for _,v in ipairs(items) do if v.name~='Accounts' and v.name~='Profiles' then filtered[#filtered+1]=v end end; return filtered end; return items end
   return fn(dst,b,c)
  end end
 end
 local out=setmetatable({fs=fs,profile=a,accountStore=self},{__index=hw}); return out
end
return M
