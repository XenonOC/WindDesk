local U=require('core.text'); local Session=require('core.session'); local Accounts=require('core.accounts')
return function(hw)
 U.charWidth=hw.charWidth; U.allowWide=false
 local Desktop,apps,store
 Session.splash(hw,4,function(step)
  Desktop=require('core.desktop'); step(1,'Loading compositor')
  apps=require('apps.registry'); step(2,'Loading application catalog')
  local e; store,e=Accounts.new(hw.fs); assert(store,e); step(3,'Checking local profiles')
  step(4,'Ready')
 end)
 local desktop
 repeat
  U.allowWide=false; local profile=Session.select(hw,store); local session=store:session(profile,hw)
  desktop=Desktop.new(session,apps); Session.welcome(hw,profile.name,desktop:tr('Welcome'))
  for _,a in ipairs(apps) do if desktop.registry:get('HKCU/Software/WindDesk/Run',a.id,false)==true then desktop:open(a.id) end end
  desktop:notify(desktop:tr('Welcome')..', '..profile.name); desktop:run()
 until not desktop.signingOut
 return desktop
end
