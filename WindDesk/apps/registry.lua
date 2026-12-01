local catalog={
 {'files','Explorer','folder',68,23,34,12},{'notes','Notepad','note',56,18,34,10},{'calc','Calculator','calc',34,13,28,11},
 {'settings','Settings','settings',104,36,36,12},{'monitor','Task Manager','monitor',54,19,34,11},{'regedit','Registry Editor','regedit',75,24,36,12},
 {'recycle','Recycle Bin','recycle',60,19,34,11},{'search','File Search','search',66,22,34,12},
 {'terminal','Terminal','terminal',66,22,34,12},{'paint','Paint','paint',52,22,34,12},{'hex','Hex Viewer','hex',70,22,36,11},
 {'datetime','Date & Time','clock',76,25,34,12},{'calendar','Calendar','calendar',42,16,32,12},{'events','Event Viewer','events',64,19,34,11},{'startup','Startup Apps','startup',58,20,34,11},
 {'properties','Properties','properties',56,17,32,11},{'about','System Information','about',62,19,34,11},{'help','Help Center','help',70,22,36,12},
 {'services','Services','services',66,19,36,11},{'associations','Default Apps','associations',62,20,34,11},{'devices','Device Manager','devices',72,22,36,11},{'disks','Disk Usage','disks',64,20,34,11},{'clock','Clock & Stopwatch','clock',38,13,30,10},{'apps','All Apps','apps',84,30,34,12},{'sdkdemo','WindGUI Gallery','apps',72,26,36,12},{'studio','UI Studio','paint',92,32,36,12}}
local out={}; for _,d in ipairs(catalog) do local id=d[1]; out[#out+1]={id=id,title=d[2],icon=d[3],w=d[4],h=d[5],minw=d[6],minh=d[7],create=function(os,w,arg) return require('apps.'..id).create(os,w,arg) end} end
return out
