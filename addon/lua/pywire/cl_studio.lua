local P=PYWIRE
surface.CreateFont("PyWire.StudioTitle",{font="Trebuchet MS",size=19,weight=800})
local bg=Color(16,21,32)
local cyan=Color(82,220,236)
local function files()
    local found=file.Find("pywire_programs/*.txt","DATA")
    local out={}
    table.sort(found)
    for _,filename in ipairs(found) do
        local name=filename:sub(1,-5)
        if #name<=48 and name:match("^[%w_-]+$") then out[#out+1]=name end
    end
    return out
end
local function snapshot(d)
    return {id=IsValid(d.ent) and d.ent:EntIndex() or 0,interval=d.interval,status=d.status,
        text=d.text,tick=d.tick,running=d.running,online=d.online,python=d.python,
        wire=d.wire,ports=d.ports,log=d.log,visual=d.visual or {}}
end
local function js(ui,method,...)
    if not IsValid(ui.html) then return end
    local args={...}
    local encoded={}
    for i=1,#args do
        local tmp=util.TableToJSON({value=args[i]})
        -- Extract values from a JSON object, keeping escaping intact.
        encoded[#encoded+1]="("..(tmp or "{}")..").value"
    end
    ui.html:QueueJavascript("if(window.PW){window.PW."..method.."("..table.concat(encoded,",")..");}")
end
local function validName(name)
    return isstring(name) and #name>0 and #name<=48 and name:match("^[%w_-]+$")~=nil
end
local function sendAction(ui,d)
    local action=d.action
    if not ({run=true,step=true,check=true,stop=true,reset=true})[action] then return end
    local code=d.source
    if action=="stop" or action=="reset" then code="" end
    if not IsValid(ui.ent) or not isstring(code) or #code>P.MAX_SOURCE then
        notification.AddLegacy("PyWire: source exceeds 24 KB or chip missing.",NOTIFY_ERROR,4)
        return
    end
    net.Start("pywire_action")
    net.WriteEntity(ui.ent)
    net.WriteString(action)
    net.WriteFloat(math.Clamp(tonumber(d.interval) or .5,.25,10))
    net.WriteString(code)
    net.SendToServer()
end
local function save(ui,d)
    if not isstring(d.source) or #d.source>P.MAX_SOURCE then
        notification.AddLegacy("PyWire: invalid source.",NOTIFY_ERROR,3) return
    end
    local code,doc=d.source,math.floor(tonumber(d.index) or -1)
    local function write(name)
        if not validName(name) then notification.AddLegacy("Invalid filename.",NOTIFY_ERROR,3) return end
        name=string.lower(name)
        local path="pywire_programs/"..name..".txt"
        local function commit()
            file.Write(path,code)
            js(ui,"saved",name,doc,files())
            notification.AddLegacy("Saved "..name..".py",NOTIFY_GENERIC,3)
        end
        if file.Exists(path,"DATA") and name~=d.name then Derma_Query("Overwrite "..name.."?","Python Studio","Overwrite",commit,"Cancel")
        else commit() end
    end
    if validName(d.name) then write(d.name)
    else Derma_StringRequest("Save Python program","Name (letters, numbers, _ or -)",validName(d.suggest) and d.suggest or "program",write) end
end
local function openClassic(ui,code)
    local data=ui.last or ui.initial
    data.source=isstring(code) and code or ui.initial.source
    if IsValid(ui.frame) then ui.frame:Close() end
    P.Studio=nil
    P.OpenLegacyEditor(data)
end
local function openStudio(d)
    if not IsValid(d.ent) then return end
    if P.Studio and IsValid(P.Studio.frame) then
        if P.Studio.ent==d.ent then P.Studio.frame:MakePopup() return end
        P.Studio.frame:Close()
    end
    if P.Editor and IsValid(P.Editor.frame) then P.Editor.frame:Close() end
    local ui={ent=d.ent,initial=d,last=d,ready=false}
    P.Studio=ui
    local frame=vgui.Create("DFrame")
    ui.frame=frame
    frame:SetSize(math.min(ScrW()-30,1420),math.min(ScrH()-32,890))
    frame:SetMinWidth(math.min(850,ScrW()-30))
    frame:SetMinHeight(math.min(550,ScrH()-32))
    frame:Center()
    frame:SetTitle("")
    frame:SetSizable(true)
    frame:DockPadding(5,28,5,5)
    frame.Paint=function(_,w,h)
        draw.RoundedBox(7,0,0,w,h,bg)
        draw.SimpleText("PYTHON / CORE STUDIO", "PyWire.StudioTitle",10,3,cyan)
    end
    frame:MakePopup()
    local html=vgui.Create("DHTML",frame)
    ui.html=html
    html:Dock(FILL)
    html:SetAllowLua(false)
    local ready=html.OnDocumentReady
    html.OnDocumentReady=function(self,url)
        if ready then ready(self,url) end
        self:AddFunction("pw","dispatch",function(action,payload)
            if not IsValid(ui.frame) or not isstring(action) or not isstring(payload) or #payload>120000 then return end
            local data=util.JSONToTable(payload,false,true) or {}
            if action=="ready" then ui.ready=true
            elseif action=="action" then sendAction(ui,data)
            elseif action=="save" then save(ui,data)
            elseif action=="load" and validName(data.name) then
                local code=file.Read("pywire_programs/"..string.lower(data.name)..".txt","DATA")
                if code and #code<=P.MAX_SOURCE then js(ui,"openFile",data.name,code) end
            elseif action=="confirm_close" then
                local doc=math.floor(tonumber(data.index) or -1)
                if doc>=0 then
                    Derma_Query("Close this tab without saving?","Python Studio","Discard",function() js(ui,"removeDoc",doc) end,"Cancel")
                end
            elseif action=="classic" then openClassic(ui,data.source) end
        end)
        js(ui,"init",{source=d.source or P.DEFAULT_CODE,snapshot=snapshot(d),examples=P.EXAMPLES,files=files()})
    end
    html:SetHTML(P.STUDIO_HTML)
    local previousThink=frame.Think
    frame.Think=function(self)
        if previousThink then previousThink(self) end
        if not IsValid(ui.ent) then self:Close() end
    end
    timer.Simple(5,function()
        if IsValid(ui.frame) and not ui.ready then
            notification.AddLegacy("Studio web renderer unavailable. Opening classic editor.",NOTIFY_GENERIC,4)
            openClassic(ui)
        end
    end)
end

P.OpenStudio=openStudio
net.Receive("pywire_open",function() openStudio(P.ReadSnapshot(true)) end)
net.Receive("pywire_update",function()
    local data=P.ReadSnapshot(false)
    local ui=P.Studio
    if ui and IsValid(ui.frame) and data.ent==ui.ent then
        ui.last=data
        if ui.ready then js(ui,"update",snapshot(data)) end
    end
    if P.Editor then P.ApplyLegacySnapshot(P.Editor,data) end
end)
