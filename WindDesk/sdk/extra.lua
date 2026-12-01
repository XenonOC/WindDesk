local T=require('core.theme'); local U=require('core.text')
return function(G)
 local function attach(parent,child) return parent:addChild(child) end
 G.tableview={create=function(x,y,w,h,o)
  o=o or {}; local root=G.container.create(x,y,w,h); local columns=o.columns or {{title='Item',width=w}}
  local function row(values) local out={}; local used=0; for i,col in ipairs(columns) do local width=math.max(1,math.min(col.width or 10,w-used)); local s=U.cut(tostring(values[i] or ''),width); out[#out+1]=s..string.rep(' ',math.max(0,width-U.len(s))); used=used+width; if used>=w then break end end; return table.concat(out) end
  local titles={}; for i,c in ipairs(columns) do titles[i]=c.title end
  attach(root,G.label.create(1,1,w,1,{text=row(titles),bg=T.cardEdge,fg=T.accent})); local list=attach(root,G.listview.create(1,2,w,math.max(0,h-1),{count=o.count or function() return #(o.rows or {}) end,item=function(i) return row(o.row and o.row(i) or o.rows[i] or {}) end,onSelect=o.onSelect})); root.list=list; return root
 end}
 G.treeview={create=function(x,y,w,h,o)
  o=o or {}; local open,flat={},{}; local list
  local function rebuild()
   flat={}; local function walk(items,depth) if depth>16 then return end; for _,v in ipairs(items or {}) do if #flat>=4096 then return end; flat[#flat+1]={node=v,depth=depth}; if open[v] then walk(v.children,depth+1) end end end; walk(o.nodes,0)
   if list then list.selected=0; list.offset=U.clamp(list.offset,0,math.max(0,#flat-list.h)); list:invalidate() end
  end
  rebuild(); list=G.listview.create(x,y,w,h,{count=function() return #flat end,item=function(i) local v=flat[i]; if not v then return '' end; return string.rep(' ',v.depth*2)..(v.node.children and (open[v.node] and '- ' or '+ ') or '  ')..tostring(v.node.text or '') end,onSelect=function(_,i) local v=flat[i]; if not v then return end; if v.node.children then open[v.node]=not open[v.node]; rebuild() end; if o.onSelect then o.onSelect(v.node) end end}); return list
 end}
 G.tabs={create=function(x,y,w,h,o)
  o=o or {}; local root=G.container.create(x,y,w,h); local tabs=o.tabs or {}; local buttons={}; local body=attach(root,G.container.create(1,3,w,math.max(0,h-2))); local current
  function root:select(i) if not tabs[i] then return end; current=i; for j,b in ipairs(buttons) do b.selected=j==i; b:invalidate() end; body:clear(); if tabs[i].build then tabs[i].build(body) end; if o.onChange then o.onChange(i) end end
  local ww=math.max(1,math.floor(w/math.max(1,#tabs))); for i,v in ipairs(tabs) do local j=i; buttons[i]=attach(root,G.button.create((i-1)*ww+1,1,ww,2,{text=v.title,onClick=function() root:select(j) end})) end
  root:select(o.value or 1); root.body=body; return root
 end}
 G.radio={create=function(x,y,w,h,o)
  o=o or {}; local root=G.container.create(x,y,w,h); root.value=o.value or 1; local buttons={}
  local function select(i) root.value=i; for j,b in ipairs(buttons) do b:setText((j==i and '(*) ' or '( ) ')..o.items[j]); b.selected=j==i end; if o.onChange then o.onChange(root,i) end end
  for i,s in ipairs(o.items or {}) do local j=i; buttons[i]=attach(root,G.button.create(1,i,w,1,{text=(root.value==i and '(*) ' or '( ) ')..s,align='left',selected=root.value==i,onClick=function() select(j) end})) end; return root
 end}
 G.menubar={create=function(x,y,w,h,o)
  local root=G.container.create(x,y,w,h); local pos=1; for _,menu in ipairs(o or {}) do local m=menu; local width=math.min(w-pos+1,U.len(m.title)+4); if width<1 then break end; attach(root,G.button.create(pos,1,width,h,{text=m.title,onClick=function(n) local a=n.app; a.os:context(a.win.x+n.bounds.x,a.win.y+n.bounds.y+n.h,m.items) end})); pos=pos+width end; return root
 end}
 G.stepper={create=function(x,y,w,h,o)
  o=o or {}; local root=G.container.create(x,y,w,h); root.value=o.value or 0; local label=attach(root,G.label.create(4,1,math.max(1,w-6),1,tostring(root.value)))
  local function step(delta) local n=U.clamp(root.value+delta*(o.step or 1),o.min or 0,o.max or 100); if o.onChange and o.onChange(root,n)==false then return end; root.value=n; label:setText(tostring(n)) end
  attach(root,G.button.create(1,1,3,1,{text='-',onClick=function() step(-1) end})); attach(root,G.button.create(math.max(4,w-2),1,3,1,{text='+',onClick=function() step(1) end})); return root
 end}
 G.colorpicker={create=function(x,y,w,h,o)
  o=o or {}; local root=G.container.create(x,y,w,h); local size=math.max(1,math.floor(w/math.max(1,#(o.colors or {})))); for i,c in ipairs(o.colors or {}) do local color=c; attach(root,G.button.create((i-1)*size+1,1,math.max(1,size-1),h,{bg=color,text='',onClick=function() root.value=color; if o.onChange then o.onChange(root,color) end end})) end; return root
 end}
 G.imageview={create=function(x,y,w,h,surface) return G.canvas.create(x,y,w,h,{onDraw=function(_,r,xx,yy) surface:draw(r,xx,yy) end}) end}
 G.dialog={info=function(os,title,message,onClose) return G.window.create(os,{title=title,width=math.min(60,os.w),height=12,minWidth=28,minHeight=9,icon='about'},function(a) a:addChild(G.label.create(2,2,a.win.w-5,1,tostring(message))); a:addChild(G.button.create(2,5,12,2,{text=os:tr('OK'),onClick=function() os:close(a.win); if onClose then onClose() end end})) end) end}
 G.graphics=require('core.graphics'); G.version='1.1'
end
