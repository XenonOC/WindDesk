local L=require('core.listview'); local P=require('core.path'); local M={id='terminal',title='Terminal',icon='[>]',w=66,h=22,minw=34,minh=12}
function M.create(os,w)
 local path='/WindDeskData/Files'; local lines={}; local fs=os.hw.fs; local function add(s) for line in (tostring(s)..'\n'):gmatch('(.-)\n') do lines[#lines+1]={label=line}; if #lines>100 then table.remove(lines,1) end end end
 add('WindDesk command console. Type help.'); local a
 local function command(a)
  a:prompt('Command | '..path,'',function(line)
    local c,arg=line:match('^(%S+)%s*(.-)%s*$'); if not c then return end; add('> '..line); c=c:lower()
    local function resolve(p) return P.clean(p:sub(1,1)=='/' and p or path..'/'..p) end
    if c=='help' then add('help, pwd, cd PATH, ls [PATH], cat PATH, mkdir NAME, open PATH, apps, run ID, mem, clear')
    elseif c=='pwd' then add(path) elseif c=='clear' then lines={}
    elseif c=='cd' then local p=resolve(arg); if p and fs.isDirectory(p) then path=p else add('Not a directory') end
    elseif c=='ls' then local p=arg=='' and path or resolve(arg); local list,e;if p then list,e=fs.list(p=='/' and '/' or p..'/') end; if list then for _,v in ipairs(list) do add((v.dir and '[D] ' or '')..v.name) end else add(e or 'Invalid path') end
    elseif c=='cat' then local p=resolve(arg); local s,e;if p then s,e=fs.read(p,4096) end; add(s and s:gsub('[%z\1-\8\11\12\14-\31]','?') or e or 'Invalid path')
    elseif c=='mkdir' then local p=resolve(arg); local ok,e;if p then ok,e=os.fileops:mkdir(p) end; add(ok and 'OK' or e or 'Invalid path')
    elseif c=='open' then local p=resolve(arg); if p then os:openPath(p) end
    elseif c=='apps' then for _,d in ipairs(os.apps) do add(d.id..'  '..d.title) end elseif c=='run' then os:open(arg)
    elseif c=='mem' then local total,free=os.hw.memory(); add(string.format('%d / %d bytes free',free,total)) else add('Unknown command') end
    a:refresh(); a.selected=#lines; a:ensure()
  end)
 end
 a=L.new(os,w,{title='Terminal',header='Built-in commands (no arbitrary Lua execution)',rows=function() return lines end,actions={{'Command',command},{'Clear',function(a) lines={}; a:refresh() end}}}); return a
end
return M
