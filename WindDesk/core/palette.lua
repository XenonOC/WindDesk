local T=require('core.theme'); local dark={}; for k,v in pairs(T) do dark[k]=v end
local light={card=0xFFFFFF,cardEdge=0xDCE3EB,switchOff=0x9BA8B8,sidebar=0xEDF1F7,task=0xE9EFF7,taskEdge=0xBBCADB,window=0xF5F7FC,title=0xE5EBF5,inactive=0xE9EDF4,border=0x698BAC,mutedBorder=0xB0BAC9,text=0x203047,muted=0x53647A,accentDark=0xB7D8F9,button=0xD5E2F2,input=0xFFFFFF,shadow=0x263448,red=0xB93742,green=0x127A50}
return {apply=function(l) local accent=T.accent; for k,v in pairs(dark) do T[k]=v end; if l then for k,v in pairs(light) do T[k]=v end end; T.accent=accent end}
