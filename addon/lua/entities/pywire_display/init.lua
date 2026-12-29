AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")
function ENT:Initialize()
    local model="models/pywire/python_display.mdl"
    self:SetModel(util.IsValidModel(model) and model or "models/props_lab/monitor01b.mdl")
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)
    local phys=self:GetPhysicsObject()
    if IsValid(phys) then phys:Wake() end
end
function ENT:SpawnFunction(ply,tr)
    if not tr.Hit or not PYWIRE.Allowed(ply) or #ents.FindByClass("pywire_display")>=24 then return end
    local ent=ents.Create("pywire_display")
    if not IsValid(ent) then return end
    ent:SetPos(tr.HitPos+tr.HitNormal*8)
    ent:SetAngles(Angle(0,ply:EyeAngles().y,0))
    ent:SetDisplayOwner(ply)
    ent:SetCreator(ply)
    ent:Spawn()
    ent:Activate()
    ply:AddCleanup("pywire_chips",ent)
    return ent
end
function ENT:Use(ply)
    local chip=self:GetSourceChip()
    if IsValid(chip) then PYWIRE.SendEditor(ply,chip)
    else PYWIRE.Notice(ply,"Link this display: Python tool, Reload on chip, Reload on display.") end
end
function ENT:OnRemove()
    local chip=self:GetSourceChip()
    if IsValid(chip) and chip.PWEGP==self then chip.PWEGP=nil end
end
