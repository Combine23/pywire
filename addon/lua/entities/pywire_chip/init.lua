AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

function ENT:Initialize()
    local variant = PYWIRE.pendingChipVariant
    local model="models/pywire/python_chip.mdl"
    if istable(PYWIRE.VARIANTS) and PYWIRE.VARIANTS[variant] then
        model = PYWIRE.VARIANTS[variant].model
    end
    PYWIRE.pendingChipVariant = nil
    self:SetModel(util.IsValidModel(model) and model or "models/props_lab/reciever01b.mdl")
    -- Chip footprint target: 0.25 world units per side (square; 0.25 / 45 units across).
    -- SetModelScale accepts only one number (uniform); the chip is 45 x 45 units,
    -- so a uniform scale of 0.25/45 gives exactly 0.25 x 0.25.
    self:SetModelScale(0.25/45)
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)
    self:SetColor(Color(255, 255, 255))
    self:SetChipAccent(Vector(50,210,240))
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then phys:Wake() end
    PYWIRE.InitializeChip(self)
end

function ENT:SpawnFunction(ply, tr, class)
    if not tr.Hit then return end
    return PYWIRE.SpawnChip(ply, tr, class or "pywire_chip")
end

function ENT:Use(ply)
    if IsValid(ply) and ply:IsPlayer() then
        PYWIRE.SendEditor(ply, self)
    end
end

function ENT:TriggerInput(name, value)
    PYWIRE.WireInput(self, name, value)
end

function ENT:Think()
    if PYWIRE and PYWIRE.ThinkChip then PYWIRE.ThinkChip(self) end
    self:NextThink(CurTime() + 0.05)
    return true
end

function ENT:OnRemove()
    if PYWIRE then PYWIRE.Cancel(self) PYWIRE.ReleaseVisual(self,true) end
    if WireLib and WireLib.Remove then WireLib.Remove(self) end
end
