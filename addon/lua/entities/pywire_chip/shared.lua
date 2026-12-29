ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Python / Core 2.0"
ENT.Author = "PyWire"
ENT.Category = "PyWire / Python"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
    self:NetworkVar("Entity", 0, "ChipOwner")
    self:NetworkVar("String", 0, "ChipStatus")
    self:NetworkVar("String", 1, "ChipText")
    self:NetworkVar("Bool", 0, "ChipRunning")
    self:NetworkVar("Int", 0, "ChipTick")
    self:NetworkVar("Vector", 0, "ChipAccent")
end
