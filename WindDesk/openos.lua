local component=require('component'); local computer=require('computer'); local unicode=require('unicode'); local fs=require('filesystem'); local event=require('event')
local function read(p) local f,e=io.open(p,'rb'); if not f then return nil,e end; local ok,s=pcall(f.read,f,'*a'); f:close(); if not ok then return nil,s end; return s end
local loader=assert(load(assert(read('/WindDesk/loader.lua')),'@WindDesk/loader.lua'))()
local import=loader(read,'/WindDesk/'); local hw=import('platform.oc').new(component,computer,unicode,fs,event)
local ok,err=pcall(function() import('main')(hw) end); hw.restore(); if not ok then io.stderr:write(tostring(err)..'\n') end
