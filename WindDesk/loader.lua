return function(read,root)
  local loaded,loading={},{}; local env=setmetatable({},{__index=_G})
  local function import(name)
    assert(type(name)=='string' and name:match('^[%w_%.]+$') and not name:find('..',1,true) and name:sub(1,1)~='.' and name:sub(-1)~='.', 'Invalid module name')
    if loaded[name]~=nil then return loaded[name] end
    assert(not loading[name],'Circular import: '..name); loading[name]=true
    local ok,value=pcall(function()
      local path=root..name:gsub('%.','/')..'.lua'; local source,err=read(path); assert(source,err or path)
      local fn,why=load(source,'@'..path,'t',env); assert(fn,why); return fn()
    end)
    loading[name]=nil; if not ok then error(value,2) end; if value==nil then value=true end; loaded[name]=value; return value
  end
  env.require=import; return import
end
