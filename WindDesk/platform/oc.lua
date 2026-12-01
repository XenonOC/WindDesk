local M={}
local P=require("core.path")
local function must(v,err) if v==nil or v==false then error(err or 'Device operation failed',2) end; return v end
local function makeFS(dev,openos)
  local fs={}
  function fs.exists(p) return not not dev.exists(p) end
  function fs.mkdir(p)
    if p=='/' then return true end
    if fs.exists(p) then if dev.isDirectory(p) then return true end; return nil,'Not a directory: '..p end
    local parent=p:match('^(.*)/[^/]+$'); if parent and parent~='' then local ok,err=fs.mkdir(parent); if not ok then return nil,err end end
    return dev.makeDirectory(p)
  end
  function fs.list(p)
    local ok,items,err=pcall(dev.list,p); if not ok then return nil,items end; if not items then return nil,err end
    local result={}; local function add(name) if #result>=2048 then error("Directory exceeds 2048 entries") end; local isdir=name:sub(-1)=='/'; name=name:gsub('/$',''); if name~='' and name~='.' and name~='..' then result[#result+1]={name=name,dir=isdir or not not dev.isDirectory(p:gsub('/$','')..'/'..name)} end end
    local good,why=pcall(function() if type(items)=='table' then for _,n in ipairs(items) do add(n) end else for n in items do add(n);  end end end)
    if not good then return nil,why end; table.sort(result,function(a,b) if a.dir~=b.dir then return a.dir end; return a.name:lower()<b.name:lower() end); return result
  end
  local function close(h) if openos then return h:close() else return dev.close(h) end end
  local function read(h,n) if openos then return h:read(n) else return dev.read(h,n) end end
  local function write(h,s) if openos then return h:write(s) else return dev.write(h,s) end end
  function fs.read(p,limit)
    limit=limit or 16384; local h,err=dev.open(p,openos and 'rb' or 'r'); if not h then return nil,err end
    local ok,out=pcall(function() local chunks,n={},0; while true do local c,e=read(h,math.min(2048,limit-n+1)); if not c then if e then error(e) end; break end; if #c==0 then break end; n=n+#c; if n>limit then error('File exceeds '..limit..' bytes') end; chunks[#chunks+1]=c end; return table.concat(chunks) end)
    local closed,closeResult,closeErr=pcall(close,h); if not ok then return nil,out elseif not closed or closeResult==false or closeErr then return nil,closeErr or closeResult end; return out
  end
  function fs.write(p,s)
    if P.clean(p)~=p or not P.inside(p,'/WindDeskData') or p=='/WindDeskData' then return nil,'Write outside data directory' end
    local tmp,backup=p..'.tmp',p..'.bak'; if fs.exists(tmp) or fs.exists(backup) then return nil,'Recovery file exists: inspect .tmp/.bak' end
    local h,err=dev.open(tmp,openos and 'wb' or 'w'); if not h then return nil,err end
    local ok,why=pcall(function() for i=1,#s,2048 do must(write(h,s:sub(i,i+2047))) end end)
    local closed,ret,e=pcall(close,h); if not ok or not closed or ret==false or e then dev.remove(tmp); return nil,why or e or ret end
    local had=fs.exists(p); if had then local moved,reason=dev.rename(p,backup); if not moved then dev.remove(tmp); return nil,reason end end
    local moved,reason=dev.rename(tmp,p); if not moved then if had then dev.rename(backup,p) end; return nil,reason or 'Rename failed; recovery file retained' end
    if had then dev.remove(backup) end; return true
  end
  fs.isDirectory=function(p) return not not dev.isDirectory(p) end
  fs.size=function(p) return dev.size(p) end
  fs.rename=function(a,b) if P.clean(a)~=a or P.clean(b)~=b or not P.inside(a,'/WindDeskData') or not P.inside(b,'/WindDeskData') or a=='/WindDeskData' or b=='/WindDeskData' or fs.exists(b) then return nil,'Protected path or destination exists' end; return dev.rename(a,b) end
  fs.remove=function(p) if P.clean(p)~=p or not P.inside(p,'/WindDeskData') or p=='/WindDeskData' then return nil,'Protected path' end; return dev.remove(p) end
  function fs.copyFile(a,b,yieldFn)
    if P.clean(a)~=a or P.clean(b)~=b or not P.inside(b,'/WindDeskData') or fs.exists(b) then return nil,'Invalid destination' end
    local source,e=dev.open(a,openos and 'rb' or 'r'); if not source then return nil,e end
    local dest,err=dev.open(b,openos and 'wb' or 'w'); if not dest then pcall(close,source); return nil,err end
    local ok,why=pcall(function() while true do local s,e=read(source,4096); if not s then if e then error(e) end; break end; if #s==0 then break end; must(write(dest,s)); if yieldFn then yieldFn() end end end)
    local aok,ar,ae=pcall(close,source); local bok,br,be=pcall(close,dest)
    if not ok or not aok or not bok or ar==false or br==false or ae or be then pcall(dev.remove,b); return nil,why or ae or be or 'Close failed' end
    return true
  end
  return fs
end
function M.new(component,computer,unicode,openosFS,event)
  local gpuAddress=component.list('gpu')(); assert(gpuAddress,'GPU not found'); local gpu=component.proxy(gpuAddress)
  local screen=gpu.getScreen()
  if not screen then
    screen=component.list('screen')(); assert(screen,'Screen not found')
    local ok,result,why=pcall(gpu.bind,screen)
    if gpu.getScreen()~=screen then error('GPU.bind: '..tostring(ok and (why or result) or result),2) end
  end
  local oldW,oldH=gpu.getResolution(); local oldDepth=gpu.getDepth(); local oldBG,oldBGP=gpu.getBackground(); local oldFG,oldFGP=gpu.getForeground()
  local oldVW,oldVH; if gpu.getViewport then oldVW,oldVH=gpu.getViewport() end
  local function restoreMode()
    if oldDepth and gpu.getDepth()~=oldDepth then pcall(gpu.setDepth,oldDepth) end
    local w,h=gpu.getResolution(); if w~=oldW or h~=oldH then pcall(gpu.setResolution,oldW,oldH) end
    if oldVW and gpu.setViewport then pcall(gpu.setViewport,oldVW,oldVH) end
    pcall(gpu.setBackground,oldBG,oldBGP); pcall(gpu.setForeground,oldFG,oldFGP)
  end
  local function changeMode(name,getter,setter,a,b)
    local function matches()
      local ok,x,y=pcall(getter)
      return ok and x==a and (b==nil or y==b),x,y
    end
    if matches() then return true end
    local ok,result,reason
    if b==nil then ok,result,reason=pcall(setter,a) else ok,result,reason=pcall(setter,a,b) end
    local same,x,y=matches()
    if same then return true end
    return nil,name..'('..a..(b and (','..b) or '')..'): '..tostring(ok and (reason or result) or result)..'; actual '..tostring(x)..(b and ('x'..tostring(y)) or '')
  end
  local dev=openosFS or component.proxy(assert(computer.getBootAddress(),'No boot disk'))
  local fs=makeFS(dev,openosFS~=nil)
  local warnings={}
  local ok,err=pcall(function()
    local depth=gpu.maxDepth()
    local good,why=changeMode('GPU.setDepth',gpu.getDepth,gpu.setDepth,depth)
    if not good then
      warnings[#warnings+1]=why
      local actual=gpu.getDepth()
      if actual~=1 and actual~=4 and actual~=8 then error(why,0) end
    end
    local mw,mh=gpu.maxResolution(); local width,height=math.min(mw,160),math.min(mh,50)
    if computer.totalMemory and computer.totalMemory()<2097152 then width,height=math.min(mw,100),math.min(mh,32) end
    if width<40 or height<16 then error('Requires GPU and screen capable of 40x16; maximum '..mw..'x'..mh,0) end
    local cw,ch=gpu.getResolution()
    local candidates={{width,height},{math.min(width,80),math.min(height,25)},{math.min(width,50),math.min(height,16)},{40,16},{cw,ch}}
    local seen={}; local selected=false
    for _,mode in ipairs(candidates) do
      local w,h=mode[1],mode[2]; local key=w..'x'..h
      if not seen[key] and w>=40 and h>=16 and w<=width and h<=height then
        seen[key]=true
        local success,reason=changeMode('GPU.setResolution',gpu.getResolution,gpu.setResolution,w,h)
        if success and gpu.getViewport and gpu.setViewport then
          success,reason=changeMode('GPU.setViewport',gpu.getViewport,gpu.setViewport,w,h)
        end
        if success then selected=true; break end
        warnings[#warnings+1]=reason
      end
    end
    if not selected then error(table.concat(warnings,'; '),0) end
  end)
  if not ok then pcall(restoreMode); error('WindDesk display initialization: '..tostring(err),2) end
  local hw={screen=screen,fs=fs,displayWarnings=warnings}
  hw.resolution=function() return gpu.getResolution() end
  hw.background=function(v) must(gpu.setBackground(v)) end
  hw.foreground=function(v) must(gpu.setForeground(v)) end
  hw.set=function(x,y,s) must(gpu.set(x,y,s)) end
  hw.clock=computer.uptime; hw.pull=event and event.pull or computer.pullSignal
  hw.memory=function() return computer.totalMemory(),computer.freeMemory() end
  hw.keyboard=function(addr) local list=component.invoke(screen,'getKeyboards'); for _,k in ipairs(list or {}) do if k==addr then return true end end; return false end
  hw.devices=function() local out={}; for address,kind in component.list() do if #out>=256 then break end; out[#out+1]={address=address,type=kind} end; table.sort(out,function(a,b) return a.type==b.type and a.address<b.address or a.type<b.type end); return out end
  hw.disks=function() local out={}; if openosFS and openosFS.mounts then for proxy,p in openosFS.mounts() do if #out>=64 then break end; local ok,used,total=pcall(function() return proxy.spaceUsed(),proxy.spaceTotal() end); if ok and type(used)=='number' and type(total)=='number' then out[#out+1]={path=p,used=used,total=total} end end else local ok,used,total=pcall(function() return dev.spaceUsed(),dev.spaceTotal() end); if ok then out[1]={path='/',used=used,total=total} end end; return out end
  hw.internetRequest=function(url)
    local addr=component.list('internet')(); if not addr then return nil,'Internet Card not found' end
    local card=component.proxy(addr); if card.isHttpEnabled and not card.isHttpEnabled() then return nil,'HTTP disabled by server' end
    return card.request(url)
  end
  hw.wallTime=function()
    if not computer.tmpAddress then return nil end
    local addr=computer.tmpAddress(); if not addr then return nil end
    local tmp=component.proxy(addr); if not tmp or not tmp.lastModified then return nil end
    local path='/winddesk-clock-'..tostring(computer.address and computer.address() or 'local'):gsub('[^%w%-]','')
    if tmp.exists(path) then return nil end
    local handle=tmp.open(path,'w'); if not handle then return nil end
    local ok,value=pcall(function()
      must(tmp.write(handle,'T')); tmp.close(handle); handle=nil
      local stamp=tmp.lastModified(path); if type(stamp)=='number' then return math.floor(stamp/1000) end
    end)
    if handle then pcall(tmp.close,handle) end; pcall(tmp.remove,path)
    if ok then return value end
  end
  hw.charWidth=unicode and unicode.wlen
  hw.restore=function() pcall(restoreMode); pcall(gpu.fill,1,1,oldW,oldH,' ') end
  return hw
end
M.makeFS=makeFS
return M
