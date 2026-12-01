local boot=component.proxy(assert(computer.getBootAddress(),'No boot filesystem'))
local function read(p)
  local h,e=boot.open(p,'r'); if not h then return nil,e end
  local ok,data=pcall(function() local parts={}; while true do local c,err=boot.read(h,4096); if not c then if err then error(err) end; break end; if c=='' then break end; parts[#parts+1]=c end; return table.concat(parts) end)
  boot.close(h); if not ok then return nil,data end; return data
end
local loader=assert(load(assert(read('/WindDesk/loader.lua')),'@WindDesk/loader.lua'))()
local import=loader(read,'/WindDesk/'); local hw=import('platform.oc').new(component,computer,unicode)
local ok,err=pcall(function() import('main')(hw) end); hw.restore()
if not ok then error(err) end
computer.shutdown()
