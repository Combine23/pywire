local P=PYWIRE
P.CanvasCache=P.CanvasCache or setmetatable({}, {__mode="k"})
surface.CreateFont("PyWire.DisplayHeader",{font="Trebuchet MS",size=25,weight=900})
local fonts={}
local function canvasFont(size)
    size=math.Clamp(math.floor(tonumber(size) or 24),8,80)
    if not fonts[size] then
        local font="PyWire.EGP."..size
        surface.CreateFont(font,{font="Consolas",size=size,weight=600,extended=true})
        fonts[size]=font
    end
    return fonts[size]
end
net.Receive("pywire_canvas",function()
    local display=net.ReadEntity()
    local raw=net.ReadString()
    if not IsValid(display) or display:GetClass()~="pywire_display" or #raw>24000 then return end
    P.CanvasCache[display]=util.JSONToTable(raw,false,true) or {}
end)
local function poly(points)
    draw.NoTexture()
    surface.DrawPoly(points)
end
local function rgba(data)
    return Color(data[1] or 255,data[2] or 255,data[3] or 255,data[4] or 255)
end
function P.DrawCanvas(display,x,y)
    local objs=IsValid(display:GetSourceChip()) and P.CanvasCache[display] or nil
    surface.SetDrawColor(9,16,27,255)
    surface.DrawRect(x,y,512,512)
    if not objs or #objs==0 then
        draw.SimpleText("PYTHON DISPLAY",canvasFont(30),x+256,y+210,Color(100,210,230),TEXT_ALIGN_CENTER)
        draw.SimpleText("LINK WITH PYTHON TOOL",canvasFont(18),x+256,y+265,Color(155,181,198),TEXT_ALIGN_CENTER)
        return
    end
    for i,ob in ipairs(objs) do
        if i>64 then break end
        local c=rgba(ob.color or {})
        surface.SetDrawColor(c)
        local cx,cy=x+(ob.x or 0),y+(ob.y or 0)
        if ob.kind=="box" then
            draw.NoTexture()
            surface.DrawTexturedRectRotated(cx,cy,ob.w or 0,ob.h or 0,-(ob.angle or 0))
        elseif ob.kind=="circle" then
            local points={}
            for k=0,35 do
                local a=math.rad(k*10)
                points[#points+1]={x=cx+math.cos(a)*(ob.w or 0)/2,y=cy+math.sin(a)*(ob.h or 0)/2}
            end
            poly(points)
        elseif ob.kind=="line" then
            local ex,ey=x+(ob.x2 or 0),y+(ob.y2 or 0)
            local dx,dy=ex-cx,ey-cy
            local len=math.sqrt(dx*dx+dy*dy)
            if len>0 then
                local w=(ob.width or 1)/2
                local sx,sy=-dy/len*w,dx/len*w
                poly({{x=cx+sx,y=cy+sy},{x=ex+sx,y=ey+sy},{x=ex-sx,y=ey-sy},{x=cx-sx,y=cy-sy}})
            end
        elseif ob.kind=="text" then
            draw.SimpleText(ob.text or "",canvasFont(ob.size),cx,cy,c,TEXT_ALIGN_LEFT,TEXT_ALIGN_TOP)
        end
    end
end
