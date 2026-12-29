-- PyWire 2 scene and entity command adapter. Only bounded, owner-checked capabilities.
local P = PYWIRE
local MAX_HOLOS, MAX_EGP, MAX_PROPS = 64, 64, 12
local hologramModels = {
    cube = {"models/holograms/cube.mdl", "models/hunter/blocks/cube025x025x025.mdl"},
    sphere = {"models/holograms/sphere.mdl", "models/hunter/misc/sphere025x025.mdl"},
    cylinder = {"models/holograms/cylinder.mdl", "models/props_c17/oildrum001.mdl"},
    cone = {"models/holograms/cone.mdl", "models/hunter/misc/cone1x05.mdl"},
    plane = {"models/holograms/plane.mdl", "models/hunter/plates/plate025x025.mdl"},
}
local propModels = {
    crate = "models/props_junk/wood_crate001a.mdl",
    barrel = "models/props_c17/oildrum001.mdl",
    cube = "models/hunter/blocks/cube025x025x025.mdl",
    can = "models/props_junk/PopCan01a.mdl",
    plate = "models/hunter/plates/plate1x1.mdl",
}
local function num(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return 0 end
    return math.Clamp(v, lo, hi)
end
local function index(v, maximum)
    if not isnumber(v) or v % 1 ~= 0 or v < 1 or v > maximum then return nil end
    return v
end
local function str(v, maximum)
    return string.sub(string.Replace(tostring(v or ""), "\0", ""), 1, maximum)
end
local function name(v)
    return isstring(v) and #v <= 24 and v:match("^[%a][%w_]*$") and v or nil
end
local function v3(t, lo, hi)
    if not istable(t) then return Vector(0,0,0) end
    return Vector(num(t[1],lo,hi),num(t[2],lo,hi),num(t[3],lo,hi))
end
local function a3(t)
    local v = v3(t,-3600,3600)
    return Angle(v.x,v.y,v.z)
end
local function rgba(t)
    if not istable(t) then return {70,210,255,255} end
    return {num(t[1],0,255),num(t[2],0,255),num(t[3],0,255),num(t[4] or 255,0,255)}
end
local function color(t)
    local c = rgba(t)
    return Color(c[1],c[2],c[3],c[4])
end
local function countValid(t)
    local n=0
    for k,ent in pairs(t or {}) do
        if IsValid(ent) then n=n+1 else t[k]=nil end
    end
    return n
end
local function vectorArray(v) return {v.x,v.y,v.z} end
local function anglesArray(v) return {v.p,v.y,v.r} end
local function warning(chip,message)
    if chip.PWVisualWarning == message and CurTime() < (chip.PWVisualWarnNext or 0) then return end
    chip.PWVisualWarning=message
    chip.PWVisualWarnNext=CurTime()+4
    if P.Log then P.Log(chip,"Scene: "..message) end
end
local function egpLib()
    local lib=EGP or (E2Lib and E2Lib.EGP)
    if lib and lib.ValidEGP and lib.Create and lib.DoAction then return lib end
end
local function isWireEGP(ent)
    local lib=egpLib()
    return IsValid(ent) and lib~=nil and lib:ValidEGP(ent)
end
local function getOwner(ent)
    if not IsValid(ent) then return NULL end
    if ent.GetDisplayOwner then return ent:GetDisplayOwner() end
    if ent.GetEGPOwner then return ent:GetEGPOwner() end
    if ent.CPPIGetOwner then
        local ok,owner=pcall(ent.CPPIGetOwner,ent)
        if ok and IsValid(owner) then return owner end
    end
    return ent:GetCreator()
end
local function owns(chip,ent)
    local chipOwner=IsValid(chip.PWVisualOwner) and chip.PWVisualOwner or (IsValid(chip) and chip:GetChipOwner())
    if not IsValid(ent) or not IsValid(chipOwner) then return false end
    local owner=getOwner(ent)
    return owner==chipOwner or (game.SinglePlayer() and not IsValid(owner))
end
local function canProp(chip,ent)
    if not IsValid(ent) or ent==chip or ent:IsPlayer() or ent:IsNPC() or ent:IsVehicle() or ent:IsWorld() then return false end
    local cl=ent:GetClass()
    return (cl=="prop_physics" or cl=="prop_physics_multiplayer") and owns(chip,ent)
end
local function canDisplay(chip,ent)
    return IsValid(ent) and (ent:GetClass()=="pywire_display" or isWireEGP(ent)) and owns(chip,ent)
end
local function safeModel(raw, kind)
    if not isstring(raw) or #raw>120 then return nil end
    if kind=="holo" and hologramModels[raw] then
        for _,candidate in ipairs(hologramModels[raw]) do
            if util.IsValidModel(candidate) then return candidate end
        end
        return nil
    end
    local model=propModels[raw] or string.lower(raw)
    if not model:match("^models/[%w_/%-%. ]+%.mdl$") or model:find("..",1,true) then return nil end
    -- Explicitly permit prop/hunter/hologram families, not players, weapons, NPCs or maps.
    if not (model:match("^models/props_") or model:match("^models/hunter/") or
        (kind=="holo" and model:match("^models/holograms/"))) then return nil end
    if not util.IsValidModel(model) then return nil end
    if kind=="prop" and util.IsValidProp and not util.IsValidProp(model) then return nil end
    return model
end
local function position(chip,data,relative)
    local p=v3(data,-16384,16384)
    if relative then
        if p:Length()>2048 then p=p:GetNormalized()*2048 end
        p=chip:LocalToWorld(p)
    end
    if p:DistToSqr(chip:GetPos())>2048*2048 or not util.IsInWorld(p) then return nil end
    return p
end

function P.InitVisual(chip)
    chip.PWHolos={}
    chip.PWProps={}
    chip.PWCanvas={}
    chip.PWNativeIDs={}
    chip.PWVisualWarning=""
    chip.PWCanvasDirty=true
    chip.PWVisualOwner=chip:GetChipOwner()
end

local function canvasList(chip)
    local out={}
    for id,ob in pairs(chip.PWCanvas or {}) do
        ob.id=id
        out[#out+1]=ob
    end
    table.sort(out,function(a,b) return a.id<b.id end)
    return out
end
local function nativeContext(chip)
    return {entity=chip,player=IsValid(chip.PWVisualOwner) and chip.PWVisualOwner or chip:GetChipOwner(),prf=0}
end
local function nativeRemove(chip,id,screen)
    screen=screen or chip.PWEGP
    local lib=egpLib()
    if not lib or not isWireEGP(screen) or not canDisplay(chip,screen) or not chip.PWNativeIDs[id] then return end
    local ok,err=pcall(lib.DoAction,lib,screen,nativeContext(chip),"RemoveObject",id)
    if not ok then warning(chip,"Wire EGP remove failed: "..str(err,110)) end
    chip.PWNativeIDs[id]=nil
end
local function nativeApply(chip,ob)
    local screen=chip.PWEGP
    local lib=egpLib()
    if not lib or not isWireEGP(screen) or not canDisplay(chip,screen) then return end
    local id=ob.id
    local max=lib.ConVars and lib.ConVars.MaxObjects
    if max and id>max:GetInt() then warning(chip,"Wire EGP object limit is lower than requested ID.") return end
    -- Do not overwrite an object which was not placed by this chip.
    if not chip.PWNativeIDs[id] and lib.HasObject and lib.HasObject(screen,id) then
        warning(chip,"EGP slot "..id.." already belongs to another program. Link an empty EGP.")
        return
    end
    local c=ob.color
    local settings={index=id,x=ob.x,y=ob.y,r=c[1],g=c[2],b=c[3],a=c[4]}
    local kind="Box"
    if ob.kind=="box" then settings.w=ob.w settings.h=ob.h settings.angle=ob.angle
    elseif ob.kind=="circle" then kind="Circle" settings.w=ob.w settings.h=ob.h
    elseif ob.kind=="line" then kind="Line" settings.x2=ob.x2 settings.y2=ob.y2 settings.size=ob.width
    elseif ob.kind=="text" then kind="Text" settings.text=ob.text settings.size=ob.size settings.font="WireGPU_ConsoleFont" end
    local ok,changed,obj=pcall(lib.Create,kind,settings,screen)
    if not ok then warning(chip,"Wire EGP creation failed: "..str(changed,130)) return end
    if changed and obj then
        local sent,err=pcall(lib.DoAction,lib,screen,nativeContext(chip),"SendObject",obj)
        if not sent then warning(chip,"Wire EGP send failed: "..str(err,130)) return end
        chip.PWNativeIDs[id]=true
    end
end
local function clearNative(chip,screen)
    for id in pairs(chip.PWNativeIDs or {}) do nativeRemove(chip,id,screen) end
    chip.PWNativeIDs={}
end
local function sendCanvas(chip,force)
    local display=chip.PWEGP
    if not IsValid(display) or display:GetClass()~="pywire_display" or display:GetSourceChip()~=chip then return end
    if not force and not chip.PWCanvasDirty then return end
    local encoded=util.TableToJSON(canvasList(chip)) or "[]"
    if #encoded>24000 then warning(chip,"Canvas limit exceeded.") return end
    net.Start("pywire_canvas")
    net.WriteEntity(display)
    net.WriteString(encoded)
    net.Broadcast()
    chip.PWCanvasDirty=false
end
function P.VisualThink(chip)
    if IsValid(chip.PWEGP) and chip.PWEGP:GetClass()=="pywire_display" and CurTime()>=(chip.PWCanvasNext or 0) then
        chip.PWCanvasNext=CurTime()+2
        sendCanvas(chip,true)
    end
end

function P.SetLink(chip,kind,target,ply,silent)
    if not IsValid(chip) or not P.CanEdit(ply,chip) then return false end
    if kind=="target" then
        if IsValid(target) and not canProp(chip,target) then
            if not silent then P.Notice(ply,"Link only your own physics props.") end
            return false
        end
        chip.PWTarget=IsValid(target) and target or nil
    elseif kind=="egp" then
        if IsValid(target) and not canDisplay(chip,target) then
            if not silent then P.Notice(ply,"Link a Python Display or your own Wiremod EGP.") end
            return false
        end
        if chip.PWEGP==target then return true end
        local old=chip.PWEGP
        if IsValid(old) then
            clearNative(chip,old)
            if old:GetClass()=="pywire_display" and old:GetSourceChip()==chip then old:SetSourceChip(NULL) end
        end
        chip.PWEGP=IsValid(target) and target or nil
        if IsValid(target) then
            if target:GetClass()=="pywire_display" then
                local prev=target:GetSourceChip()
                if IsValid(prev) and prev~=chip then prev.PWEGP=nil end
                target:SetSourceChip(chip)
                sendCanvas(chip,true)
            elseif isWireEGP(target) then
                for _,ob in ipairs(canvasList(chip)) do nativeApply(chip,ob) end
            end
        end
    else return false end
    if not silent then P.Notice(ply,IsValid(target) and ("Linked "..kind.." #"..target:EntIndex()) or ("Unlinked "..kind)) end
    return true
end

local function removeHolo(chip,id)
    local ent=chip.PWHolos[id]
    if IsValid(ent) then ent:Remove() end
    chip.PWHolos[id]=nil
end
local function clearHolos(chip)
    for id in pairs(chip.PWHolos or {}) do removeHolo(chip,id) end
end
local function removeProp(chip,alias)
    local ent=chip.PWProps[alias]
    if IsValid(ent) and ent.PyWireOwnerChip==chip then ent:Remove() end
    chip.PWProps[alias]=nil
end
function P.ReleaseVisual(chip,detach)
    if not chip.PWHolos then return end
    clearHolos(chip)
    for alias in pairs(chip.PWProps) do removeProp(chip,alias) end
    clearNative(chip)
    chip.PWCanvas={}
    chip.PWCanvasDirty=true
    chip.PWVisualWarning=""
    if detach then
        if IsValid(chip.PWEGP) and chip.PWEGP:GetClass()=="pywire_display" and chip.PWEGP:GetSourceChip()==chip then
            chip.PWEGP:SetSourceChip(NULL)
        end
        chip.PWEGP=nil
    else sendCanvas(chip,true) end
end

local function holo(chip,cmd)
    local id=index(cmd.id,MAX_HOLOS)
    if not id then return end
    local model=safeModel(cmd.model,"holo")
    if not model then warning(chip,"Invalid hologram model: "..str(cmd.model,100)) return end
    local pos=position(chip,cmd.pos,cmd.relative==true)
    if not pos then warning(chip,"Hologram position outside allowed range.") return end
    local ent=chip.PWHolos[id]
    if not IsValid(ent) then
        if countValid(chip.PWHolos)>=MAX_HOLOS then warning(chip,"Hologram limit reached.") return end
        if #ents.FindByClass("pywire_holo")>=256 then warning(chip,"Server hologram limit reached.") return end
        ent=ents.Create("pywire_holo")
        if not IsValid(ent) then return end
        ent:SetModel(model)
        ent:SetPos(pos)
        ent:Spawn()
        ent:Activate()
        ent.PyWireOwnerChip=chip
        chip.PWHolos[id]=ent
    elseif ent:GetModel()~=model then ent:SetModel(model) end
    if cmd.relative==true then
        if ent:GetParent()~=chip then ent:SetParent(chip) end
        ent:SetLocalPos(chip:WorldToLocal(pos))
        ent:SetLocalAngles(a3(cmd.angles))
    else
        if IsValid(ent:GetParent()) then ent:SetParent(NULL) end
        ent:SetPos(pos) ent:SetAngles(a3(cmd.angles))
    end
    ent:SetHoloScale(v3(cmd.scale,0.03,12))
    ent:SetColor(color(cmd.color))
end

local function cleanObject(cmd)
    local id=index(cmd.id,MAX_EGP)
    if not id then return nil end
    local ob={id=id,kind=cmd.kind,x=num(cmd.x,-512,1024),y=num(cmd.y,-512,1024),color=rgba(cmd.color)}
    if cmd.kind=="box" then ob.w=num(cmd.w,0,1024) ob.h=num(cmd.h,0,1024) ob.angle=num(cmd.angle,-3600,3600)
    elseif cmd.kind=="circle" then ob.w=num(cmd.w,0,1024) ob.h=num(cmd.h,0,1024)
    elseif cmd.kind=="line" then ob.x2=num(cmd.x2,-512,1024) ob.y2=num(cmd.y2,-512,1024) ob.width=num(cmd.width,1,20)
    elseif cmd.kind=="text" then ob.text=str(cmd.text,240) ob.size=num(cmd.size,8,80)
    else return nil end
    return ob
end
local function setObject(chip,cmd)
    local ob=cleanObject(cmd)
    if not ob then return end
    local old=chip.PWCanvas[ob.id]
    if old and util.TableToJSON(old)==util.TableToJSON(ob) then return end
    chip.PWCanvas[ob.id]=ob
    chip.PWCanvasDirty=true
    nativeApply(chip,ob)
end
local function removeObject(chip,id)
    if not chip.PWCanvas[id] then return end
    chip.PWCanvas[id]=nil
    chip.PWCanvasDirty=true
    nativeRemove(chip,id)
end
local function clearObjects(chip)
    for id in pairs(chip.PWCanvas) do removeObject(chip,id) end
end
local function entityFor(chip,key)
    local ent=key=="target" and chip.PWTarget or chip.PWProps[key]
    if canProp(chip,ent) then return ent end
end
local function spawnedProp(chip,cmd,key)
    if key=="target" or key=="self" then warning(chip,"Reserved entity name.") return end
    if IsValid(chip.PWProps[key]) then return end
    if countValid(chip.PWProps)>=MAX_PROPS then warning(chip,"Managed prop limit reached.") return end
    local model=safeModel(cmd.model,"prop")
    local pos=position(chip,cmd.pos,cmd.relative==true)
    if not model or not pos then warning(chip,"Invalid prop model/position.") return end
    local owner=chip:GetChipOwner()
    if not IsValid(owner) or not owner:CheckLimit("props") then warning(chip,"Prop limit reached.") return end
    local ent=ents.Create("prop_physics")
    if not IsValid(ent) then return end
    ent:SetModel(model)
    ent:SetPos(pos)
    ent:SetAngles(cmd.relative==true and chip:LocalToWorldAngles(a3(cmd.angles)) or a3(cmd.angles))
    ent:SetCreator(owner)
    ent:Spawn()
    ent:Activate()
    local phys=ent:GetPhysicsObject()
    if not IsValid(phys) then ent:Remove() warning(chip,"Model has no physics.") return end
    phys:EnableMotion(cmd.frozen~=true)
    if cmd.frozen~=true then phys:Wake() end
    ent.PyWireOwnerChip=chip
    chip.PWProps[key]=ent
    owner:AddCount("props",ent)
    owner:AddCleanup("props",ent)
end
local function entityCommand(chip,cmd)
    local key=name(cmd.name)
    if not key then return end
    if cmd.op=="ent_spawn" then spawnedProp(chip,cmd,key) return end
    if cmd.op=="ent_remove" then
        if key~="target" then removeProp(chip,key) end
        return
    end
    local ent=entityFor(chip,key)
    if not IsValid(ent) then warning(chip,"Entity '"..key.."' not linked or spawned.") return end
    if ent:GetPos():DistToSqr(chip:GetPos())>2048*2048 then warning(chip,"Target out of range.") return end
    if cmd.op=="ent_pos" then
        local pos=position(chip,cmd.pos,cmd.relative==true)
        if pos then
            ent:SetPos(pos)
            local phys=ent:GetPhysicsObject()
            if IsValid(phys) then phys:SetPos(pos) end
        end
    elseif cmd.op=="ent_angles" then
        local ang=cmd.relative==true and chip:LocalToWorldAngles(a3(cmd.angles)) or a3(cmd.angles)
        ent:SetAngles(ang)
        local phys=ent:GetPhysicsObject()
        if IsValid(phys) then phys:SetAngles(ang) end
    elseif cmd.op=="ent_color" then ent:SetColor(color(cmd.color)) ent:SetRenderMode(RENDERMODE_TRANSCOLOR)
    else
        local phys=ent:GetPhysicsObject()
        if not IsValid(phys) then return end
        if cmd.op=="ent_force" and phys:IsMotionEnabled() then phys:ApplyForceCenter(v3(cmd.force,-5000,5000))
        elseif cmd.op=="ent_freeze" then phys:EnableMotion(cmd.frozen~=true) if cmd.frozen~=true then phys:Wake() end end
    end
end
function P.ApplyVisual(chip,scene)
    if not istable(scene) or not chip.PWHolos then return end
    for n,cmd in ipairs(scene) do
        if n>128 then break end
        if istable(cmd) and isstring(cmd.op) then
            if cmd.op=="holo" then holo(chip,cmd)
            elseif cmd.op=="holo_remove" then local id=index(cmd.id,MAX_HOLOS) if id then removeHolo(chip,id) end
            elseif cmd.op=="holo_clear" then clearHolos(chip)
            elseif cmd.op=="egp" then setObject(chip,cmd)
            elseif cmd.op=="egp_remove" then local id=index(cmd.id,MAX_EGP) if id then removeObject(chip,id) end
            elseif cmd.op=="egp_clear" then clearObjects(chip)
            elseif cmd.op:sub(1,4)=="ent_" then entityCommand(chip,cmd) end
        end
    end
    sendCanvas(chip,false)
end

local function entityInfo(ent)
    if not IsValid(ent) then return {valid=false} end
    local phys=ent:GetPhysicsObject()
    return {valid=true,id=ent:EntIndex(),class=ent:GetClass(),model=ent:GetModel() or "",
        position=vectorArray(ent:GetPos()),velocity=vectorArray(ent:GetVelocity()),
        angles=anglesArray(ent:GetAngles()),frozen=IsValid(phys) and not phys:IsMotionEnabled() or false}
end
function P.CollectVisual(chip)
    local info={self=entityInfo(chip),target=entityInfo(entityFor(chip,"target"))}
    for key in pairs(chip.PWProps or {}) do info[key]=entityInfo(entityFor(chip,key)) end
    return info,countValid(chip.PWHolos),canDisplay(chip,chip.PWEGP)
end
function P.VisualSnapshot(chip)
    local info,holos,linked=P.CollectVisual(chip)
    return {canvas=canvasList(chip),holograms=holos,props=countValid(chip.PWProps),
        entities=info,egp=linked and (chip.PWEGP:GetClass().." #"..chip.PWEGP:EntIndex()) or "Not linked",
        warning=chip.PWVisualWarning or "",state=chip.PWState or "{}"}
end
