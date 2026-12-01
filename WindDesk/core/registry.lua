local R={}; R.__index=R
local roots={'HKEY_CLASSES_ROOT','HKEY_CURRENT_USER','HKEY_LOCAL_MACHINE','HKEY_USERS','HKEY_CURRENT_CONFIG','HKEY_PERFORMANCE_DATA','HKEY_DYN_DATA'}
local aliases={HKCR=roots[1],HKCU=roots[2],HKLM=roots[3],HKU=roots[4],HKCC=roots[5]}
local valid={}; for _,r in ipairs(roots) do valid[r]=true end
local function path(p)
  if type(p)~='string' or #p>240 or p:find('[%c|]') then return nil end
  p=p:gsub('\\','/'):gsub('/+','/'):gsub('/$',''):upper()
  local root,tail=p:match('^([^/]+)(.*)$'); if not root then return nil end; root=aliases[root] or root
  if not valid[root] then return nil end
  for part in tail:gmatch('[^/]+') do if part=='.' or part=='..' then return nil end end
  return root..tail
end
local function name(n) if type(n)=='string' and #n<=80 and not n:find('[%c/\\|]') then return n:upper() end end
local function hex(s) return (s:gsub('.',function(c) return string.format('%02x',c:byte()) end)) end
local function unhex(s) if #s%2~=0 or s:find('[^0-9a-f]') then error('Invalid hex') end; return (s:gsub('..',function(c) return string.char(tonumber(c,16)) end)) end
local function checksum(s) local a,b=1,0; for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end; return string.format('%08x',b*65536+a) end
local function normalize(t,v)
  if t=='REG_SZ' or t=='REG_EXPAND_SZ' or t=='REG_BINARY' then if type(v)=='string' and #v<=4096 then return v end
  elseif t=='REG_DWORD' then local n=tonumber(v); if n and n>=0 and n<=4294967295 and n==math.floor(n) then return n end
  elseif t=='REG_BOOL' then if v==true or v=='true' or v=='1' then return true elseif v==false or v=='false' or v=='0' then return false end end
  return nil,'Invalid '..t..' value'
end
function R.new(fs,file) return setmetatable({fs=fs,file=file or '/WindDeskData/System/registry.wreg',keys={},revision=0},R) end
function R:ensure(p)
  p=path(p); if not p then return nil,'Invalid key' end
  local k=''; for part in p:gmatch('[^/]+') do k=k=='' and part or k..'/'..part; self.keys[k]=self.keys[k] or {} end; return p
end
function R:set(p,n,t,v)
  n=name(n); if not n then return nil,'Invalid value name' end; if type(t)~='string' then return nil,'Invalid type' end
  local value,e=normalize(t,v); if value==nil then return nil,e end
  p,e=self:ensure(p); if not p then return nil,e end; self.keys[p][n]={type=t,value=value}; return true
end
function R:get(p,n,default) p=path(p); n=name(n); local v=p and n and self.keys[p] and self.keys[p][n]; if v then return v.value,v.type end; return default end
function R:children(p)
  local out={}; if p==nil then for _,r in ipairs(roots) do out[#out+1]=r end else
    p=path(p); if not p then return out end; local prefix=p..'/'
    for k in pairs(self.keys) do if k:sub(1,#prefix)==prefix and not k:sub(#prefix+1):find('/') then out[#out+1]=k end end
  end; table.sort(out); return out
end
function R:values(p) local out={}; for n,v in pairs(self.keys[path(p)] or {}) do out[#out+1]={name=n,type=v.type,value=v.value} end; table.sort(out,function(a,b) return a.name<b.name end); return out end
function R:delete(p,n)
  p=path(p); if not p or not self.keys[p] then return nil,'Missing key' end
  if n~=nil then n=name(n); if not n or not self.keys[p][n] then return nil,'Missing value' end; self.keys[p][n]=nil
  else if valid[p] then return nil,'Cannot remove a root' end; for k in pairs(self.keys) do if k==p or k:sub(1,#p+1)==p..'/' then self.keys[k]=nil end end end; return true
end
function R:encode()
  local keys,out={}, {'WREG2\n'}; for k in pairs(self.keys) do keys[#keys+1]=k end; table.sort(keys)
  local size=6
  local function add(s) size=size+#s; if size>65520 then error('Registry quota (64 KiB)') end; out[#out+1]=s end
  for _,k in ipairs(keys) do add('K|'..hex(k)..'\n'); for _,v in ipairs(self:values(k)) do add('V|'..hex(v.name)..'|'..v.type..'|'..hex(tostring(v.value))..'\n') end end
  local body=table.concat(out); return body.."C|"..checksum(body).."\n"
end
function R:decode(s)
  if type(s)~='string' or #s>65536 or (s:sub(1,6)~='WREG1\n' and s:sub(1,6)~='WREG2\n') or s:sub(-1)~='\n' then return nil,'Invalid registry file' end
  if s:sub(1,6)=='WREG2\n' then local body,hash=s:match('^(.*\n)C|([0-9a-f]+)\n$'); if not body or checksum(body)~=hash then return nil,'Registry checksum mismatch' end; s=body end
  local tmp=R.new(self.fs,self.file); local ok,e=pcall(function()
    local k; for line in s:sub(7):gmatch('([^\n]+)\n') do
      local kh=line:match('^K|([0-9a-f]+)$'); if kh then k=assert(tmp:ensure(unhex(kh))) else
        local n,t,v=line:match('^V|([0-9a-f]*)|([A-Z_]+)|([0-9a-f]*)$'); assert(k and n,'Malformed record'); assert(tmp:set(k,unhex(n),t,unhex(v))) end
    end
    for _,r in ipairs(roots) do tmp:ensure(r) end
  end); if not ok then return nil,e end; self.keys=tmp.keys; return true
end
function R:save() local ok,s=pcall(self.encode,self); if not ok then return nil,s end; local good,e=self.fs.write(self.file,s); if good then self.revision=self.revision+1 end; return good,e end
function R:transaction(fn)
  local ok,old=pcall(self.encode,self); if not ok then return nil,old end
  local ran,a,b=pcall(fn,self); if ran and a then local called,saved,e=pcall(self.save,self); if called and saved then return true end; self:decode(old); return nil,called and e or saved end
  self:decode(old); return nil,ran and (b or 'Transaction rejected') or a
end
function R:load()
  if not self.fs.exists(self.file) then if self.fs.exists(self.file..'.bak') or self.fs.exists(self.file..'.tmp') then return nil,'Interrupted save; inspect .bak/.tmp' end; return true end
  local s,e=self.fs.read(self.file,65536); if not s then return nil,e end; return self:decode(s)
end
R.roots=roots; R.path=path
return R
