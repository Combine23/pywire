include("shared.lua")
function ENT:Draw()
    self:DrawModel()
    if not PYWIRE or not PYWIRE.DrawCanvas then return end
    local origin=self:GetPos()+Vector(0,0,65)
    if EyePos():DistToSqr(origin)>1000*1000 then return end
    local a=EyeAngles()
    a:RotateAroundAxis(a:Forward(),90)
    a:RotateAroundAxis(a:Right(),90)
    cam.Start3D2D(origin,a,0.12)
        draw.RoundedBox(12,-268,-298,536,566,Color(8,16,26,242))
        surface.SetDrawColor(43,200,226,220)
        surface.DrawOutlinedRect(-268,-298,536,566,3)
        draw.SimpleText("PYTHON / VISUAL DISPLAY","PyWire.DisplayHeader",-249,-291,Color(126,231,249))
        PYWIRE.DrawCanvas(self,-256,-256)
    cam.End3D2D()
end
