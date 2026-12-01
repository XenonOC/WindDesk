local M={languages={{'en','English'},{'ru','Русский'},{'es','Español'},{'de','Deutsch'},{'zh','Chinese / 简体中文'},{'uk','Українська'}}}
function M.load(code)
 for _,v in ipairs(M.languages) do if v[1]==code then if code=='en' then return {},code end; local ok,data=pcall(require,'locales.'..code); if ok and type(data)=='table' then return data,code end end end
 return {},'en'
end
function M.tr(os,key) return os and os.locale and os.locale[key] or key end
return M
