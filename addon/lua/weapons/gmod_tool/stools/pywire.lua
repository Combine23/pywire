TOOL.Category = "PyWire"
TOOL.Name = "#tool.pywire.name"
TOOL.Command = nil
TOOL.ConfigName = ""

if CLIENT then
    language.Add("tool.pywire.name", "Python Core 2.0")
    language.Add("tool.pywire.desc", "Spawn, program or link a Python chip")
    language.Add("tool.pywire.0", "LMB: spawn/edit. RMB: editor. Reload chip then Reload prop/EGP: link.")
end

function TOOL:LeftClick(tr)
    if CLIENT then return true end
    local ply = self:GetOwner()
    if IsValid(tr.Entity) and tr.Entity:GetClass() == "pywire_chip" then
        PYWIRE.SendEditor(ply, tr.Entity)
        return true
    end
    if not tr.Hit then return false end
    local ent = PYWIRE.SpawnChip(ply, tr, "pywire_chip")
    if not IsValid(ent) then return false end
    undo.Create("PyWire Chip")
    undo.AddEntity(ent)
    undo.SetPlayer(ply)
    undo.Finish()
    timer.Simple(0.25, function()
        if IsValid(ply) and IsValid(ent) then PYWIRE.SendEditor(ply, ent) end
    end)
    return true
end

function TOOL:RightClick(tr)
    if not IsValid(tr.Entity) or tr.Entity:GetClass() ~= "pywire_chip" then return false end
    if SERVER then PYWIRE.SendEditor(self:GetOwner(), tr.Entity) end
    return true
end

function TOOL:Reload(tr)
    if CLIENT then return true end
    local ply=self:GetOwner()
    local ent=tr.Entity
    if IsValid(ent) and ent:GetClass()=="pywire_chip" then
        if PYWIRE.CanEdit(ply,ent) then
            ply.PWLinkChip=ent
            PYWIRE.Notice(ply,"Selected chip #"..ent:EntIndex()..". Reload a prop or EGP/display to link.")
            return true
        end
        return false
    end
    local chip=ply.PWLinkChip
    if not PYWIRE.CanEdit(ply,chip) then PYWIRE.Notice(ply,"Reload your Python chip first.") return false end
    if not IsValid(ent) or ent:IsWorld() then
        PYWIRE.SetLink(chip,"target",nil,ply)
        PYWIRE.SetLink(chip,"egp",nil,ply)
        return true
    end
    local lib=EGP or (E2Lib and E2Lib.EGP)
    local isEGP=lib and lib.ValidEGP and lib:ValidEGP(ent)
    local kind=(ent:GetClass()=="pywire_display" or isEGP) and "egp" or "target"
    return PYWIRE.SetLink(chip,kind,ent,ply)
end

function TOOL.BuildCPanel(panel)
    panel:Help("PYTHON CORE 2.0 / Programming system")
    panel:Help("Spawn a Python chip, then press E or right click it to open the editor.")
    panel:Help("Start the external CPython bridge before running code. Wiremod is optional.")
    panel:Help("Reload (R) the chip, then R a prop or EGP/display. R the world to unlink.")
end
