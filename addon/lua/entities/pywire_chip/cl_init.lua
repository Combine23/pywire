include("shared.lua")

surface.CreateFont("PyWire.WorldTitle", {font = "Trebuchet MS", size = 42, weight = 900})
surface.CreateFont("PyWire.WorldSmall", {font = "Consolas", size = 27, weight = 600})

function ENT:Draw()
    self:DrawModel()
    if not IsValid(LocalPlayer()) or EyePos():DistToSqr(self:GetPos()) > 450 * 450 then return end
    local status = self:GetChipStatus()
    local rgb=self:GetChipAccent()
    local accent = Color(rgb.x,rgb.y,rgb.z)
    if status == "ERROR" or status == "OFFLINE" then accent = Color(255, 100, 106)
    elseif not self:GetChipRunning() then accent = Color(80, 205, 255) end
    local angle = EyeAngles()
    angle:RotateAroundAxis(angle:Forward(), 90)
    angle:RotateAroundAxis(angle:Right(), 90)
    cam.Start3D2D(self:GetPos() + Vector(0, 0, 1.3), angle, 0.028)
        draw.RoundedBox(10, -175, -60, 350, 115, Color(12, 18, 30, 235))
        draw.RoundedBox(3, -175, -60, 6, 115, accent)
        draw.SimpleText("PYTHON / 2.0", "PyWire.WorldTitle", -151, -50, Color(234, 244, 255))
        draw.SimpleText(status .. "  |  #" .. self:GetChipTick(), "PyWire.WorldSmall", -151, -2, accent)
        draw.SimpleText(self:GetChipText(), "PyWire.WorldSmall", -151, 27, Color(205, 220, 236))
    cam.End3D2D()
end
