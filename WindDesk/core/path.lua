local P={}
function P.clean(p)
  if type(p)~='string' or p:sub(1,1)~='/' or #p>512 or p:find('[%c\\]') then return nil,'Invalid absolute path' end
  local a={}; for s in p:gmatch('[^/]+') do if s=='..' then if #a==0 then return nil,'Above root' end; table.remove(a) elseif s~='.' then a[#a+1]=s end end
  return '/'..table.concat(a,'/')
end
function P.join(p,n) if type(n)~='string' or n=='' or n=='.' or n=='..' or n:find('[/\\%c]') or #n>100 then return nil,'Invalid name' end; return P.clean(p..'/'..n) end
function P.parent(p) return p=='/' and '/' or ((p:match('^(.*)/[^/]+$') or ''):gsub('^$','/')) end
function P.name(p) return p:match('([^/]+)$') or '/' end
function P.inside(p,root) return type(p)=='string' and (p==root or (root=='/' and p:sub(1,1)=='/') or p:sub(1,#root+1)==root..'/') end
function P.user(p) for _,root in ipairs({'/WindDeskData/Files','/WindDeskData/Notes','/WindDeskData/Desktop'}) do if p~=root and P.inside(p,root) then return true end end; return false end
return P
