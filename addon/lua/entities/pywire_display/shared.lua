ENT.Type="anim"
ENT.Base="base_anim"
ENT.PrintName="Python Display / Emitter"
ENT.Category="PyWire / Python"
ENT.Spawnable=true
ENT.AdminOnly=false
ENT.RenderGroup=RENDERGROUP_BOTH
function ENT:SetupDataTables()
    self:NetworkVar("Entity",0,"DisplayOwner")
    self:NetworkVar("Entity",1,"SourceChip")
end
