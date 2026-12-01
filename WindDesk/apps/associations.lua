local L=require('core.listview'); local M={id='associations',title='Default Apps',icon='[A]',w=62,h=20,minw=34,minh=11}
function M.create(os,w)
 local function change(a,ext,initial) a:prompt('Application ID (see Start search)',initial or 'notes',function(id) if not os:findApp(id) then a.status='Unknown app'; return end; if not ext:match('^%.[%w_%-]+$') then a.status='Invalid extension'; return end; os:commit(function(r) return r:set('HKCR/'..ext,'OpenWith','REG_SZ',id) end); a:refresh() end) end
 return L.new(os,w,{title='Default applications',header='Extension             Open with',rows=function() local out={};for _,k in ipairs(os.registry:children('HKCR')) do local ext=k:match('([^/]+)$');local app=os.registry:get(k,'OpenWith'); if app then out[#out+1]={ext=ext,app=app,label=ext..'   ->   '..tostring(app)} end end;return out end,actions={{'Change',function(a,r) if r then change(a,r.ext,r.app) end end},{'New',function(a) a:prompt('Extension (example .cfg)','.',function(ext) change(a,ext) end) end},{'Refresh',function(a) a:refresh() end}}})
end
return M
