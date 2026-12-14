module("luci.controller.routerpulse", package.seeall)

local json = require "luci.jsonc"
local util = require "luci.util"
local uci = require "luci.model.uci".cursor()
local CACHE = "/etc/routerpulse/public-info.json"
local HISTORY = "/etc/routerpulse/isp-history.csv"

local function read(path)
  local f=io.open(path,"r"); if not f then return "" end
  local s=f:read("*a") or ""; f:close(); return s
end
local function write(path, value)
  local f=io.open(path,"w"); if not f then return false end
  f:write(value); f:close(); return true
end
local function cmd(s)
  local p=io.popen(s .. " 2>/dev/null"); if not p then return "" end
  local v=p:read("*a") or ""; p:close(); return (v:gsub("%s+$",""))
end
local function decode(s) if not s or s=="" then return nil end; return json.parse(s) end
local function response(value)
  local http=require "luci.http"; http.prepare_content("application/json"); http.write(json.stringify(value))
end
local function mac_id(mac) return "rp_" .. mac:lower():gsub(":","_") end
local function valid_mac(mac) return type(mac)=="string" and mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") end

local function hints()
  local h=util.ubus("luci-rpc","getHostHints",{})
  return type(h)=="table" and h or {}
end

local function public_info()
  local cached=decode(read(CACHE))
  if cached and tonumber(cached.time) and os.time()-cached.time < 43200 then return cached end
  local raw=cmd("uclient-fetch -q -O - --timeout=6 https://ipwho.is/")
  if raw=="" then raw=cmd("wget -T 6 -qO- https://ipwho.is/") end
  local v=decode(raw)
  if v and v.success~=false then
    local c=v.connection or {}
    local info={time=os.time(),ip=v.ip or "",isp=c.isp or c.org or "",asn=c.asn or "",country=v.country or ""}
    if info.ip~="" then
      os.execute("mkdir -p /etc/routerpulse")
      write(CACHE,json.stringify(info))
      return info
    end
  end
  return cached or {ip="",isp="",asn="",country=""}
end

local function get_devices()
  local bymac, ipmap = {}, {}
  local function ensure(mac)
    if not mac or mac=="" then return nil end
    mac=mac:lower()
    if not bymac[mac] then
      local id=mac_id(mac)
      bymac[mac]={mac=mac,name=mac,ips={},rx=0,tx=0,conns=0,tcp=0,udp=0,online=false,
        blocked=uci:get("routerpulse",id,"blocked")=="1" or uci:get("routerpulse",id,"active_blocked")=="1",
        block_reason=uci:get("routerpulse",id,"active_reason") or "",
        priority=uci:get("routerpulse",id,"priority") or "normal",
        quota_mb=uci:get("routerpulse",id,"quota_mb") or "0",quota_period=uci:get("routerpulse",id,"quota_period") or "daily",
        schedule_start=uci:get("routerpulse",id,"schedule_start") or "",schedule_end=uci:get("routerpulse",id,"schedule_end") or "",
        schedule_days=uci:get("routerpulse",id,"schedule_days") or "1,2,3,4,5,6,7",
        up_mbps=uci:get("routerpulse",id,"up_mbps") or "0",down_mbps=uci:get("routerpulse",id,"down_mbps") or "0"}
    end
    return bymac[mac]
  end
  for mac,h in pairs(hints()) do
    if valid_mac(mac) and type(h)=="table" then
      local d=ensure(mac)
      d.name=h.name or mac
      local addresses=h.ipaddrs or h.ipv4 or {}
      if type(addresses)=="string" then addresses={addresses} end
      for _,ip in ipairs(addresses) do
        if type(ip)=="string" and ip~="" then d.ips[#d.ips+1]=ip; ipmap[ip]=d end
      end
      if h.ipv4 then
        if type(h.ipv4)=="string" then d.ips[#d.ips+1]=h.ipv4; ipmap[h.ipv4]=d
        elseif type(h.ipv4)=="table" then for _,ip in ipairs(h.ipv4) do if type(ip)=="string" then d.ips[#d.ips+1]=ip; ipmap[ip]=d end end end
      end
    end
  end
  uci:foreach("routerpulse","device",function(s)
    if valid_mac(s.mac) then ensure(s.mac) end
  end)
  for object in cmd("ubus list 'hostapd.*'"):gmatch("([^\n]+)") do
    if object:match("^hostapd%.[%w_.%-]+$") then
      local clients=decode(cmd("ubus call "..object.." get_clients"))
      for mac in pairs(clients and clients.clients or {}) do
        if valid_mac(mac) then ensure(mac).online=true end
      end
    end
  end
  for line in cmd("ip neigh show"):gmatch("([^\n]+)") do
    local ip,mac,state=line:match("^(%S+).-lladdr (%x%x:%x%x:%x%x:%x%x:%x%x:%x%x) (%u+)$")
    if ip and mac and (state=="REACHABLE" or state=="DELAY" or state=="PROBE") then
      local d=ensure(mac); d.online=true; d.ips[#d.ips+1]=ip; ipmap[ip]=d
    end
  end
  if cmd("command -v nlbw")~="" then
    local db=decode(cmd("nlbw -c json -g mac"))
    if db and type(db.columns)=="table" and type(db.data)=="table" then
      local col={}; for i,k in ipairs(db.columns) do col[k]=i end
      for _,row in ipairs(db.data) do
        local mac=row[col.mac]
        if valid_mac(mac) then
          local d=ensure(mac)
          d.rx=d.rx+(tonumber(row[col.rx_bytes]) or 0)
          d.tx=d.tx+(tonumber(row[col.tx_bytes]) or 0)
          d.conns=d.conns+(tonumber(row[col.conns]) or 0)
          local ip=row[col.ip]
          if ip and ip~="" then
            local found=false; for _,x in ipairs(d.ips) do if x==ip then found=true end end
            if not found then d.ips[#d.ips+1]=ip end
            ipmap[ip]=d
          end
        end
      end
    end
  end
  local f=io.open("/proc/net/nf_conntrack","r") or io.open("/proc/net/ip_conntrack","r")
  if f then
    for line in f:lines() do
      local proto=line:match("%s(tcp)%s") and "tcp" or (line:match("%s(udp)%s") and "udp" or nil)
      if proto then
        local matched={}
        for ip in line:gmatch("src=([%x%.:]+)") do if ipmap[ip] then matched[ipmap[ip]]=true end end
        for ip in line:gmatch("dst=([%x%.:]+)") do if ipmap[ip] then matched[ipmap[ip]]=true end end
        for d in pairs(matched) do d[proto]=d[proto]+1; d.online=true end
      end
    end
    f:close()
  end
  local out={}; for _,d in pairs(bymac) do table.sort(d.ips); out[#out+1]=d end
  table.sort(out,function(a,b) return (a.rx+a.tx)>(b.rx+b.tx) end)
  return out, ipmap
end

local function sync_qosify()
  if cmd("command -v qosify")=="" or not uci:get("qosify","defaults") then return false end
  local hs=hints(); local lines={}
  uci:foreach("routerpulse","device",function(s)
    local mac=s.mac
    local prio=s.priority
    local h=mac and hs[mac] or nil
    if prio and prio~="normal" and h then
      local ips=h.ipaddrs or {}
      if type(ips)=="string" then ips={ips} end
      for _,ip in ipairs(ips) do
        if type(ip)=="string" and (ip:match("^[%d%.]+$") or ip:match("^[%x:]+$")) then
          lines[#lines+1]=ip .. (prio=="high" and " video" or " bulk")
        end
      end
    end
  end)
  os.execute("mkdir -p /etc/qosify")
  write("/etc/qosify/90-routerpulse.conf",table.concat(lines,"\n") .. ( #lines>0 and "\n" or ""))
  luci.sys.call("/etc/init.d/qosify reload >/dev/null 2>&1 || /etc/init.d/qosify restart >/dev/null 2>&1")
  return true
end

function index()
  local page=entry({"admin","status","routerpulse"},template("routerpulse/dashboard"),_("RouterPulse"),0)
  page.dependent=false; page.acl_depends={"luci-app-routerpulse"}
  for _,route in ipairs({"data","ping","token","backup","restore","device","history","traffic","events"}) do
    entry({"admin","status","routerpulse",route},call("action_"..route:gsub("%-","_"))).leaf=true
  end
end

function action_token()
  response({token=tostring(luci.dispatcher.context.authtoken or "")})
end
local function require_csrf(http)
  if http.formvalue("token")~=luci.dispatcher.context.authtoken then
    http.status(403,"Forbidden"); response({ok=false,message="CSRF validation failed"}); return false
  end
  return true
end

local function interface_health(dev)
  if not dev or not dev:match("^[%w_.:%-]+$") then return {} end
  local function val(path)
    local n=tonumber(read(path)); return n
  end
  local root="/sys/class/net/"..dev
  local carrier=read(root.."/carrier"):match("1")~=nil
  local speed=val(root.."/speed")
  local link=dev
  if not speed then
    local lower=cmd("ls -d "..root.."/lower_* 2>/dev/null | head -n 1")
    local candidate=lower:match("/lower_([%w_.:%-]+)")
    if candidate then link=candidate; speed=val("/sys/class/net/"..candidate.."/speed") end
  end
  return {name=dev,link_device=link,state=read(root.."/operstate"):gsub("%s+$",""),carrier=carrier,speed_mbps=speed,
    rx_errors=val(root.."/statistics/rx_errors") or 0,tx_errors=val(root.."/statistics/tx_errors") or 0,
    rx_dropped=val(root.."/statistics/rx_dropped") or 0,tx_dropped=val(root.."/statistics/tx_dropped") or 0}
end

function action_data()
  local status=decode(cmd("ubus call network.interface.wan status")) or decode(cmd("ubus call network.interface.wan6 status")) or {}
  local dev=status.l3_device or status.device or ""
  local rx=tonumber(cmd("cat /sys/class/net/"..dev.."/statistics/rx_bytes")) or 0
  local tx=tonumber(cmd("cat /sys/class/net/"..dev.."/statistics/tx_bytes")) or 0
  local landev=cmd("uci -q get network.lan.device"); if landev=="" then landev="br-lan" end
  local lanrx=tonumber(cmd("cat /sys/class/net/"..landev.."/statistics/rx_bytes")) or 0
  local lantx=tonumber(cmd("cat /sys/class/net/"..landev.."/statistics/tx_bytes")) or 0
  local ip=""
  local wan4=status["ipv4-address"] or {}; if wan4[1] then ip=wan4[1].address or "" end
  if ip=="" then local wan6=status["ipv6-address"] or {}; if wan6[1] then ip=wan6[1].address or "" end end
  local mem={}; for k,v in read("/proc/meminfo"):gmatch("(%w+):%s+(%d+)") do mem[k]=tonumber(v) end
  local cores,cpu_total={},""
  for line in read("/proc/stat"):gmatch("([^\n]+)") do
    if line:match("^cpu%s") then cpu_total=line:match("^%S+%s+(.+)") or "" end
    local n=line:match("^(cpu%d+)%s"); if n then cores[#cores+1]={name=n,raw=line:match("^%S+%s+(.+)")} end
  end
  local temps={}; for _,p in ipairs({"/sys/class/thermal/thermal_zone0/temp","/sys/class/hwmon/hwmon0/temp1_input","/sys/class/hwmon/hwmon1/temp1_input"}) do local t=tonumber(read(p)); if t then if t>1000 then t=t/1000 end; temps[#temps+1]=math.floor(t+0.5) end end
  local public=public_info()
  if public.ip~="" then ip=public.ip end
  local uptime=tonumber(read("/proc/uptime"):match("^(%d+)")) or 0
  local proto=cmd("uci -q get network.wan.proto"); if proto=="" then proto=cmd("uci -q get network.wan6.proto") end
  local devices,ipmap=get_devices()
  local online_devices=0; for _,d in ipairs(devices) do if d.online then online_devices=online_devices+1 end end
  local hostname=cmd("uci -q get system.@system[0].hostname"); if hostname=="" then hostname=cmd("hostname") end
  local data={device=dev,hostname=hostname,rx=rx,tx=tx,lan_device=landev,lanrx=lanrx,lantx=lantx,ip=ip,wan_ip=ip,isp=public.isp or "",asn=public.asn or "",proto=proto,wan_up=status.up==true,wan_uptime=tonumber(status.uptime) or 0,uptime=uptime,online_devices=online_devices,
    load=read("/proc/loadavg"):match("^(%S+ %S+ %S+)") or "0 0 0",model=read("/proc/cpuinfo"):match("system type%s*:%s*([^\n]+)") or "Router",
    mem_total=(mem.MemTotal or 0)*1024,mem_available=(mem.MemAvailable or mem.MemFree or 0)*1024,cpu_total=cpu_total,cores=cores,temps=temps,
    wan_health=interface_health(status.device or dev),lan_health=interface_health(landev),
    vnstat=cmd("command -v vnstat")~="",adblock=cmd("command -v adblock-fast")~="" or cmd("command -v banip")~="",nlbwmon=cmd("command -v nlbw")~="",qosify=cmd("command -v qosify")~="",devices=devices}
  response(data)
end

local function ping_result(out)
  local loss=tonumber(out:match("([%d%.]+)%% packet loss")) or 100
  local minv,avg,maxv,mdev=out:match("=%s*([%d%.]+)/([%d%.]+)/([%d%.]+)/([%d%.]+)")
  if not avg then minv,avg,maxv=out:match("=%s*([%d%.]+)/([%d%.]+)/([%d%.]+)%s*ms") end
  local rtts={}
  for op,value in out:gmatch("time([=<])([%d%.]+)%s*ms") do
    local n=tonumber(value); if n then rtts[#rtts+1]=n end
  end
  local jitter=tonumber(mdev)
  if not avg and #rtts>0 then
    local total=0; minv=rtts[1]; maxv=rtts[1]
    for _,n in ipairs(rtts) do total=total+n; minv=math.min(minv,n); maxv=math.max(maxv,n) end
    avg=total/#rtts
  end
  if not jitter and #rtts>1 then
    local delta=0; for i=2,#rtts do delta=delta+math.abs(rtts[i]-rtts[i-1]) end
    jitter=delta/(#rtts-1)
  end
  return {ok=avg~=nil,avg=tonumber(avg),min=tonumber(minv),max=tonumber(maxv),jitter=jitter or 0,loss=loss,samples=#rtts}
end
function action_ping()
  local http=require "luci.http"
  local host=http.formvalue("host") or "1.1.1.1"
  if not host:match("^[%w%.:%-]+$") then host="1.1.1.1" end
  -- BusyBox ping on OpenWrt expects an integer interval; omit -i and use its
  -- safe default so unsupported fractional intervals cannot become false 100% loss.
  local base=ping_result(cmd("ping -c 10 -W 1 "..host))
  if not base.ok and not http.formvalue("host") then
    for _,candidate in ipairs({"8.8.8.8","9.9.9.9"}) do
      local alternate=ping_result(cmd("ping -c 3 -W 1 "..candidate))
      if alternate.ok then base=alternate; host=candidate; break end
    end
  end
  local loaded=nil
  if http.formvalue("load")=="1" then
    local out=cmd("(wget -T 12 -qO /dev/null 'https://speed.cloudflare.com/__down?bytes=8000000' >/dev/null 2>&1 &) ; sleep 1; ping -c 10 -W 1 "..host)
    loaded=ping_result(out)
  end
  local score=base.ok and math.max(0,math.floor(100-math.min(base.avg or 0,200)*0.15-(base.jitter or 0)*0.8-base.loss*0.8)) or 0
  response({ok=base.ok,avg=base.avg,jitter=base.jitter,loss=base.loss,loaded=loaded and loaded.avg or nil,loaded_loss=loaded and loaded.loss or nil,score=score,host=host})
end

function action_device()
  local http=require "luci.http"; if http.getenv("REQUEST_METHOD")~="POST" then http.status(405,"Method Not Allowed"); return end
  if not require_csrf(http) then return end
  local mac=http.formvalue("mac"); if not valid_mac(mac) then http.status(400,"Bad Request"); response({ok=false,message="Invalid MAC address"}); return end
  mac=mac:lower(); local sid=mac_id(mac); local mode=http.formvalue("mode")
  if mode=="block" or mode=="unblock" then
    if not uci:get_all("routerpulse",sid) then uci:section("routerpulse","device",sid,{mac=mac}) end
    uci:set("routerpulse",sid,"mac",mac); uci:set("routerpulse",sid,"blocked",mode=="block" and "1" or "0"); uci:commit("routerpulse")
    local rc=luci.sys.call("/usr/sbin/routerpulse_enforce >/dev/null 2>&1")
    if rc~=0 then
      http.status(500,"Firewall Error")
      response({ok=false,message="Firewall could not apply the device rule. Check OpenWrt firewall status/logs."})
      return
    end
    response({ok=true,message=mode=="block" and "Device blocked from WAN access" or "Device access restored"})
  elseif mode=="policy" then
    local function number(name,lo,hi,default)
      local v=http.formvalue(name); if v==nil or v=="" then v=default end
      local n=tonumber(v); if not n or n<lo or n>hi then return nil end; return tostring(math.floor(n))
    end
    local quota=number("quota_mb",0,1048576,"0"); local up=number("up_mbps",0,10000,"0"); local down=number("down_mbps",0,10000,"0")
    local period=http.formvalue("quota_period") or "daily"; local start=http.formvalue("schedule_start") or ""; local finish=http.formvalue("schedule_end") or ""
    local days=http.formvalue("schedule_days") or "1,2,3,4,5,6,7"
    if not quota or not up or not down or (period~="daily" and period~="monthly") or (start~="" and not start:match("^%d%d:%d%d$")) or (finish~="" and not finish:match("^%d%d:%d%d$")) or not days:match("^[1-7,]+$") then
      http.status(400,"Bad Request"); response({ok=false,message="Invalid quota, schedule or speed limit"}); return
    end
    if not uci:get_all("routerpulse",sid) then uci:section("routerpulse","device",sid,{mac=mac}) end
    for key,value in pairs({mac=mac,quota_mb=quota,quota_period=period,schedule_start=start,schedule_end=finish,schedule_days=days,up_mbps=up,down_mbps=down}) do uci:set("routerpulse",sid,key,value) end
    uci:commit("routerpulse"); luci.sys.call("/usr/sbin/routerpulse_enforce >/dev/null 2>&1")
    response({ok=true,message="Device policy saved. Speed limits apply after DHCP learns the device IP."})
  elseif mode=="priority" then
    local p=http.formvalue("priority") or "normal"
    if p~="normal" and p~="high" and p~="bulk" then http.status(400,"Bad Request"); response({ok=false,message="Invalid priority"}); return end
    if not uci:get_all("routerpulse",sid) then uci:section("routerpulse","device",sid,{mac=mac}) end
    uci:set("routerpulse",sid,"mac",mac); uci:set("routerpulse",sid,"priority",p); uci:commit("routerpulse")
    local active=sync_qosify()
    response({ok=true,message=active and "Priority applied through QoSify" or "Saved. Install and enable QoSify for packet priority to take effect."})
  else http.status(400,"Bad Request"); response({ok=false,message="Unknown action"}) end
end

function action_traffic()
  local http=require "luci.http"
  local mode=http.formvalue("mode") or "timeline"
  local start=http.formvalue("start") or ""
  local finish=http.formvalue("end") or ""
  local group=http.formvalue("group") or "hour"
  local mac=(http.formvalue("mac") or "all"):lower()
  local iface=http.formvalue("iface") or "br-lan"
  if (start~="" and not start:match("^%d%d%d%d%-%d%d%-%d%d$")) or (finish~="" and not finish:match("^%d%d%d%d%-%d%d%-%d%d$")) then http.status(400,"Bad Request"); response({ok=false,message="Invalid date"}); return end
  if group~="hour" and group~="day" and group~="month" then group="hour" end
  local from=start~="" and os.time({year=tonumber(start:sub(1,4)),month=tonumber(start:sub(6,7)),day=tonumber(start:sub(9,10)),hour=0}) or 0
  local to=finish~="" and (os.time({year=tonumber(finish:sub(1,4)),month=tonumber(finish:sub(6,7)),day=tonumber(finish:sub(9,10)),hour=23})+3599) or os.time()
  local buckets,totals={},{}
  local traffic_source=mode=="trend" and "cat /etc/routerpulse/traffic/*.csv /etc/routerpulse/traffic-pending.csv | tail -n 100000" or "cat /etc/routerpulse/traffic/*.csv /etc/routerpulse/traffic.csv /etc/routerpulse/traffic-pending.csv"
  local trends={}
  for line in cmd(traffic_source):gmatch("([^\n]+)") do
    local epoch,kind,key,rx,tx=line:match("^(%d+),([^,]+),([^,]+),(%d+),(%d+)$"); epoch,rx,tx=tonumber(epoch),tonumber(rx),tonumber(tx)
    if epoch and epoch>=math.max(from,os.time()-31*86400) and epoch<=to then
      if mode=="trend" then
        local bucket=trends[epoch] or {epoch=epoch,wan={rx=0,tx=0},lan={rx=0,tx=0},devices={}}; trends[epoch]=bucket
        if kind=="iface" then
          if key:match("^wan:") then bucket.wan.rx=bucket.wan.rx+rx; bucket.wan.tx=bucket.wan.tx+tx
          elseif key:match("^lan:") then bucket.lan.rx=bucket.lan.rx+rx; bucket.lan.tx=bucket.lan.tx+tx end
        elseif kind=="device" then bucket.devices[key]={rx=rx,tx=tx} end
      else
      local include=(mode=="ranking" and kind=="device") or (mode~="ranking" and ((mac~="all" and kind=="device" and key:lower()==mac) or (mac=="all" and iface~="all" and kind=="iface" and key==iface) or (mac=="all" and iface=="all" and kind=="iface")))
      if include then
        local label
        if mode=="ranking" then label=key elseif group=="month" then label=os.date("%Y-%m",epoch) elseif group=="day" then label=os.date("%Y-%m-%d",epoch) else label=os.date("%Y-%m-%d %H:00",epoch) end
        local bucket=buckets[label] or {label=label,rx=0,tx=0}; bucket.rx=bucket.rx+rx; bucket.tx=bucket.tx+tx; buckets[label]=bucket
      end
      end
    end
  end
  if mode=="trend" then
    local rows={}; for _,v in pairs(trends) do rows[#rows+1]=v end; table.sort(rows,function(a,b)return a.epoch<b.epoch end)
    while #rows>600 do table.remove(rows,1) end
    response({rows=rows,retention="Persistent 5-minute samples · 31-day history"}); return
  end
  local rows={}; for _,v in pairs(buckets) do rows[#rows+1]=v end; table.sort(rows,function(a,b)return a.label<b.label end)
  if mode=="ranking" then
    local names={}; for id,h in pairs(hints()) do if type(h)=="table" then names[id:lower()]=h.name or id end end
    for _,v in ipairs(rows) do v.mac=v.label; v.name=names[v.mac] or v.mac; v.total=v.rx+v.tx end
    table.sort(rows,function(a,b)return a.total>b.total end)
  end
  response({rows=rows,from=from,to=to,group=group,retention="Up to 31 days since traffic sampling was enabled"})
end

function action_history()
  local rows={}; for line in read(HISTORY):gmatch("([^\n]+)") do
    local t,a,l,j,s=line:match("^(%d+),([%d%.]+),([%d%.]+),([%d%.]+),(%d+)$")
    if t then rows[#rows+1]={time=tonumber(t),avg=tonumber(a),loss=tonumber(l),jitter=tonumber(j),score=tonumber(s)} end
  end
  response({rows=rows})
end

function action_events()
  local rows={}
  for line in cmd("tail -n 150 /etc/routerpulse/events.csv 2>/dev/null"):gmatch("([^\n]+)") do
    local t,kind,mac,name,detail=line:match("^(%d+),([^,]*),([^,]*),([^,]*),?(.*)$")
    if t then rows[#rows+1]={time=tonumber(t),event=kind,mac=mac,name=name,detail=detail or ""} end
  end
  response({rows=rows})
end

function action_backup()
  local http=require "luci.http"; if http.getenv("REQUEST_METHOD")~="POST" then http.redirect(luci.dispatcher.build_url("admin/status/routerpulse")); return end
  if not require_csrf(http) then return end
  local code=luci.sys.call("/usr/sbin/vnstat_backup >/tmp/routerpulse-backup.out 2>&1")
  response({ok=code==0,message=read("/tmp/routerpulse-backup.out")})
end
function action_restore()
  local http=require "luci.http"; if http.getenv("REQUEST_METHOD")~="POST" then http.redirect(luci.dispatcher.build_url("admin/status/routerpulse")); return end
  if not require_csrf(http) then return end
  local code=luci.sys.call("/usr/sbin/vnstat_restore >/tmp/routerpulse-restore.out 2>&1")
  response({ok=code==0,message=read("/tmp/routerpulse-restore.out")})
end

