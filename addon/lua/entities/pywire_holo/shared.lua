ENT.Type="anim"
ENT.Base="base_anim"
ENT.PrintName="Python Hologram"
ENT.Spawnable=false
ENT.AdminOnly=false
ENT.RenderGroup=RENDERGROUP_TRANSLUCENT
function ENT:SetupDataTables()
    self:NetworkVar("Vector",0,"HoloScale")
end
