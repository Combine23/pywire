include("shared.lua")
function ENT:DrawTranslucent()
    local scale=self:GetHoloScale()
    if scale~=self.PWLastScale or self:GetModel()~=self.PWLastModel then
        local mat=Matrix()
        mat:Scale(scale)
        self:EnableMatrix("RenderMultiply",mat)
        local lo,hi=self:GetModelBounds()
        if lo and hi then
            self:SetRenderBounds(Vector(lo.x*scale.x,lo.y*scale.y,lo.z*scale.z),
                Vector(hi.x*scale.x,hi.y*scale.y,hi.z*scale.z))
        end
        self.PWLastScale=Vector(scale.x,scale.y,scale.z)
        self.PWLastModel=self:GetModel()
    end
    self:DrawModel()
end
