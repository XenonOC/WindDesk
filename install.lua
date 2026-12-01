local args={...}
local component=require('component')
local computer=require('computer')
local filesystem=require('filesystem')
local function check(v,e) if not v then error(e or 'Operation failed',0) end; return v end
local function help()
  print('WindDesk network installer')
  print('install.lua')
  print('install.lua --native DISK_ADDRESS')
  print('install.lua OWNER/REPO [REF]')
  print('install.lua OWNER/REPO [REF] --native DISK_ADDRESS')
  print('Default: XenonOC/WindDesk @ main; use a commit SHA for a pinned release.')
  print('Native mode requires a separate writable disk without init.lua.')
end
local function sum(a,b,s)
  for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end
  return a,b
end
local function hash(a,b) return string.format('%08x',b*65536+a) end
local stage='/WindDesk.install-stage'
local backup='/WindDesk.install-backup'
local live='/WindDesk'
local maxBytes=1048576
local function fetch(card,url,limit,consume)
  local h,e=card.request(url); check(h,e or 'HTTP request failed')
  local ok,result=pcall(function()
    local deadline=computer.uptime()+45
    while true do
      local connected,why=h.finishConnect()
      if connected then break end
      if why then error(why,0) end
      check(computer.uptime()<deadline,'Connection timeout')
      computer.pullSignal(0.05)
    end
    local code=h.response(); check(code==200,'HTTP '..tostring(code)..' for '..url)
    local n,a,b=0,1,0
    while true do
      check(computer.uptime()<deadline,'Download timeout: '..url)
      local s,why=h.read(4096)
      if s==nil then check(not why,why); break end
      check(type(s)=='string','Invalid HTTP data')
      if #s==0 then computer.pullSignal(0.05) else
        n=n+#s; check(n<=limit,'Download exceeds expected size: '..url)
        a,b=sum(a,b,s); consume(s)
        computer.pullSignal(0)
      end
    end
    return {size=n,hash=hash(a,b)}
  end)
  pcall(h.close)
  if not ok then error(result,0) end
  return result
end
local function parse(s)
  check(s:sub(1,5)=='WDI1\n','Unsupported manifest')
  check(s:sub(-1)=='\n','Incomplete manifest')
  local entries,seen,dirs,total={},{},{},0
  for line in s:sub(6):gmatch('([^\n]+)\n') do
    local n,h,p=line:match('^(%d+) ([0-9a-f]+) ([%w_./%-]+)$')
    n=tonumber(n)
    check(n and n>0 and n<=maxBytes and #h==8,'Invalid manifest record')
    check(p=='init.lua' or (p:match('^WindDesk/[%w_./%-]+$') and p:sub(-4)=='.lua'),'Invalid file path: '..p)
    check(not p:find('//',1,true) and not p:find('..',1,true) and not p:find('/./',1,true),'Unsafe file path: '..p)
    check(not seen[p] and not dirs[p],'Duplicate or conflicting path: '..p)
    local parent=p:match('^(.*)/[^/]+$')
    while parent do check(not seen[parent],'File/directory conflict: '..parent); dirs[parent]=true; parent=parent:match('^(.*)/[^/]+$') end
    seen[p]=true; total=total+n
    check(total<=maxBytes and #entries<512,'Manifest exceeds installation limits')
    entries[#entries+1]={path=p,size=n,hash=h}
  end
  check(seen['init.lua'] and seen['WindDesk/main.lua'] and seen['WindDesk/loader.lua'] and seen['WindDesk/openos.lua'] and seen['WindDesk/platform/oc.lua'],'Manifest lacks boot files')
  return entries,total
end
local function mkdir(d,p)
  if p=='' or p=='/' then return end
  if d.exists(p) then check(d.isDirectory(p),'Not a directory: '..p); return end
  mkdir(d,p:match('^(.*)/[^/]+$') or '')
  check(d.makeDirectory(p),'Cannot create '..p)
end
local function withFile(d,p,mode,fn)
  local f,e=d.open(p,mode); check(f,e or 'Cannot open '..p)
  local ok,result=pcall(fn,f)
  local closed,r,why=pcall(d.close,f)
  if not ok then error(result,0) end
  check(closed and r~=false and not why,why or 'Close failed: '..p)
  return result
end
local function verify(d,p,entry)
  local a,b,n=1,0,0
  withFile(d,p,'r',function(f)
    while true do
      local s,e=d.read(f,4096)
      if s==nil then check(not e,e); break end
      if #s==0 then break end
      n=n+#s; check(n<=entry.size,'Stored file too large: '..p); a,b=sum(a,b,s)
      computer.pullSignal(0)
    end
  end)
  check(n==entry.size and hash(a,b)==entry.hash,'Disk verification failed: '..p)
end
local function move(d,a,b)
  check(not d.exists(b),'Destination already exists: '..b)
  check(d.rename(a,b),'Cannot rename '..a..' to '..b)
end
local function main()
  if args[1]=='--help' then help(); return end
  local repo='XenonOC/WindDesk'; local ref='main'; local i=1
  if args[i] and args[i]~='--native' then repo=args[i]; i=i+1 end
  check(repo:match('^[%w_.%-]+/[%w_.%-]+$') and not repo:find('..',1,true),'Use OWNER/REPO')
  if args[i] and args[i]~='--native' then ref=args[i]; i=i+1 end
  check(ref:match('^[%w_.%-]+$') and not ref:find('..',1,true),'Use a simple branch, tag or commit SHA')
  local native=args[i]=='--native'; local address
  if native then address=check(args[i+1],'Specify the full filesystem component address'); i=i+2 end
  check(not args[i],'Unknown argument: '..tostring(args[i]))
  local root=check(filesystem.get('/'),'No root filesystem')
  local d=root
  if native then
    check(component.type(address)=='filesystem','Not a filesystem component')
    check(address~=root.address and address~=computer.getBootAddress() and address~=computer.tmpAddress(),'Native installation requires a separate persistent disk')
    d=component.proxy(address)
    check(not d.exists('/init.lua'),'Native disk already contains init.lua; use a fresh disk')
    check(not d.exists(live),'Native disk already contains WindDesk; use a fresh disk')
  end
  check(not d.isReadOnly(),'Target disk is read-only')
  check(not d.exists(stage),'Previous installation stage exists. Inspect '..stage..' before retrying.')
  check(not d.exists(backup),'Previous backup exists. Preserve or move '..backup..' before retrying.')
  local addr=check(component.list('internet')(),'Internet Card not found')
  local card=component.proxy(addr)
  if card.isHttpEnabled then check(card.isHttpEnabled(),'HTTP disabled by server') end
  local base='https://raw.githubusercontent.com/'..repo..'/'..ref..'/'
  print('Repository: '..repo..' @ '..ref)
  print('Target disk: '..tostring(d.address))
  local chunks={}
  fetch(card,base..'manifest.txt',65536,function(s) chunks[#chunks+1]=s end)
  local entries,total=parse(table.concat(chunks)); chunks=nil
  local free=d.spaceTotal()-d.spaceUsed()
  check(free>=total+16384,'Not enough free disk space for staging ('..(total+16384)..' bytes recommended)')
  print('Files: '..#entries..'; bytes: '..total)
  mkdir(d,stage)
  for index,entry in ipairs(entries) do
    if native or entry.path~='init.lua' then
      local path=stage..'/'..entry.path
      mkdir(d,path:match('^(.*)/[^/]+$'))
      print(string.format('[%d/%d] %s',index,#entries,entry.path))
      local result=withFile(d,path,'w',function(f)
        return fetch(card,base..entry.path,entry.size,function(s) check(d.write(f,s),'Disk write failed: '..path) end)
      end)
      check(result.size==entry.size and result.hash==entry.hash,'Download verification failed: '..entry.path)
      verify(d,path,entry)
    end
  end
  local had=d.exists(live)
  if had then check(d.isDirectory(live),'Existing WindDesk is not a directory'); move(d,live,backup) end
  local ok,e=pcall(move,d,stage..'/WindDesk',live)
  if not ok then
    if had then local recovered,why=pcall(move,d,backup,live); if not recovered then error(tostring(e)..'; restore failed: '..tostring(why)..'; backup retained at '..backup,0) end end
    error(e,0)
  end
  if native then
    local bootOK,why=pcall(move,d,stage..'/init.lua','/init.lua')
    if not bootOK then
      local restored,err=pcall(move,d,live,stage..'/WindDesk')
      error(tostring(why)..(restored and '; staged files retained' or '; recovery failed: '..tostring(err)),0)
    end
  end
  local clean,removed=pcall(d.remove,stage)
  if not clean or not removed then print('Warning: empty stage may remain at '..stage) end
  print('Installation complete. WindDeskData was not modified.')
  if had then print('Previous version retained at '..backup) end
  if native then print('Boot the target disk using the standard Lua BIOS; boot address not changed.') else print('Run: /WindDesk/openos.lua') end
end
local ok,err=pcall(main)
if not ok then io.stderr:write('Installation failed: '..tostring(err)..'\n'); io.stderr:write('Inspect staging/backup directories on the target disk before retrying.\n'); return nil,err end
return true
