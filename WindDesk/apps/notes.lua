local T=require('core.theme'); local U=require('core.text'); local W=require('core.widgets')
local M={id='notes',title='Notepad',icon='[N]',w=56,h=18,minw=34,minh=10}
local LIMIT=16384
function M.create(os,w,arg)
  local a={lines={{}},row=1,col=1,top=1,left=1,dirty=false,status='New document',path=nil}
  local fs=os.hw.fs
  local function fromString(s)
    a.lines={}; for _,line in ipairs(W.split(s:gsub('\r\n','\n'):gsub('\r','\n'):gsub('\t','    '))) do if #a.lines>=1024 then break end; a.lines[#a.lines+1]=U.cells(line) end
    a.row,a.col,a.top,a.left=1,1,1,1; a.count=#a.lines-1; for _,line in ipairs(a.lines) do for _,c in ipairs(line) do a.count=a.count+#c end end
  end
  fromString(arg and type(arg.text)=='string' and arg.text:sub(1,LIMIT) or '')
  if arg and arg.path then local s,err=fs.read(arg.path,LIMIT); if s and not s:find('[%z\1-\8\11\12\14-\31]') and select(2,s:gsub('\n',''))<1024 then fromString(s); a.path=require('core.path').user(arg.path) and require('core.path').clean(arg.path)==arg.path and arg.path or nil; a.original=a.path and s or nil; a.status=arg.path else a.status=tostring(err or 'Binary file or too many lines') end end
  function a:ensure()
    local ww,hh=w.w-2,w.h-2; self.row=U.clamp(self.row,1,#self.lines); self.col=U.clamp(self.col,1,#self.lines[self.row]+1)
    self.top=math.max(1,math.min(self.top,self.row)); if self.row>=self.top+hh-3 then self.top=self.row-hh+4 end
    self.left=math.max(1,math.min(self.left,self.col)); if self.col>=self.left+ww-2 then self.left=self.col-ww+3 end
  end
  function a:save()
    local lines={}; for i,line in ipairs(self.lines) do lines[i]=table.concat(line) end; local s=table.concat(lines,'\n')
    if #s>LIMIT then self.status='Document too large'; return end
    local ok,err=fs.mkdir('/WindDeskData/Notes'); if not ok then self.status=tostring(err); return end
    local p=self.path
    if not p then local i=1; repeat p='/WindDeskData/Notes/note-'..i..'.txt'; i=i+1 until not fs.exists(p) or i>10001; if fs.exists(p) then self.status='Too many notes'; return end end
    if self.path then local current,why=fs.read(p,LIMIT); if current~=self.original then self.status='File changed elsewhere; save as new note'; self.path=nil; self.original=nil; return end end
    ok,err=fs.write(p,s); if ok then self.path=p; self.original=s; self.dirty=false; self.confirmClose=false; self.status='Saved '..p; os:notify('Note saved') else self.status='Save failed: '..tostring(err) end
  end
  function a:insert(c)
    if self.count+#c>LIMIT then self.status='Document limit reached'; return false end
    local line=self.lines[self.row]
    if c=='\n' and #self.lines>=1024 then self.status='Line limit reached'; return false end
    if c=='\n' then local tail={}; for i=self.col,#line do tail[#tail+1]=line[i] end; for i=#line,self.col,-1 do line[i]=nil end; table.insert(self.lines,self.row+1,tail); self.row=self.row+1; self.col=1
    else table.insert(line,self.col,c); self.col=self.col+1 end
    self.count=self.count+#c; self.dirty=true; self.confirmClose=false; return true
  end
  function a:key(char,key)
    local line=self.lines[self.row]; local col=self.col
    if key==60 then self:save()
    elseif key==14 then
      if col>1 then self.count=self.count-#table.remove(line,col-1); self.col=col-1; self.dirty=true
      elseif self.row>1 then local prev=self.lines[self.row-1]; self.col=#prev+1; for _,c in ipairs(line) do prev[#prev+1]=c end; table.remove(self.lines,self.row); self.row=self.row-1; self.count=self.count-1; self.dirty=true end
    elseif key==211 then if col<=#line then self.count=self.count-#table.remove(line,col); self.dirty=true elseif self.row<#self.lines then for _,c in ipairs(self.lines[self.row+1]) do line[#line+1]=c end; table.remove(self.lines,self.row+1); self.count=self.count-1; self.dirty=true end
    elseif key==28 then self:insert('\n') elseif key==203 then self.col=col-1 elseif key==205 then self.col=col+1 elseif key==200 then self.row=self.row-1 elseif key==208 then self.row=self.row+1 elseif key==199 then self.col=1 elseif key==207 then self.col=#line+1
    else local c=U.encode(char); if c then self:insert(U.cells(c)[1] or '?') end end; self:ensure()
  end
  function a:paste(s) if type(s)~='string' then return end; s=s:sub(1,LIMIT):gsub('\r\n','\n'):gsub('\r','\n'):gsub('\t','    '); for i,line in ipairs(W.split(s)) do if i>1 and not self:insert('\n') then break end; for _,c in ipairs(U.cells(line)) do if not self:insert(c) then self:ensure(); return end end end; self:ensure() end
  function a:resize() self:ensure() end
  function a:close() if self.dirty and not self.confirmClose then self.confirmClose=true; self.status='Unsaved! Close again to discard or F2 save'; os:windowDamage(w); return false end; return true end
  function a:pointer(n,x,y,b,ww,hh) if n=='touch' then if y==0 and x<10 then self:save() elseif y>=1 and y<hh-2 then self.row=math.min(#self.lines,self.top+y-1); self.col=self.left+math.max(0,x-1); self:ensure() end elseif n=='scroll' then self.top=U.clamp(self.top-b,1,#self.lines) end end
  function a:draw(r,y,x,yy,ww,hh)
    W.button(r,x,yy,10,'Save F2'); r:write(x+12,yy,self.dirty and '* Unsaved' or 'Notepad',T.window,T.muted,ww-12)
    local i=y-yy-1+self.top
    if y>yy and y<yy+hh-2 then r:fill(x,y,ww,1,T.input,T.text); local line=self.lines[i]; if line then r:write(x+1,y,table.concat(line,'',self.left,math.min(#line,self.left+ww-3)),T.input,T.text,ww-2) end
      if i==self.row and os.active==w and self.col>=self.left and self.col<self.left+ww-2 then r:write(x+1+self.col-self.left,y,(line and line[self.col]) or ' ',T.accentDark,T.accent) end end
    r:write(x+1,yy+hh-2,self.status,T.window,T.muted,ww-2); r:write(x+1,yy+hh-1,string.format('Ln %d  Col %d  |  %d bytes',self.row,self.col,self.count),T.window,T.accent,ww-2)
  end
  return a
end
return M
