local P = PYWIRE
local C = {
    bg = Color(14, 19, 30), panel = Color(23, 31, 46), field = Color(10, 15, 24),
    edge = Color(48, 64, 83), ink = Color(228, 239, 250), dim = Color(147, 169, 191),
    cyan = Color(54, 184, 237), green = Color(59, 218, 156),
    red = Color(244, 102, 112), gold = Color(238, 183, 99),
}
surface.CreateFont("PyWire.Title", {font = "Trebuchet MS", size = 25, weight = 900})
surface.CreateFont("PyWire.UI", {font = "Trebuchet MS", size = 17, weight = 600})
surface.CreateFont("PyWire.Small", {font = "Trebuchet MS", size = 15, weight = 500})
surface.CreateFont("PyWire.Code", {font = "Consolas", size = 17, weight = 500, extended = true})
surface.CreateFont("PyWire.Log", {font = "Consolas", size = 15, weight = 500, extended = true})
file.CreateDir("pywire_programs")

local function panel(parent, color)
    local p = vgui.Create("DPanel", parent)
    p.Paint = function(_, w, h) draw.RoundedBox(7, 0, 0, w, h, color or C.panel) end
    return p
end

local function label(parent, value, font, color)
    local l = vgui.Create("DLabel", parent)
    l:SetText(value)
    l:SetFont(font or "PyWire.UI")
    l:SetTextColor(color or C.ink)
    l:SetContentAlignment(4)
    return l
end

local function btn(parent, title, width, tint, onClick)
    local b = vgui.Create("DButton", parent)
    b:SetText("")
    b:SetWide(width)
    b:Dock(LEFT)
    b:DockMargin(0, 0, 6, 0)
    b.Paint = function(self, w, h)
        local col = tint or C.edge
        if self:IsHovered() then col = Color(math.min(col.r + 21, 255), math.min(col.g + 21, 255), math.min(col.b + 21, 255)) end
        draw.RoundedBox(5, 0, 0, w, h, col)
        draw.SimpleText(title, "PyWire.UI", w / 2, h / 2, tint and C.bg or C.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    b.DoClick = onClick
    return b
end

local function entry(parent, readonly)
    local e = vgui.Create("DTextEntry", parent)
    e:SetMultiline(true)
    e:SetFont(readonly and "PyWire.Log" or "PyWire.Code")
    e:SetEditable(not readonly)
    e:SetTextColor(C.ink)
    e:SetCursorColor(C.cyan)
    e:SetHighlightColor(Color(39, 88, 115))
    if e.SetVerticalScrollbarEnabled then e:SetVerticalScrollbarEnabled(true) end
    e.Paint = function(self, w, h)
        draw.RoundedBox(5, 0, 0, w, h, C.field)
        self:DrawTextEntryText(C.ink, Color(39, 88, 115), C.cyan)
        surface.SetDrawColor(C.edge)
        surface.DrawOutlinedRect(0, 0, w, h)
    end
    return e
end

local function frameTitle(window, title, subtitle)
    window:SetTitle("")
    window:ShowCloseButton(false)
    window:DockPadding(12, 63, 12, 12)
    window.Paint = function(_, w, h)
        draw.RoundedBox(10, 0, 0, w, h, C.bg)
        draw.SimpleText(title, "PyWire.Title", 17, 13, C.ink)
        draw.SimpleText(subtitle, "PyWire.Small", 18, 42, C.dim)
        surface.SetDrawColor(C.edge)
        surface.DrawLine(12, 57, w - 12, 57)
    end
    local close = vgui.Create("DButton", window)
    close:SetText("")
    close:SetSize(39, 32)
    close.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, self:IsHovered() and C.red or C.panel)
        draw.SimpleText("X", "PyWire.UI", w / 2, h / 2, C.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    close.DoClick = function() window:Close() end
    local old = window.PerformLayout
    window.PerformLayout = function(self, w, h)
        if old then old(self, w, h) end
        close:SetPos(self:GetWide() - 51, 12)
    end
end

local function help()
    local f = vgui.Create("DFrame")
    f:SetSize(math.min(ScrW() - 40, 700), math.min(ScrH() - 40, 610))
    f:Center()
    frameTitle(f, "PYWIRE / API", "Restricted CPython 3 - local bridge required")
    f:MakePopup()
    local scroll = vgui.Create("DScrollPanel", f)
    scroll:Dock(FILL)
    local text = label(scroll, [=[
PROGRAM STRUCTURE
def on_start(ctx):   called once after Run or Reset
def on_tick(ctx):    called each interval (also by Step)
Top-level statements execute on every tick. Keep persistent data in ctx.state.

SIGNALS
ctx.input("A")                 read A, B, C or D
ctx.output("A", value)         write numeric output
ctx.inputs                     snapshot of all numeric inputs
ctx.state["name"] = value      persistent JSON-compatible data

GAME API
ctx.position / ctx.velocity    (x, y, z) tuples
ctx.owner_position             owner position tuple
ctx.dt / ctx.time / ctx.tick   timing and tick number
ctx.text("message")            chip display text
ctx.color(r, g, b)             chip body colour, 0-255
ctx.force(x, y, z)             apply bounded force to this chip
ctx.set_interval(0.5)          interval 0.25-10 seconds
ctx.stop()                     pause program
print("hello", value)          editor console

PYTHON
Functions, if/else, loops, lists, tuples, dictionaries, f-strings,
comprehensions, standard basic builtins, import math.
No arbitrary imports, file access, OS commands, classes or private attributes.

WIREMOD (optional)
Inputs: A B C D Run Stop Reset
Outputs: A B C D Running Error Tick
Run / Stop / Reset react to rising edges. Run starts with fresh state.

Use singleplayer for local programming. Save .txt programs with Save.
]=], "PyWire.Code", C.ink)
    text:Dock(TOP)
    text:DockMargin(8, 5, 8, 12)
    text:SetWrap(true)
    text:SetAutoStretchVertical(true)
end

local function readSnapshot(hasSource)
    local d = {}
    d.ent = net.ReadEntity()
    if hasSource then d.source = net.ReadString() end
    d.interval = net.ReadFloat()
    d.status = net.ReadString()
    d.text = net.ReadString()
    d.tick = net.ReadUInt(32)
    d.running = net.ReadBool()
    d.online = net.ReadBool()
    d.python = net.ReadString()
    d.wire = net.ReadBool()
    d.ports = {}
    for _, name in ipairs(P.PORTS) do d.ports[name] = {net.ReadFloat(), net.ReadFloat()} end
    d.log = net.ReadString()
    d.visual = util.JSONToTable(net.ReadString(),false,true) or {}
    return d
end

local function sendAction(ui, action)
    if not IsValid(ui.ent) then return end
    local source = ui.code:GetValue()
    if action == "stop" or action == "reset" then source = "" end
    if #source > P.MAX_SOURCE then notification.AddLegacy("PyWire: source exceeds 24 KB", NOTIFY_ERROR, 4) return end
    net.Start("pywire_action")
    net.WriteEntity(ui.ent)
    net.WriteString(action)
    net.WriteFloat(ui.interval:GetValue())
    net.WriteString(source)
    net.SendToServer()
end

local function applySnapshot(ui, d)
    if not IsValid(ui.frame) or d.ent ~= ui.ent then return end
    ui.status:SetText(d.status .. "   |   Tick " .. d.tick)
    local statusColor = C.dim
    if d.running then statusColor = C.green
    elseif d.status == "ERROR" or d.status == "OFFLINE" then statusColor = C.red
    elseif d.status == "CHECK OK" or d.status == "STEP DONE" then statusColor = C.cyan end
    ui.status:SetTextColor(statusColor)
    ui.bridge:SetText(d.online and ("ONLINE  /  Python " .. d.python) or "OFFLINE  /  start bridge")
    ui.bridge:SetTextColor(d.online and C.green or C.red)
    ui.wire:SetText(d.wire and "Wiremod connected" or "Wiremod not installed")
    ui.wire:SetTextColor(d.wire and C.green or C.dim)
    ui.display:SetText("DISPLAY  " .. d.text)
    for _, port in ipairs(P.PORTS) do
        ui.portLabels[port]:SetText(string.format("%s    %9.2f    %9.2f", port, d.ports[port][1], d.ports[port][2]))
    end
    if ui.log:GetValue() ~= d.log then
        ui.log:SetText(d.log)
        if ui.log.SetCaretPos then ui.log:SetCaretPos(#d.log) end
    end
end

local function replaceCode(ui, text)
    local function replace()
        if not IsValid(ui.code) then return end
        ui.code:SetText(text)
        ui.code:RequestFocus()
    end
    if ui.code:GetValue() ~= text and string.Trim(ui.code:GetValue()) ~= "" then
        Derma_Query("Replace the current editor text? Save it first if needed.", "PyWire", "Replace", replace, "Cancel")
    else replace() end
end

local function saveProgram(ui)
    Derma_StringRequest("Save Python program", "Name (letters, numbers, _, -)", "program", function(name)
        name = string.Trim(name or "")
        if not string.match(name, "^[%w_-]+$") or #name > 48 then
            notification.AddLegacy("Invalid filename.", NOTIFY_ERROR, 3)
            return
        end
        local source = ui.code:GetValue()
        if #source > P.MAX_SOURCE then notification.AddLegacy("Source exceeds 24 KB.", NOTIFY_ERROR, 3) return end
        local path = "pywire_programs/" .. string.lower(name) .. ".txt"
        local function save()
            file.Write(path, source)
            notification.AddLegacy("Saved: " .. name .. ".txt", NOTIFY_GENERIC, 3)
        end
        if file.Exists(path, "DATA") then Derma_Query("Overwrite this program?", "PyWire", "Overwrite", save, "Cancel")
        else save() end
    end)
end

local function openProgram(ui)
    local files = file.Find("pywire_programs/*.txt", "DATA")
    local menu = DermaMenu()
    if #files == 0 then menu:AddOption("No saved programs", function() end) end
    for _, filename in ipairs(files) do
        local selected = filename
        menu:AddOption(selected, function()
            local content = file.Read("pywire_programs/" .. selected, "DATA")
            if content then replaceCode(ui, content) end
        end)
    end
    menu:Open()
end

local function openEditor(d)
    if not IsValid(d.ent) then return end
    if P.Editor and IsValid(P.Editor.frame) then P.Editor.frame:Close() end
    local ui = {ent = d.ent, portLabels = {}}
    P.Editor = ui
    local f = vgui.Create("DFrame")
    ui.frame = f
    f:SetSize(math.min(ScrW() - 32, 1120), math.min(ScrH() - 35, 750))
    f:SetMinWidth(790)
    f:SetMinHeight(490)
    f:SetSizable(true)
    f:Center()
    frameTitle(f, "PYWIRE / Python Studio", "Chip #" .. d.ent:EntIndex() .. "   |   CPython programming environment")
    f:MakePopup()

    local toolbar = panel(f)
    toolbar:Dock(TOP) toolbar:SetTall(37) toolbar:DockMargin(0, 0, 0, 8)
    toolbar:DockPadding(5, 4, 5, 4)
    btn(toolbar, "RUN", 67, C.green, function() sendAction(ui, "run") end)
    btn(toolbar, "STEP", 65, C.cyan, function() sendAction(ui, "step") end)
    btn(toolbar, "CHECK", 74, nil, function() sendAction(ui, "check") end)
    btn(toolbar, "STOP", 66, C.red, function() sendAction(ui, "stop") end)
    btn(toolbar, "RESET", 71, nil, function() sendAction(ui, "reset") end)
    btn(toolbar, "SAVE", 62, nil, function() saveProgram(ui) end)
    btn(toolbar, "OPEN", 62, nil, function() openProgram(ui) end)
    btn(toolbar, "API", 51, nil, help)
    local examples = vgui.Create("DComboBox", toolbar)
    examples:Dock(FILL)
    examples:SetValue("Load example...")
    examples:SetSortItems(false)
    for _, ex in ipairs(P.EXAMPLES) do examples:AddChoice(ex.name, ex.code) end
    examples.OnSelect = function(_, index, value, code) replaceCode(ui, code) end

    local consolePanel = panel(f)
    consolePanel:Dock(BOTTOM) consolePanel:SetTall(135) consolePanel:DockMargin(0, 8, 0, 0)
    consolePanel:DockPadding(7, 5, 7, 7)
    local consoleHead = label(consolePanel, "CONSOLE / Python output", "PyWire.UI", C.dim)
    consoleHead:Dock(TOP) consoleHead:SetTall(25)
    ui.log = entry(consolePanel, true)
    ui.log:Dock(FILL)

    local side = panel(f)
    side:Dock(RIGHT) side:SetWide(260) side:DockMargin(8, 0, 0, 0)
    side:DockPadding(10, 10, 10, 10)
    local title = label(side, "CHIP STATUS", "PyWire.UI", C.dim)
    title:Dock(TOP) title:SetTall(24)
    ui.status = label(side, "IDLE", "PyWire.Title", C.cyan)
    ui.status:Dock(TOP) ui.status:SetTall(34)
    ui.bridge = label(side, "", "PyWire.Small", C.dim)
    ui.bridge:Dock(TOP) ui.bridge:SetTall(25)
    ui.wire = label(side, "", "PyWire.Small", C.dim)
    ui.wire:Dock(TOP) ui.wire:SetTall(25)
    ui.display = label(side, "", "PyWire.Small", C.ink)
    ui.display:Dock(TOP) ui.display:SetTall(28)
    local intervalLabel = label(side, "TICK INTERVAL (seconds)", "PyWire.UI", C.dim)
    intervalLabel:Dock(TOP) intervalLabel:DockMargin(0, 8, 0, 0) intervalLabel:SetTall(22)
    ui.interval = vgui.Create("DNumSlider", side)
    ui.interval:Dock(TOP) ui.interval:SetTall(35)
    ui.interval:SetText("Delay")
    ui.interval:SetMin(0.25) ui.interval:SetMax(10) ui.interval:SetDecimals(2)
    ui.interval:SetValue(d.interval)
    if IsValid(ui.interval.Label) then ui.interval.Label:SetTextColor(C.ink) end
    local head = label(side, "PORT     INPUT      OUTPUT", "PyWire.Code", C.dim)
    head:Dock(TOP) head:DockMargin(0, 10, 0, 0) head:SetTall(26)
    for _, port in ipairs(P.PORTS) do
        local l = label(side, port, "PyWire.Log", C.ink)
        l:Dock(TOP) l:SetTall(28)
        ui.portLabels[port] = l
    end
    local hint = label(side, "Run resets state. Step executes one tick. Save keeps your source in garrysmod/data/pywire_programs.", "PyWire.Small", C.dim)
    hint:Dock(TOP) hint:DockMargin(0, 12, 0, 0)
    hint:SetWrap(true) hint:SetAutoStretchVertical(true)

    local editor = panel(f)
    editor:Dock(FILL) editor:DockPadding(7, 5, 7, 7)
    local meta = label(editor, "PROGRAM / Python 3", "PyWire.UI", C.dim)
    meta:Dock(TOP) meta:SetTall(27)
    ui.code = entry(editor, false)
    ui.code:Dock(FILL)
    ui.code:SetText(d.source or P.DEFAULT_CODE)
    meta.Think = function(self)
        if IsValid(ui.code) then self:SetText("PROGRAM / Python 3     " .. #ui.code:GetValue() .. " / 24000 bytes") end
    end
    local originalKey = ui.code.OnKeyCodeTyped
    ui.code.OnKeyCodeTyped = function(self, key)
        if key == KEY_TAB and self.GetCaretPos and self.SetCaretPos then
            local pos = self:GetCaretPos()
            local value = self:GetValue()
            self:SetText(string.sub(value, 1, pos) .. "    " .. string.sub(value, pos + 1))
            self:SetCaretPos(pos + 4)
            return
        end
        if originalKey then originalKey(self, key) end
    end
    local oldThink = f.Think
    f.Think = function(self)
        if oldThink then oldThink(self) end
        if not IsValid(ui.ent) then self:Close() end
    end
    applySnapshot(ui, d)
    ui.code:RequestFocus()
end

P.OpenLegacyEditor=openEditor
P.ApplyLegacySnapshot=applySnapshot
P.ReadSnapshot=readSnapshot
net.Receive("pywire_open", function() openEditor(readSnapshot(true)) end)
net.Receive("pywire_update", function()
    local d = readSnapshot(false)
    if P.Editor then applySnapshot(P.Editor, d) end
end)
net.Receive("pywire_notice", function()
    local msg = net.ReadString()
    notification.AddLegacy(msg, NOTIFY_GENERIC, 5)
    chat.AddText(C.cyan, "[PyWire] ", C.ink, msg)
end)
