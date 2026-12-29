local P=PYWIRE
local dark=Color(10,16,26)
local panel=Color(22,35,50)
local panelLight=Color(31,48,66)
local accent=Color(75,218,232)
local accentDeep=Color(34,128,150)
local text=Color(232,241,248)
local dim=Color(152,178,196)
local gold=Color(240,190,99)
surface.CreateFont("PyWire.QTitle",{font="Trebuchet MS",size=32,weight=900})
surface.CreateFont("PyWire.QBody",{font="Trebuchet MS",size=16,weight=600,extended=true})
surface.CreateFont("PyWire.QSmall",{font="Trebuchet MS",size=13,weight=500,extended=true})
surface.CreateFont("PyWire.QNum",{font="Trebuchet MS",size=22,weight=700})
local function button(parent,title,fn,tall)
    local b=vgui.Create("DButton",parent)
    b:SetText("") b:SetTall(tall or 38)
    b.Paint=function(self,w,h)
        local hover=self:IsHovered()
        draw.RoundedBox(7,0,0,w,h,hover and Color(62,143,163) or accentDeep)
        if hover then
            surface.SetDrawColor(110,230,244)
            surface.DrawOutlinedRect(0,0,w,h)
        end
        draw.SimpleText(title,"PyWire.QBody",w/2,h/2,text,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
    end
    b.DoClick=fn
    return b
end
local function label(parent,title,font,col)
    local l=vgui.Create("DLabel",parent)
    l:SetText(title) l:SetTextColor(col or text) l:SetFont(font or "PyWire.QBody")
    return l
end
local function requestEditor(ent)
    net.Start("pywire_request_editor")
    net.WriteEntity(IsValid(ent) and ent or NULL)
    net.SendToServer()
end
local function deleteChip(ent)
    if not IsValid(ent) then return end
    net.Start("pywire_delete_chip")
    net.WriteEntity(ent)
    net.SendToServer()
end
local function spawnVariant(variant)
    net.Start("pywire_spawn_variant")
    net.WriteString(variant)
    net.SendToServer()
end
local function card(parent,model,title,description,spawnFn,accent)
    local a=accent or Color(75,218,232)
    local box=vgui.Create("DPanel",parent)
    box:DockPadding(10,8,10,10)
    box.Paint=function(_,w,h)
        draw.RoundedBox(8,0,0,w,h,panel)
        surface.SetDrawColor(62,104,122)
        surface.DrawOutlinedRect(0,0,w,h)
        draw.RoundedBox(6,10,0,w-20,4,a)
    end
    local name=label(box,title,"PyWire.QNum",a)
    name:Dock(TOP) name:SetTall(30)
    local mdl=vgui.Create("DModelPanel",box)
    mdl:Dock(TOP) mdl:SetTall(148)
    mdl:SetModel(model)
    mdl:SetFOV(31)
    mdl:SetCamPos(Vector(87,76,87))
    mdl:SetLookAt(Vector(0,0,2))
    mdl:SetAmbientLight(Color(115,143,162))
    mdl:SetDirectionalLight(BOX_TOP,Color(240,245,255))
    mdl:SetDirectionalLight(BOX_FRONT,Color(100,205,242))
    mdl.LayoutEntity=function(self,ent) ent:SetAngles(Angle(0,RealTime()*13%360,0)) end
    mdl:SetMouseInputEnabled(false)
    local desc=label(box,description,"PyWire.QSmall",dim)
    desc:Dock(TOP) desc:SetWrap(true) desc:SetAutoStretchVertical(true)
    local spawn=button(box,"SPAWN",spawnFn,36)
    spawn:Dock(BOTTOM)
    return box
end
local function openTab()
    local root=vgui.Create("DPanel")
    root.Paint=function(_,w,h) surface.SetDrawColor(dark) surface.DrawRect(0,0,w,h) end
    local scroll=vgui.Create("DScrollPanel",root)
    scroll:Dock(FILL) scroll:DockMargin(12,10,12,10)
    local banner=vgui.Create("DPanel",scroll)
    banner:Dock(TOP) banner:SetTall(96) banner:DockMargin(0,0,0,12)
    banner.Paint=function(_,w,h)
        draw.RoundedBox(10,0,0,w,h,Color(18,42,51))
        draw.RoundedBox(5,10,12,6,h-24,accent)
        draw.SimpleText("PYTHON / CORE 2.0","PyWire.QTitle",30,12,text)
        draw.SimpleText("PYTHON CORE 2.0  |  CPython + Holograms + EGP + WireLink","PyWire.QBody",32,58,dim)
    end
    local cards=vgui.Create("DPanel",scroll) cards:Dock(TOP) cards:SetTall(660) cards:DockMargin(0,0,0,10)
    cards.Paint=function() end
    local function variantSpec(key)
        local v=PYWIRE.VARIANTS[key]
        if not v then return nil end
        return {model=v.model, title=v.title, desc=v.desc, accent=v.accent, fn=function() spawnVariant(key) end}
    end
    local function cardRow(parent, left, right)
        local r=vgui.Create("DPanel",parent)
        r:Dock(TOP) r:SetTall(238) r:DockMargin(0,0,0,8)
        r.Paint=function() end
        local a=card(r,left.model,left.title,left.desc,left.fn,left.accent)
        local b=card(r,right.model,right.title,right.desc,right.fn,right.accent)
        a:Dock(LEFT) a:DockMargin(0,0,8,0) b:Dock(FILL)
        r.PerformLayout=function(self) a:SetWide(math.max(180,(self:GetWide()-8)/2)) end
        return r
    end
    local v1=variantSpec("v1")
    local v2=variantSpec("v2")
    local v3=variantSpec("v3")
    local v4=variantSpec("v4")
    if v1 and v2 then cardRow(cards,v1,v2) end
    if v3 and v4 then cardRow(cards,v3,v4) end
    local displayCard=card(cards,"models/pywire/python_display.mdl","VISUAL DISPLAY","Standalone 512x512 EGP-like emitter. Link it to a Python Core.",function() RunConsoleCommand("gm_spawnsent","pywire_display") end)
    displayCard:Dock(FILL)
    local guide=label(scroll,"QUICK START","PyWire.QNum",gold)
    guide:Dock(TOP) guide:SetTall(22) guide:DockMargin(0,4,0,4)
    local steps=label(scroll,"1 SPAWN a chip   2 E on the chip -> editor   3 R on the chip, R on a prop/EGP/Display to link","PyWire.QSmall",dim)
    steps:Dock(TOP) steps:SetWrap(true) steps:SetTall(34) steps:DockMargin(0,0,0,10)
    local controls=vgui.Create("DPanel",scroll)
    controls:Dock(TOP) controls:SetTall(44) controls:DockMargin(0,0,0,10)
    controls.Paint=function() end
    local tool=button(controls,"PYTHON TOOL",function()
        RunConsoleCommand("gmod_toolmode","pywire")
        RunConsoleCommand("use","gmod_tool")
        if spawnmenu.ActivateTool then spawnmenu.ActivateTool("pywire") end
    end)
    tool:Dock(LEFT) tool:SetWide(190) tool:DockMargin(0,0,8,0)
    local editor=button(controls,"EDIT AIMED CHIP",function() requestEditor(nil) end)
    editor:Dock(FILL)
    local title=label(scroll,"ACTIVE PYTHON CHIPS","PyWire.QSmall",dim)
    title:Dock(TOP) title:SetTall(24) title:DockMargin(0,2,0,4)
    local list=vgui.Create("DListView",scroll)
    list:Dock(TOP) list:SetTall(170)
    list:AddColumn("Chip")
    list:AddColumn("Status")
    list:AddColumn("Program display")
    list:SetMultiSelect(false)
    local function refresh()
        list:Clear()
        for _,ent in ipairs(ents.FindByClass("pywire_chip")) do
            local owner=ent:GetChipOwner()
            if owner==LocalPlayer() or LocalPlayer():IsSuperAdmin() then
                local line=list:AddLine("#"..ent:EntIndex(),ent:GetChipStatus(),ent:GetChipText())
                line.PWChip=ent
            end
        end
    end
    list.DoDoubleClick=function(_,_,line) requestEditor(line.PWChip) end
    list.DoLeftClick=function(_,_,line) if IsValid(line) then list:SetSelected(line) end end
    local row=button(scroll,"REFRESH / DOUBLE CLICK TO EDIT",refresh,32)
    row:Dock(TOP) row:DockMargin(0,7,0,0)
    local deleteRow=vgui.Create("DPanel",scroll)
    deleteRow:Dock(TOP) deleteRow:SetTall(36) deleteRow:DockMargin(0,4,0,0) deleteRow.Paint=function() end
    local deleteBtn=button(deleteRow,"DELETE SELECTED CHIP",function()
        local line=list:GetSelected()
        if IsValid(line) and IsValid(line.PWChip) then deleteChip(line.PWChip) refresh() end
    end,32)
    deleteBtn:Dock(FILL)
    refresh()
    return root
end
spawnmenu.AddCreationTab("Python",openTab,"icon16/script_code.png",10000,"Python Core scripting")
