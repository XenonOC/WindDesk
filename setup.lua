local args={...}
local component=require('component')
local computer=require('computer')
local filesystem=require('filesystem')
local function check(v,e) if not v then error(e or 'Operation failed',0) end; return v end
local function help()
  print('WindDesk Setup: setup.lua [OWNER/REPO [REF]] [--yes] [--purge-openos]')
  print('Default: XenonOC/WindDesk @ main; replaces boot disk OS.')
  print('Old system directories are moved to /WindDesk.recovery.')
  print('--purge-openos permanently removes the recovery after commit.')
end
local ui={}
local function initUI()
  local address=component.list('gpu')()
  if not address then return end
  local gpu=component.proxy(address)
  if not gpu.getScreen() then return end
  local w,h=gpu.getResolution()
  if w<40 or h<16 then return end
  local bg, bp=gpu.getBackground(); local fg,fp=gpu.getForeground()
  ui.restore=function() gpu.setBackground(bg,bp); gpu.setForeground(fg,fp) end
  local blue=gpu.getDepth()>1 and 0x00429B or 0x000000
  local light=gpu.getDepth()>1 and 0xA9D3FF or 0xFFFFFF
  local function put(x,y,t,c) gpu.setForeground(c or 0xFFFFFF); gpu.set(x,y,t:sub(1,w-x+1)) end
  local function center(y,t,c) put(math.max(1,math.floor((w-#t)/2)+1),y,t,c) end
  local top=math.max(2,math.floor(h/2)-6)
  local bw=math.min(w-8,54); local bx=math.floor((w-bw)/2)+1
  ui.draw=function(title,detail,progress,foot)
    gpu.setBackground(blue); gpu.setForeground(0xFFFFFF); gpu.fill(1,1,w,h,' ')
    local x=math.floor(w/2)-2
    gpu.fill(x,top,2,1,'█'); gpu.fill(x+3,top,2,1,'█'); gpu.fill(x,top+1,2,1,'█'); gpu.fill(x+3,top+1,2,1,'█')
    center(top+3,'WindDesk Setup'); center(top+5,title); center(top+7,detail or '',light)
    if progress then
      local n=math.max(0,math.min(bw,math.floor(bw*progress)))
      gpu.setBackground(light); gpu.fill(bx,top+9,bw,1,' ')
      gpu.setBackground(0xFFFFFF); if n>0 then gpu.fill(bx,top+9,n,1,' ') end
      gpu.setBackground(blue); center(top+10,string.format('%d%%',math.floor(progress*100)))
    end
    center(h-1,foot or 'Please keep your computer powered on.',light)
  end
end
local function show(title,detail,progress,foot)
  if ui.draw then
    local ok=pcall(ui.draw,title,detail,progress,foot)
    if ok then return end
    if ui.restore then pcall(ui.restore) end
    ui.draw=nil
  end
  print(title..' - '..(detail or '')..(progress and string.format(' (%d%%)',math.floor(progress*100)) or ''))
  if foot then print(foot) end
end
local function confirm(purge)
  show('Install WindDesk','Replace OpenOS on the boot disk',nil,purge and 'ENTER: erase old system | ESC: cancel' or 'ENTER: install | ESC: cancel')
  while true do
    local event,_,_,key=computer.pullSignal()
    if event=='key_down' then if key==28 then return true elseif key==1 then return false end end
  end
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
local recovery='/WindDesk.recovery'
local function removeTree(d,path)
  if d.isDirectory(path) then
    local items=check(d.list(path),'Cannot list '..path)
    local names={}
    local function add(n)
      n=n:gsub('/$',''); check(n~='' and n~='.' and n~='..' and not n:find('/',1,true),'Invalid directory entry')
      names[#names+1]=n
    end
    if type(items)=='table' then for _,n in ipairs(items) do add(n) end else for n in items do add(n) end end
    for _,n in ipairs(names) do removeTree(d,path..'/'..n); computer.pullSignal(0) end
  end
  check(d.remove(path),'Cannot remove '..path)
end
local function main()
  if args[1]=='--help' then help(); return end
  local repo,ref='XenonOC/WindDesk','main'
  local yes,purge=false,false
  local positional={}
  for _,v in ipairs(args) do
    if v=='--yes' then yes=true elseif v=='--purge-openos' then purge=true
    elseif v:sub(1,2)=='--' then error('Unknown option: '..v,0)
    else positional[#positional+1]=v end
  end
  check(#positional<=2,'Too many arguments')
  repo=positional[1] or repo; ref=positional[2] or ref
  check(repo:match('^[%w_.%-]+/[%w_.%-]+$') and not repo:find('..',1,true),'Use OWNER/REPO')
  check(ref:match('^[%w_.%-]+$') and not ref:find('..',1,true),'Use a simple branch, tag or commit SHA')
  local address=check(computer.getBootAddress(),'No boot filesystem')
  local d=check(component.proxy(address),'Boot filesystem unavailable')
  local root=check(filesystem.get('/'),'No root filesystem')
  check(root.address==address and address~=computer.tmpAddress(),'OpenOS root must be the persistent boot disk')
  check(d.exists('/init.lua') and not d.isDirectory('/init.lua'),'Missing boot loader')
  check(not d.exists(recovery),'Recovery already exists: '..recovery)
  pcall(initUI)
  if not yes and not confirm(purge) then if ui.restore then pcall(ui.restore) end; print('Setup cancelled'); return false end
  check(not d.isReadOnly(),'Target disk is read-only')
  check(not d.exists(stage),'Previous installation stage exists. Inspect '..stage..' before retrying.')
  check(not d.exists(backup),'Previous backup exists. Preserve or move '..backup..' before retrying.')
  local addr=check(component.list('internet')(),'Internet Card not found')
  local card=component.proxy(addr)
  if card.isHttpEnabled then check(card.isHttpEnabled(),'HTTP disabled by server') end
  local base='https://raw.githubusercontent.com/'..repo..'/'..ref..'/'
  show('Preparing installation','Downloading manifest',0)
  local chunks={}
  fetch(card,base..'manifest.txt',65536,function(s) chunks[#chunks+1]=s end)
  local entries,total=parse(table.concat(chunks)); chunks=nil
  local free=d.spaceTotal()-d.spaceUsed()
  check(free>=total+16384,'Not enough free disk space for staging ('..(total+16384)..' bytes recommended)')
  show('Preparing installation',#entries..' files to install',0.03)
  mkdir(d,stage)
  for index,entry in ipairs(entries) do
    do
      local path=stage..'/'..entry.path
      mkdir(d,path:match('^(.*)/[^/]+$'))
      show('Installing WindDesk',string.format('File %d of %d',index,#entries),0.05+0.85*(index-1)/#entries)
      local result=withFile(d,path,'w',function(f)
        return fetch(card,base..entry.path,entry.size,function(s) check(d.write(f,s),'Disk write failed: '..path) end)
      end)
      check(result.size==entry.size and result.hash==entry.hash,'Download verification failed: '..entry.path)
      verify(d,path,entry)
    end
  end
  show('Finalizing installation','Preparing boot and recovery',0.92)
  mkdir(d,recovery)
  local journal={}
  local function change(a,b)
    move(d,a,b); journal[#journal+1]={a,b}
  end
  local ok,e=pcall(function()
    if d.exists(live) then change(live,recovery..'/WindDesk') end
    change(stage..'/WindDesk',live)
    change('/init.lua',recovery..'/init.lua')
    change(stage..'/init.lua','/init.lua')
    for _,path in ipairs({'/bin','/lib','/boot','/etc','/usr','/sbin','/autorun.lua'}) do
      if d.exists(path) then change(path,recovery..path) end
    end
  end)
  if not ok then
    local errors={}
    for j=#journal,1,-1 do
      local pair=journal[j]; local restored,why=pcall(move,d,pair[2],pair[1])
      if not restored then errors[#errors+1]=tostring(why) end
    end
    if #errors==0 then pcall(d.remove,recovery) end
    error(tostring(e)..(#errors>0 and '; rollback incomplete: '..table.concat(errors,'; ') or '; previous system restored'),0)
  end
  pcall(d.remove,stage)
  local warning
  if purge then
    show('Cleaning up','Removing previous system files',0.97)
    local cleaned,why=pcall(removeTree,d,recovery)
    if not cleaned then warning=tostring(why) end
  end
  show('Installation complete',warning and 'Some recovery files remain' or 'Restarting into WindDesk',1,'Restarting automatically...')
  computer.pullSignal(0.8)
  computer.shutdown(true)
  return true
end
local ok,result=pcall(main)
if not ok then
  show('Installation failed',tostring(result):sub(1,100),nil,'Inspect staging and recovery before retrying.')
  if ui.restore then pcall(ui.restore) end
  io.stderr:write('Installation failed: '..tostring(result)..'\n')
  return nil,result
end
return result
