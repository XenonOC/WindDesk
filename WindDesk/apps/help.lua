local L=require('core.listview'); local M={id='help',title='Help Center',icon='[?]',w=70,h=22,minw=36,minh=12}
function M.create(os,w) local topics={
 {'Desktop','Double click to open icons. Drag to move; position saves on release. Right click opens its context menu.'},
 {'Windows','Drag the title bar; drag bottom-right corner to resize. Buttons minimize, maximize, close.'},
 {'Start','Click the blue Windows-style icon or Win key. Type to search; Enter opens first match. Prev / Next browse pages.'},
 {'Explorer','F1 open, F2 up, F3 copy, F4 paste, F5 new folder, F6 rename, F7 recycle, F8 location. F9 cut, F10 filter, End properties.'},
 {'Registry','Navigate HKEY roots. Open/Edit values, New key/value, Delete, Go to, Export. Confirm destructive actions.'},
 {'Notes','F2 saves; unsaved close needs a second confirmation. New notes are saved in Notes.'},
 {'Paint','Click palette and canvas. F2 saves. Right click erases a pixel.'},
 {'Recovery','Registry uses .tmp and .bak on save. If interrupted, inspect them before manual restoration. Recycle retains originals.'},
 {'Limits','App callbacks are cooperative. No Windows binaries, account isolation, preemptive scheduling, or full native drivers.'}
 }; local details=false; return L.new(os,w,{title='Help Center',header='Select a topic',rows=function() local out={}; for _,t in ipairs(topics) do out[#out+1]={label=t[1],detail=t[2]} end; return out end,actions={{'Read',function(a,r) if r then os:open('notes',{text=r.label..'\n\n'..r.detail}) end end},{'About',function() os:open('about') end}}}) end
return M
