local T=require('core.theme'); local W=require('core.widgets'); local U=require('core.text')
local M={id='calc',title='Calculator',icon='[C]',w=34,h=13,minw=28,minh=11}
function M.eval(s)
  assert(#s<=128,'Expression too long'); local i=1
  local function ws() while s:sub(i,i):match('%s') do i=i+1 end end
  local function take(c) ws(); if s:sub(i,i)==c then i=i+1; return true end end
  local expr
  local function factor(depth)
    assert(depth<32,'Too deeply nested'); if take('+') then return factor(depth+1) elseif take('-') then return -factor(depth+1) elseif take('(') then local v=expr(depth+1); assert(take(')'),'Missing )'); return v end
    ws(); local a=s:sub(i):match('^%d*%.?%d+'); assert(a,'Expected number'); i=i+#a; return tonumber(a)
  end
  local function term(d) local v=factor(d); while true do if take('*') then v=v*factor(d) elseif take('/') then local n=factor(d); assert(n~=0,'Division by zero'); v=v/n else return v end end end
  expr=function(d) local v=term(d); while true do if take('+') then v=v+term(d) elseif take('-') then v=v-term(d) else return v end end end
  local v=expr(0); ws(); assert(i>#s,'Unexpected input'); assert(v==v and math.abs(v)<math.huge,'Overflow'); return v
end
function M.create(os,w)
 local G=require('WindGUI'); local a=G.window.attach(os,w); a.s=''; a.result='0'; a.keys={{'7','8','9','/'},{'4','5','6','*'},{'1','2','3','-'},{'0','.','=','+'},{'AC','(',')','<'}}
 function a:press(c)
  if c=='=' then local ok,v=pcall(M.eval,self.s); self.result=ok and string.format('%.12g',v) or tostring(v):gsub('^.-:%d+: ','') elseif c=='AC' then self.s=''; self.result='0' elseif c=='<' then self.s=self.s:sub(1,-2) elseif #self.s<128 then self.s=self.s..c end
  if self.expr then self.expr:setText(self.s:sub(-self.width)); self.answer:setText(self.result) end
 end
 function a:onKey(ch,key) if key==28 and not self.focused then self:press('='); return true elseif key==14 then self:press('<'); return true elseif key==1 then self:press('AC'); return true else local c=U.encode(ch); if c and c:match('^[0-9%+%-%*/%.%(%)=]$') then self:press(c); return true end end end
 function a:onLayout(ww,hh)
  self.root:clear(); self.expr=self:addChild(G.label.create(2,1,ww-2,1,{text=self.s:sub(-ww),fg=T.muted})); self.answer=self:addChild(G.label.create(2,2,ww-2,1,{text=self.result,fg=T.accent})); local col=math.floor((ww-2)/4); local height=hh>=14 and 2 or 1
  for i,row in ipairs(self.keys) do for j,k in ipairs(row) do local key=k; self:addChild(G.button.create(2+(j-1)*col,4+(i-1)*height,col-1,height,{text=k,accent=k=='=',onClick=function() self:press(key) end})) end end
 end
 a:prepare(); return a
end
return M
