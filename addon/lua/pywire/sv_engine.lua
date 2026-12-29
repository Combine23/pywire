local P = PYWIRE
local ROOT = "pywire_bridge/"
local INBOX = ROOT .. "inbox/"
local OUTBOX = ROOT .. "outbox/"
file.CreateDir("pywire_bridge")
file.CreateDir(INBOX)
file.CreateDir(OUTBOX)

local multiplayer = CreateConVar("pywire_allow_multiplayer", "0", FCVAR_ARCHIVE,
    "Allow PyWire on multiplayer, superadmins only.", 0, 1)
CreateConVar("sbox_maxpywire_chips", "8", FCVAR_ARCHIVE, "Maximum PyWire chips per player", 0, 16)
local session = tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))
local serial = 0
local heartbeatCache = {next = 0, online = false, python = ""}
local actions = {run = true, stop = true, step = true, reset = true, check = true}
local ports = {A = true, B = true, C = true, D = true}
local reserved = {a=true,b=true,c=true,d=true,run=true,stop=true,reset=true,target=true,egp=true,running=true,error=true,tick=true,entity=true,wirelink=true}

for _, name in ipairs({"pywire_open", "pywire_action", "pywire_update", "pywire_notice", "pywire_canvas", "pywire_request_editor", "pywire_spawn_variant"}) do
    util.AddNetworkString(name)
end

local function finite(value, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end
    return math.Clamp(value, low, high)
end

local function clean(s, max)
    return string.sub(string.Replace(tostring(s or ""), "\0", ""), 1, max)
end

local function vec(v)
    return {v.x, v.y, v.z}
end

function P.BridgeOnline()
    if RealTime() < heartbeatCache.next then return heartbeatCache.online, heartbeatCache.python end
    heartbeatCache.next = RealTime() + 0.45
    local raw = file.Read(ROOT .. "heartbeat.json", "DATA")
    local h = raw and util.JSONToTable(raw)
    local stamp = istable(h) and tonumber(h.time)
    heartbeatCache.online = istable(h) and h.version == P.VERSION and stamp ~= nil
        and math.abs(os.time() - stamp) <= 4
    heartbeatCache.python = heartbeatCache.online and clean(h.python, 40) or ""
    return heartbeatCache.online, heartbeatCache.python
end

function P.Allowed(ply)
    return IsValid(ply) and ply:IsPlayer() and
        (game.SinglePlayer() or (multiplayer:GetBool() and ply:IsSuperAdmin()))
end

function P.CanEdit(ply, ent)
    return P.Allowed(ply) and IsValid(ent) and ent:GetClass() == P.CLASS
        and (ent:GetChipOwner() == ply or ply:IsSuperAdmin())
end

function P.Notice(ply, msg)
    if not IsValid(ply) then return end
    net.Start("pywire_notice")
    net.WriteString(clean(msg, 400))
    net.Send(ply)
end

function P.SpawnChip(ply, tr, class, variant)
    if not P.Allowed(ply) then
        P.Notice(ply, "PyWire is available in singleplayer. Multiplayer requires server opt-in and superadmin.")
        return
    end
    if not ply:CheckLimit("pywire_chips") or #ents.FindByClass(P.CLASS) >= 24 then
        P.Notice(ply, "PyWire chip limit reached.")
        return
    end
    P.pendingChipVariant = variant
    local ent = ents.Create(P.CLASS)
    P.pendingChipVariant = nil
    if not IsValid(ent) then return end
    ent:SetPos(tr.HitPos + tr.HitNormal * 4.5)
    ent:SetAngles(Angle(0, ply:EyeAngles().y, 0))
    ent:SetChipOwner(ply)
    ent:SetCreator(ply)
    ent:Spawn()
    ent:Activate()
    ply:AddCount("pywire_chips", ent)
    ply:AddCleanup("pywire_chips", ent)
    return ent
end

cleanup.Register("pywire_chips")

local function wireOut(ent, port, value)
    if not ent.OutputValues then return end
    value = finite(value, -1000000, 1000000)
    ent.OutputValues[port] = value
    if WireLib and WireLib.TriggerOutput and ent.Outputs and ent.Outputs[port] then
        WireLib.TriggerOutput(ent, port, value)
    end
end

local function log(ent, msg)
    ent.PWLog = ent.PWLog or {}
    table.insert(ent.PWLog, string.format("[%04d] %s", ent:GetChipTick(), clean(msg, 240)))
    while #ent.PWLog > 26 do table.remove(ent.PWLog, 1) end
end
P.Log=log

local function cleanPorts(list)
    local names,seen={},{}
    if not istable(list) then return names end
    for _,name in ipairs(list) do
        if #names>=8 then break end
        if isstring(name) and #name<=24 and name:match("^[%a][%w_]*$") and not reserved[name:lower()] and not seen[name:lower()] then
            seen[name:lower()]=true
            names[#names+1]=name
        end
    end
    return names
end
local function configurePorts(ent,inputs,outputs,initial)
    inputs,outputs=cleanPorts(inputs),cleanPorts(outputs)
    if not initial and table.concat(ent.PWExtraInput or {},",")==table.concat(inputs,",")
        and table.concat(ent.PWExtraOutput or {},",")==table.concat(outputs,",") then return end
    local inputNames={"A","B","C","D","Run","Stop","Reset","Target","EGP"}
    local inputTypes={"NORMAL","NORMAL","NORMAL","NORMAL","NORMAL","NORMAL","NORMAL","ENTITY","ENTITY"}
    local outputNames={"A","B","C","D","Running","Error","Tick"}
    local outputTypes={"NORMAL","NORMAL","NORMAL","NORMAL","NORMAL","NORMAL","NORMAL"}
    local newIn={A=true,B=true,C=true,D=true,Run=true,Stop=true,Reset=true}
    local newOut={A=true,B=true,C=true,D=true,Running=true,Error=true,Tick=true}
    ent.PWOutputSet={A=true,B=true,C=true,D=true}
    for _,name in ipairs(inputs) do
        inputNames[#inputNames+1]=name inputTypes[#inputTypes+1]="NORMAL" newIn[name]=true
    end
    for _,name in ipairs(outputs) do
        outputNames[#outputNames+1]=name outputTypes[#outputTypes+1]="NORMAL" newOut[name]=true
        ent.PWOutputSet[name]=true
    end
    for key in pairs(ent.InputValues) do if not newIn[key] then ent.InputValues[key]=nil end end
    for key in pairs(newIn) do ent.InputValues[key]=ent.InputValues[key] or 0 end
    for key in pairs(ent.OutputValues) do if not newOut[key] then ent.OutputValues[key]=nil end end
    for key in pairs(newOut) do ent.OutputValues[key]=ent.OutputValues[key] or 0 end
    ent.PWExtraInput,ent.PWExtraOutput=inputs,outputs
    if WireLib and WireLib.CreateSpecialInputs and WireLib.CreateSpecialOutputs then
        if initial or not ent.Inputs then
            WireLib.CreateSpecialInputs(ent,inputNames,inputTypes)
            WireLib.CreateSpecialOutputs(ent,outputNames,outputTypes)
        elseif WireLib.AdjustSpecialInputs and WireLib.AdjustSpecialOutputs then
            WireLib.AdjustSpecialInputs(ent,inputNames,inputTypes)
            WireLib.AdjustSpecialOutputs(ent,outputNames,outputTypes)
        end
        ent.IsWire=true
    end
end

local function status(ent, name, running)
    ent:SetChipStatus(name)
    ent:SetChipRunning(running == true)
    wireOut(ent, "Running", running and 1 or 0)
    wireOut(ent, "Error", name == "ERROR" and 1 or 0)
end

local function writeSnapshot(ent, withSource)
    net.WriteEntity(ent)
    if withSource then net.WriteString(ent.PWSource or P.DEFAULT_CODE) end
    net.WriteFloat(ent.PWInterval or 0.5)
    net.WriteString(ent:GetChipStatus())
    net.WriteString(ent:GetChipText())
    net.WriteUInt(ent:GetChipTick(), 32)
    net.WriteBool(ent:GetChipRunning())
    local online, python = P.BridgeOnline()
    net.WriteBool(online == true)
    net.WriteString(python or "")
    net.WriteBool(ent.Inputs ~= nil and WireLib ~= nil)
    for _, port in ipairs(P.PORTS) do
        net.WriteFloat((ent.InputValues or {})[port] or 0)
        net.WriteFloat((ent.OutputValues or {})[port] or 0)
    end
    net.WriteString(clean(table.concat(ent.PWLog or {}, "\n"), 7000))
    local extra=P.VisualSnapshot(ent)
    extra.custom_inputs={}
    extra.custom_outputs={}
    for _,name in ipairs(ent.PWExtraInput or {}) do extra.custom_inputs[#extra.custom_inputs+1]={name=name,value=ent.InputValues[name] or 0} end
    for _,name in ipairs(ent.PWExtraOutput or {}) do extra.custom_outputs[#extra.custom_outputs+1]={name=name,value=ent.OutputValues[name] or 0} end
    local encoded=util.TableToJSON(extra) or "{}"
    if #encoded>26000 then extra.state="{}" encoded=util.TableToJSON(extra) or "{}" end
    if #encoded>26000 then extra.canvas={} encoded=util.TableToJSON(extra) or "{}" end
    net.WriteString(encoded)
end

function P.SendEditor(ply, ent)
    if not P.CanEdit(ply, ent) then
        P.Notice(ply, "You do not own this chip or PyWire is disabled on this server.")
        return
    end
    ent.PWViewer = ply
    net.Start("pywire_open")
    writeSnapshot(ent, true)
    net.Send(ply)
end

local function update(ent)
    if not IsValid(ent) then return end
    local ply = ent.PWViewer
    if not P.CanEdit(ply, ent) then return end
    net.Start("pywire_update")
    writeSnapshot(ent, false)
    net.Send(ply)
end

function P.InitializeChip(ent)
    ent.PWSource = P.DEFAULT_CODE
    ent.PWInterval = 0.5
    ent.PWLog = {}
    ent.PWState = "{}"
    ent.PWFirst = true
    ent.PWNext = 0
    ent.InputValues = {A = 0, B = 0, C = 0, D = 0, Run = 0, Stop = 0, Reset = 0}
    ent.OutputValues = {A = 0, B = 0, C = 0, D = 0, Running = 0, Error = 0, Tick = 0}
    ent:SetChipText("USE [E] TO EDIT")
    ent:SetChipStatus("IDLE")
    ent:SetChipTick(0)
    ent:SetChipRunning(false)
    ent.PWChangedInputs={}
    P.InitVisual(ent)
    configurePorts(ent,{},{},true)
    log(ent, "New Python chip - press E to edit.")
end

function P.Cancel(ent)
    local pending = ent.PWPending
    if not pending then return end
    file.Delete(INBOX .. pending.id .. ".json")
    file.Delete(OUTBOX .. pending.id .. ".json")
    ent.PWPending = nil
end

local function reset(ent)
    P.Cancel(ent)
    ent.PWState = "{}"
    ent.PWFirst = true
    ent.PWLast = nil
    P.ReleaseVisual(ent,false)
    ent:SetChipTick(0)
    ent:SetChipText("READY")
    for port in pairs(ent.PWOutputSet or ports) do wireOut(ent, port, 0) end
    wireOut(ent, "Tick", 0)
end

local function request(ent, event, sourceOverride)
    if ent.PWPending then return false end
    if not P.BridgeOnline() then
        status(ent, "OFFLINE", false)
        log(ent, "Bridge offline. Run START_BRIDGE.bat on the server computer.")
        update(ent)
        return false
    end
    if not P.Allowed(ent:GetChipOwner()) then
        status(ent, "STOPPED", false)
        return false
    end
    serial = serial + 1
    local id = session .. "_" .. ent:EntIndex() .. "_" .. serial
    local owner = ent:GetChipOwner()
    local now = CurTime()
    local inputs,changed={},{}
    for name,value in pairs(ent.InputValues) do
        if name~="Run" and name~="Stop" and name~="Reset" then
            inputs[name]=value
            if ent.PWChangedInputs[name] then changed[#changed+1]=name end
        end
    end
    local entities,holos,linked=P.CollectVisual(ent)
    local req = {
        version = P.VERSION, id = id, issued = os.time(),
        event = event, first = ent.PWFirst == true, source = sourceOverride or ent.PWSource,
        state_json = ent.PWState or "{}", tick = ent:GetChipTick() + 1,
        dt = math.Clamp(ent.PWLast and (now - ent.PWLast) or ent.PWInterval, 0, 10),
        time = now, inputs = inputs, changed_inputs=changed,
        extra_inputs=ent.PWExtraInput or {},extra_outputs=ent.PWExtraOutput or {},
        entities=entities,holo_count=holos,egp_linked=linked,
        position = vec(ent:GetPos()), velocity = vec(ent:GetVelocity()),
        owner_position = vec(IsValid(owner) and owner:GetPos() or Vector(0, 0, 0)),
    }
    local json = util.TableToJSON(req)
    if not json or #json > 70000 then
        status(ent, "ERROR", false)
        log(ent, "Request too large.")
        update(ent)
        return false
    end
    file.Write(INBOX .. id .. ".json", json)
    if event~="check" then ent.PWChangedInputs={} end
    ent.PWPending = {id = id, event = event, sent = RealTime(), tickTime = now}
    return true
end

local function applyResponse(ent, response, pending)
    if not istable(response) or response.id ~= pending.id or response.version ~= P.VERSION then
        status(ent, "ERROR", false)
        log(ent, "Invalid bridge response.")
        return
    end
    if response.ok ~= true then
        status(ent, "ERROR", false)
        log(ent, response.error or "Python error")
        return
    end
    for _, line in ipairs(istable(response.logs) and response.logs or {}) do
        log(ent, line)
    end
    if pending.event == "check" then
        status(ent, "CHECK OK", false)
        return
    end
    if isstring(response.state_json) and #response.state_json <= 12000 then
        ent.PWState = response.state_json
    end
    ent.PWFirst = false
    ent.PWLast = pending.tickTime
    ent:SetChipTick(math.min(ent:GetChipTick() + 1, 2147483647))
    wireOut(ent, "Tick", ent:GetChipTick())
    local cmd = response.commands
    if istable(cmd) and istable(cmd.ports) then configurePorts(ent,cmd.ports.inputs,cmd.ports.outputs,false) end
    if istable(response.outputs) then
        for port, value in pairs(response.outputs) do
            if (ent.PWOutputSet or ports)[port] then wireOut(ent, port, value) end
        end
    end
    if istable(cmd) then
        if isstring(cmd.text) then ent:SetChipText(clean(cmd.text, 96)) end
        if istable(cmd.color) then
            local c=Color(finite(cmd.color[1], 0, 255), finite(cmd.color[2], 0, 255), finite(cmd.color[3], 0, 255))
            ent:SetColor(c)
            ent:SetChipAccent(Vector(c.r,c.g,c.b))
        end
        if istable(cmd.force) then
            local phys = ent:GetPhysicsObject()
            if IsValid(phys) and phys:IsMotionEnabled() then
                phys:ApplyForceCenter(Vector(finite(cmd.force[1], -5000, 5000),
                    finite(cmd.force[2], -5000, 5000), finite(cmd.force[3], -5000, 5000)))
            end
        end
        if isnumber(cmd.interval) then ent.PWInterval = math.Clamp(cmd.interval, 0.25, 10) end
        if istable(cmd.scene) then
            local ok,err=pcall(P.ApplyVisual,ent,cmd.scene)
            if not ok then log(ent,"Scene adapter error: "..clean(err,180)) end
        end
        if cmd.stop == true then
            status(ent, "STOPPED", false)
            log(ent, "Program requested stop.")
        end
    end
    if pending.event == "step" and ent:GetChipStatus() ~= "STOPPED" then
        status(ent, "STEP DONE", false)
    elseif ent:GetChipRunning() then
        status(ent, "RUNNING", true)
    end
    ent.PWNext = CurTime() + ent.PWInterval
end

function P.ThinkChip(ent)
    if not ent.PWSource then return end
    if not P.Allowed(ent:GetChipOwner()) and (ent:GetChipRunning() or ent.PWPending) then
        P.Cancel(ent)
        status(ent, "STOPPED", false)
        return
    end
    local pending = ent.PWPending
    if pending then
        local path = OUTBOX .. pending.id .. ".json"
        local raw = file.Read(path, "DATA")
        if raw then
            ent.PWPending = nil
            file.Delete(path)
            local response = #raw <= 120000 and util.JSONToTable(raw, false, true) or nil
            applyResponse(ent, response, pending)
            update(ent)
        elseif RealTime() - pending.sent > 8 then
            P.Cancel(ent)
            status(ent, "ERROR", false)
            log(ent, "Bridge timeout. Check the Python bridge window.")
            update(ent)
        end
    elseif ent:GetChipRunning() and CurTime() >= (ent.PWNext or 0) then
        request(ent, "tick")
    end
    if RealTime() >= (ent.PWNextUI or 0) then
        ent.PWNextUI = RealTime() + 1
        update(ent)
    end
    P.VisualThink(ent)
end

local function action(ent, which, source, interval)
    if which == "stop" or which == "reset" then
        P.Cancel(ent)
        if which == "reset" then reset(ent) end
        status(ent, which == "reset" and "IDLE" or "STOPPED", false)
        log(ent, which == "reset" and "State and outputs reset." or "Stopped.")
        update(ent)
        return
    end
    if not isstring(source) or #source > P.MAX_SOURCE or string.find(source, "\0", 1, true) then
        log(ent, "Invalid source or source exceeds 24 KB.")
        update(ent)
        return
    end
    if which=="check" then
        P.Cancel(ent)
        status(ent,"CHECKING",false)
        request(ent,"check",source)
        update(ent)
        return
    end
    local changed = source ~= ent.PWSource
    P.Cancel(ent)
    if changed or which == "run" then reset(ent) end
    ent.PWSource = source
    ent.PWInterval = finite(interval, 0.25, 10)
    if ent.PWInterval < 0.25 then ent.PWInterval = 0.5 end
    if which == "step" then
        status(ent, "STEPPING", false)
        request(ent, "step")
    else
        status(ent, "RUNNING", true)
        log(ent, "Program started.")
        request(ent, "tick")
    end
    update(ent)
end

function P.WireInput(ent, name, value)
    if name=="Target" or name=="EGP" then
        if P.Allowed(ent:GetChipOwner()) then P.SetLink(ent,name=="Target" and "target" or "egp",value,ent:GetChipOwner(),true) end
        return
    end
    if not ent.InputValues or ent.InputValues[name] == nil then return end
    local old = ent.InputValues[name]
    value = finite(value, -1000000, 1000000)
    ent.InputValues[name] = value
    if old~=value then ent.PWChangedInputs[name]=true end
    if old <= 0 and value > 0 and P.Allowed(ent:GetChipOwner()) then
        if name=="Run" or name=="Stop" or name=="Reset" then
            if RealTime()<(ent.PWNextWireControl or 0) then return end
            ent.PWNextWireControl=RealTime()+0.15
            if name == "Run" then action(ent, "run", ent.PWSource, ent.PWInterval)
            elseif name == "Stop" then action(ent, "stop")
            elseif name == "Reset" then action(ent, "reset") end
        end
    end
end

net.Receive("pywire_request_editor",function(_,ply)
    if not P.Allowed(ply) or RealTime()<(ply.PWNextEditor or 0) then return end
    ply.PWNextEditor=RealTime()+0.3
    local ent=net.ReadEntity()
    if not IsValid(ent) then ent=ply:GetEyeTrace().Entity end
    P.SendEditor(ply,ent)
end)

net.Receive("pywire_spawn_variant", function(len, ply)
    if not P.Allowed(ply) then return end
    if RealTime() < (ply.PWNextVariant or 0) then return end
    local variant = net.ReadString()
    if not istable(P.VARIANTS) or not P.VARIANTS[variant] then return end
    if not ply:CheckLimit("pywire_chips") then return end
    ply.PWNextVariant = RealTime() + 0.3
    local tr = ply:GetEyeTrace()
    if not tr or not tr.Hit then return end
    P.SpawnChip(ply, tr, "pywire_chip", variant)
end)

net.Receive("pywire_delete_chip", function(len, ply)
    if not P.Allowed(ply) then return end
    if RealTime() < (ply.PWNextDelete or 0) then return end
    ply.PWNextDelete = RealTime() + 0.3
    local ent = net.ReadEntity()
    if not P.CanEdit(ply, ent) then return end
    local owner = ent:GetChipOwner()
    ent:Remove()
    if IsValid(owner) then P.Notice(owner, "Python chip deleted.") end
end)

net.Receive("pywire_action", function(len, ply)
    if len > 250000 or not P.Allowed(ply) then return end
    if RealTime() < (ply.PWNextAction or 0) then return end
    ply.PWNextAction = RealTime() + 0.15
    local ent = net.ReadEntity()
    local which = net.ReadString()
    local interval = net.ReadFloat()
    local source = net.ReadString()
    if not P.CanEdit(ply, ent) or not actions[which] then return end
    ent.PWViewer = ply
    action(ent, which, source, interval)
end)

concommand.Add("pywire_bridge_status", function(ply)
    local online, version = P.BridgeOnline()
    local message = "PyWire bridge: " .. (online and ("ONLINE / CPython " .. version) or "OFFLINE")
    if IsValid(ply) then P.Notice(ply, message) else print(message) end
end)
