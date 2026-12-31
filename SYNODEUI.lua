local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService      = game:GetService("TextService")
local HttpService      = game:GetService("HttpService")
local GuiService       = game:GetService("GuiService")
local LocalPlayer      = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G
if env.__SynodeUI and env.__SynodeUI.Destroy then
    pcall(function() env.__SynodeUI:Destroy() end)
end

local Library = {
    Version = "1.1.0",
    Flags   = {},
    Options = {},
    Icons   = {},
    Theme   = {
        Accent       = Color3.fromRGB(0, 160, 214),
        Background   = Color3.fromRGB(16, 22, 26),
        Sidebar      = Color3.fromRGB(12, 17, 20),
        Element      = Color3.fromRGB(27, 36, 41),
        ElementHover = Color3.fromRGB(37, 49, 56),
        Card         = Color3.fromRGB(21, 28, 33),
        TabActive    = Color3.fromRGB(23, 35, 40),
        Stroke       = Color3.fromRGB(38, 50, 56),
        Text         = Color3.fromRGB(236, 241, 243),
        SubText      = Color3.fromRGB(160, 174, 180),
        OnAccent     = Color3.fromRGB(8, 20, 24),
        Success      = Color3.fromRGB(70, 214, 120),
        Warning      = Color3.fromRGB(255, 190, 60),
        Error        = Color3.fromRGB(255, 84, 96),
    },
    _themed    = {},
    _themeFns  = {},
    _conns     = {},
    _windows   = {},
    _notifs    = {},
    _notifN    = 0,
}
env.__SynodeUI = Library

Library.Mobile       = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
Library.HideKeybinds = Library.Mobile
Library.PerGame      = true


local function Create(class, props, children)
    local inst = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else inst[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    if parent then inst.Parent = parent end
    return inst
end

local function Tween(inst, props, time, style, dir)
    local tw = TweenService:Create(inst, TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function Apply(inst, props, animate, time)
    if animate then return Tween(inst, props, time) end
    for k, v in pairs(props) do inst[k] = v end
end

local function Bind(inst, prop, key)
    inst[prop] = Library.Theme[key]
    table.insert(Library._themed, { inst, prop, key })
end

local function OnTheme(fn)
    table.insert(Library._themeFns, fn)
end

local function Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Library._conns, c)
    return c
end

local function Fire(cb, ...)
    if type(cb) ~= "function" then return end
    local args = table.pack(...)
    task.spawn(function()
        local ok, err = pcall(cb, table.unpack(args, 1, args.n))
        if not ok then warn("[SynodeUI] callback error: " .. tostring(err)) end
    end)
end

local function Corner(parent, r)
    return Create("UICorner", { CornerRadius = r or UDim.new(0, 6), Parent = parent })
end

local function Stroke(parent, key, thickness)
    local s = Create("UIStroke", { Thickness = thickness or 1, Parent = parent })
    Bind(s, "Color", key or "Stroke")
    return s
end

local function ResolveIcon(icon, depth)
    depth = depth or 0
    if icon == nil or depth > 2 then return nil end
    if type(icon) == "number" then return "rbxassetid://" .. icon end
    if type(icon) == "string" then
        if Library.Icons[icon] then return ResolveIcon(Library.Icons[icon], depth + 1) end
        if icon:match("^%d+$") then return "rbxassetid://" .. icon end
        return icon
    end
    return nil
end

local function ToHex(c)
    return string.format("%02X%02X%02X",
        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function ParseHex(str)
    if type(str) ~= "string" then return nil end
    str = str:gsub("#", ""):gsub("%s", "")
    if #str == 3 then
        str = str:sub(1, 1):rep(2) .. str:sub(2, 2):rep(2) .. str:sub(3, 3):rep(2)
    end
    if not str:match("^%x%x%x%x%x%x$") then return nil end
    return Color3.fromRGB(tonumber(str:sub(1, 2), 16), tonumber(str:sub(3, 4), 16), tonumber(str:sub(5, 6), 16))
end

local function IsPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function IsMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function MakeDraggable(handle, target)
    local dragging, dragStart, startPos = false, nil, nil
    handle.InputBegan:Connect(function(input)
        if IsPress(input) then
            dragging  = true
            dragStart = input.Position
            startPos  = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    Connect(UserInputService.InputChanged, function(input)
        if dragging and IsMove(input) then
            local d = input.Position - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

local function MakeChevron(parent, size)
    size = size or 12
    local holder = Create("Frame", {
        Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1, Parent = parent,
    })
    local arm = size * 0.58
    for _, side in ipairs({ -1, 1 }) do
        local bar = Create("Frame", {
            Size = UDim2.fromOffset(arm, 2), AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(size / 2 + side * arm * 0.35, size / 2),
            Rotation = side == -1 and 45 or -45, BorderSizePixel = 0, Parent = holder,
        })
        Corner(bar, UDim.new(1, 0))
        Bind(bar, "BackgroundColor3", "SubText")
    end
    return holder
end


function Library:_getGui()
    if self.Gui and self.Gui.Parent then return self.Gui end
    local gui = Create("ScreenGui", {
        Name = "SynodeUI", ResetOnSpawn = false, IgnoreGuiInset = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000,
    })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    local ok = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    if not ok or not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
    self.Gui = gui
    Connect(UserInputService.InputChanged, function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then self:_moveTip() end
    end)
    return gui
end

function Library:_showTip(text, anchor)
    local gui = self:_getGui()
    self._tipAnchor = anchor
    if not self._tip or not self._tip.Parent then
        local f = Create("Frame", { Name = "Tooltip", Visible = false, ZIndex = 200, BorderSizePixel = 0, Parent = gui })
        Bind(f, "BackgroundColor3", "Element")
        Corner(f, UDim.new(0, 6)); Stroke(f, "Stroke")
        local t = Create("TextLabel", {
            Name = "T", BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 6), ZIndex = 201,
            Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = f,
        })
        Bind(t, "TextColor3", "Text")
        self._tip = f
    end
    local bounds = TextService:GetTextSize(text, 12, Enum.Font.Gotham, Vector2.new(220, 10000))
    self._tip.T.Text = text
    self._tip.T.Size = UDim2.fromOffset(bounds.X + 2, bounds.Y)
    self._tip.Size = UDim2.fromOffset(bounds.X + 20, bounds.Y + 12)
    self._tip.Visible = true
    self:_moveTip()
end

function Library:_hideTip()
    self._tipAnchor = nil
    if self._tip then self._tip.Visible = false end
end

function Library:_moveTip()
    local tip = self._tip
    if not tip or not tip.Visible or not self.Gui then return end
    local anchor = self._tipAnchor
    if anchor and anchor.Parent then
        local ap, asz, gs = anchor.AbsolutePosition, anchor.AbsoluteSize, self.Gui.AbsoluteSize
        tip.Position = UDim2.fromOffset(
            math.clamp(ap.X + asz.X - tip.AbsoluteSize.X, 6, math.max(6, gs.X - tip.AbsoluteSize.X - 6)),
            math.clamp(ap.Y + asz.Y + 8, 6, math.max(6, gs.Y - tip.AbsoluteSize.Y - 6)))
        return
    end
    local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
    local gs = self.Gui.AbsoluteSize
    tip.Position = UDim2.fromOffset(
        math.min(m.X + 14, gs.X - tip.AbsoluteSize.X - 6),
        math.min(m.Y + 18, gs.Y - tip.AbsoluteSize.Y - 6))
end

local function MakeInfo(parent, text)
    local f = Create("Frame", {
        Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(1, 0.5),
        BackgroundTransparency = 1, Parent = parent,
    })
    Corner(f, UDim.new(1, 0))
    Stroke(f, "SubText", 1.2)
    local t = Create("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "i",
        Font = Enum.Font.GothamBold, TextSize = 11, Parent = f,
    })
    Bind(t, "TextColor3", "SubText")
    f.MouseEnter:Connect(function() Library:_showTip(text) end)
    f.MouseLeave:Connect(function() Library:_hideTip() end)
    f.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            Library:_showTip(text, f)
            task.delay(3, function() if Library._tipAnchor == f then Library:_hideTip() end end)
        end
    end)
    return f
end


function Library:SetTheme(t)
    for k, v in pairs(t or {}) do self.Theme[k] = v end
    for _, b in ipairs(self._themed) do
        pcall(function() b[1][b[2]] = self.Theme[b[3]] end)
    end
    for _, fn in ipairs(self._themeFns) do pcall(fn) end
end

function Library:SetAccent(color)
    self:SetTheme({ Accent = color })
end


local NOTIF_W = 320

function Library:Notify(o)
    if type(o) == "string" then o = { Content = o } end
    o = o or {}
    local Theme = self.Theme
    local gui = self:_getGui()

    if not self._notifHolder or not self._notifHolder.Parent then
        local top = tostring(self.NotifyPosition or (self.Mobile and "TopRight" or "BottomRight")):find("Top") ~= nil
        local holder = Create("Frame", {
            Name = "Notifications", AnchorPoint = Vector2.new(1, top and 0 or 1),
            Position = UDim2.new(1, -18, top and 0 or 1, top and 18 or -18), Size = UDim2.new(0, NOTIF_W, 1, -36),
            BackgroundTransparency = 1, Parent = gui,
        })
        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = top and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom,
            SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), Parent = holder,
        })
        self._notifHolder = holder
    end

    local typeColors = { Info = Theme.Accent, Success = Theme.Success, Warning = Theme.Warning, Error = Theme.Error }
    local accent = o.Color or typeColors[o.Type or "Info"] or Theme.Accent
    local icon = ResolveIcon(o.Icon)
    local title = o.Title
    local content = o.Content or ""
    local duration = o.Duration
    if duration == nil then duration = 4 end

    local leftPad = 22 + (icon and 28 or 0)
    local textW = NOTIF_W - leftPad - 14
    local titleH = title and 18 or 0
    local contentH = 0
    if content ~= "" then
        contentH = TextService:GetTextSize(content, 13, Enum.Font.Gotham, Vector2.new(textW, 10000)).Y
    end
    local h = 14 + titleH + ((title and content ~= "") and 3 or 0) + contentH + 16
    h = math.max(h, 50)

    self._notifN = self._notifN + 1
    local wrapper = Create("Frame", {
        Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1,
        LayoutOrder = self._notifN, Parent = self._notifHolder,
    })
    local card = Create("Frame", {
        Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(1, 60, 0, 0),
        BackgroundColor3 = Theme.Background, BorderSizePixel = 0, ClipsDescendants = true, Parent = wrapper,
    })
    Corner(card, UDim.new(0, 8))
    Create("UIStroke", { Color = Theme.Stroke, Thickness = 1, Parent = card })

    local bar = Create("Frame", {
        Size = UDim2.new(0, 3, 1, -20), Position = UDim2.fromOffset(9, 10),
        BackgroundColor3 = accent, BorderSizePixel = 0, Parent = card,
    })
    Corner(bar, UDim.new(1, 0))

    if icon then
        Create("ImageLabel", {
            Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(22, 14),
            BackgroundTransparency = 1, Image = icon, ImageColor3 = accent, Parent = card,
        })
    end
    local y = 14
    if title then
        Create("TextLabel", {
            Size = UDim2.fromOffset(textW, 18), Position = UDim2.fromOffset(leftPad, y),
            BackgroundTransparency = 1, Text = title, Font = Enum.Font.GothamBold, TextSize = 14,
            TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
        })
        y = y + 18 + 3
    end
    if content ~= "" then
        Create("TextLabel", {
            Size = UDim2.fromOffset(textW, contentH), Position = UDim2.fromOffset(leftPad, y),
            BackgroundTransparency = 1, Text = content, Font = Enum.Font.Gotham, TextSize = 13,
            TextColor3 = Theme.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, Parent = card,
        })
    end

    local progress
    if duration and duration > 0 and duration ~= math.huge then
        progress = Create("Frame", {
            Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2),
            BackgroundColor3 = accent, BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = card,
        })
    end

    local click = Create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = card })

    local N = { Frame = wrapper }
    local dismissed = false
    function N:Dismiss()
        if dismissed then return end
        dismissed = true
        for i, n in ipairs(Library._notifs) do
            if n == N then table.remove(Library._notifs, i) break end
        end
        local tw = Tween(card, { Position = UDim2.new(1, 60, 0, 0) }, 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tw.Completed:Connect(function()
            local t2 = Tween(wrapper, { Size = UDim2.new(1, 0, 0, 0) }, 0.15)
            t2.Completed:Connect(function() wrapper:Destroy() end)
        end)
    end
    click.Activated:Connect(function() N:Dismiss() end)

    table.insert(self._notifs, N)
    if #self._notifs > 6 then self._notifs[1]:Dismiss() end

    Tween(card, { Position = UDim2.new(0, 0, 0, 0) }, 0.4, Enum.EasingStyle.Quint)
    if progress then
        Tween(progress, { Size = UDim2.new(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)
        task.delay(duration, function() N:Dismiss() end)
    end
    return N
end


local Elements = {}
Elements.__index = Elements

local function NewRow(container, height, noLine)
    container._order = container._order + 1
    local row = Create("Frame", {
        Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1,
        ClipsDescendants = true, LayoutOrder = container._order, Parent = container.Frame,
    })
    if not noLine then
        local line = Create("Frame", {
            Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BorderSizePixel = 0, Parent = row,
        })
        Bind(line, "BackgroundColor3", "Stroke")
    end
    return row
end

local function MakeLabel(parent, text, pos, size)
    local l = Create("TextLabel", {
        BackgroundTransparency = 1, Text = text, Font = Enum.Font.GothamMedium, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = pos, Size = size, Parent = parent,
    })
    Bind(l, "TextColor3", "Text")
    return l
end

local function SetFlag(o, v)
    if o.Flag then Library.Flags[o.Flag] = v end
end

local function Register(o, obj)
    if o.Flag then Library.Options[o.Flag] = obj end
end

local function LockScroll(container, locked)
    local w = container.Window
    local tab = w and w.ActiveTab
    if tab and tab.Page then tab.Page.ScrollingEnabled = not locked end
end

local function KeyWidget(parent, cfg, onPress, onRelease)
    local compact = cfg.Compact
    local H = compact and 24 or 28
    local minW = compact and 46 or 70

    local btn = Create("TextButton", {
        Size = UDim2.fromOffset(minW, H), AnchorPoint = Vector2.new(1, 0.5),
        Position = cfg.Position or UDim2.new(1, 0, 0.5, 0), AutoButtonColor = false, BorderSizePixel = 0,
        Font = Enum.Font.GothamMedium, TextSize = compact and 12 or 13, Text = "None", Parent = parent,
    })
    Bind(btn, "BackgroundColor3", "Element"); Bind(btn, "TextColor3", "Text")
    Corner(btn, UDim.new(0, 6))
    local st = Stroke(btn, "Stroke")
    if Library.HideKeybinds then btn.Visible = false end

    local W = { Button = btn, Flag = cfg.Flag, Value = "None" }
    local key, listening, down = nil, false, false

    local function render()
        local text = listening and "..." or (key or "None")
        btn.Text = text
        local w = TextService:GetTextSize(text, compact and 12 or 13, Enum.Font.GothamMedium, Vector2.new(1000, H)).X
        btn.Size = UDim2.fromOffset(math.max(minW, w + 26), H)
        st.Color = listening and Library.Theme.Accent or Library.Theme.Stroke
    end
    OnTheme(render)

    local function nameOf(input)
        if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name end
        if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
            return input.UserInputType.Name
        end
        return nil
    end

    local function setKey(k, silent)
        if typeof(k) == "EnumItem" then k = k.Name end
        if k == "None" or k == "" then k = nil end
        key = k
        W.Value = key or "None"
        if cfg.Flag then Library.Flags[cfg.Flag] = W.Value end
        render()
        if not silent then Fire(cfg.ChangedCallback, W.Value) end
    end

    function W:Set(k, silent) setKey(k, silent) end
    function W:Get() return key or "None" end

    btn.Activated:Connect(function()
        if listening then return end
        listening = true
        Library._listening = true
        render()
    end)

    Connect(UserInputService.InputBegan, function(input, processed)
        if listening then
            local n = nameOf(input)
            if not n then return end
            listening = false
            task.defer(function() Library._listening = false end)
            if n == "Escape" then render()
            elseif n == "Backspace" or n == "Delete" then setKey(nil)
            else setKey(n) end
            return
        end
        if processed or not key or nameOf(input) ~= key then return end
        down = true
        if onPress then onPress() end
    end)
    Connect(UserInputService.InputEnded, function(input)
        if down and key and nameOf(input) == key then
            down = false
            if onRelease then onRelease() end
        end
    end)

    setKey(cfg.Default, true)
    return W
end

function Elements:AddLabel(text)
    local row = NewRow(self, 36)
    local label = MakeLabel(row, tostring(text or "Label"), UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
    label.TextWrapped = true
    local obj = { Type = "Label", Frame = row }
    function obj:SetText(t) label.Text = tostring(t) end
    return obj
end

function Elements:AddToggle(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    local row = NewRow(self, 48)
    local btn = Create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = row })
    local kb = o.Keybind
    if kb == true then kb = {} end
    local kbShown = kb and not Library.HideKeybinds
    local label = MakeLabel(row, o.Name or "Toggle", UDim2.fromOffset(0, 0),
        UDim2.new(1, -(kbShown and 130 or (o.Info and 74 or 50)), 1, 0))

    local pill = Create("Frame", {
        Size = UDim2.fromOffset(40, 22), AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), BorderSizePixel = 0, Parent = row,
    })
    Corner(pill, UDim.new(1, 0)); Stroke(pill, "Stroke")
    local knob = Create("Frame", {
        Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = pill,
    })
    Corner(knob, UDim.new(1, 0))
    if o.Info then
        local i = MakeInfo(row, o.Info)
        if kb then
            local w = TextService:GetTextSize(o.Name or "Toggle", 14, Enum.Font.GothamMedium, Vector2.new(1000, 20)).X
            i.AnchorPoint = Vector2.new(0, 0.5)
            i.Position = UDim2.new(0, w + 8, 0.5, 0)
        else
            i.Position = UDim2.new(1, -52, 0.5, 0)
        end
    end

    local state = false
    local function render(animate)
        Apply(pill, { BackgroundColor3 = state and Library.Theme.Accent or Library.Theme.Element }, animate, 0.15)
        Apply(knob, { Position = UDim2.new(0, state and 22 or 4, 0.5, 0) }, animate, 0.15)
    end
    OnTheme(function() render(false) end)

    local obj = { Type = "Toggle", Frame = row, Flag = o.Flag }
    function obj:Set(v, silent)
        state = not not v
        obj.Value = state
        SetFlag(o, state)
        render(true)
        if not silent then Fire(o.Callback, state) end
    end
    function obj:Get() return state end
    function obj:SetName(t) label.Text = t end

    btn.Activated:Connect(function() obj:Set(not state) end)
    state = not not o.Default
    obj.Value = state
    SetFlag(o, state)
    render(false)
    Register(o, obj)

    if kb then
        local kmode = kb.Mode or "Toggle"
        local kflag = kb.Flag or (o.Flag and (o.Flag .. "_key")) or nil
        local W = KeyWidget(row, {
            Compact = true, Position = UDim2.new(1, -52, 0.5, 0), Default = kb.Default, Flag = kflag,
            ChangedCallback = kb.ChangedCallback,
        }, function()
            if kmode == "Hold" then obj:Set(true) else obj:Set(not state) end
        end, function()
            if kmode == "Hold" then obj:Set(false) end
        end)
        obj.Key = W
        Register({ Flag = kflag }, W)
        local function fitLabel()
            if W.Button.Visible then
                label.Size = UDim2.new(1, -(52 + W.Button.Size.X.Offset + 8), 1, 0)
            else
                label.Size = UDim2.new(1, -(o.Info and 74 or 50), 1, 0)
            end
        end
        W.Button:GetPropertyChangedSignal("Size"):Connect(fitLabel)
        fitLabel()
    end
    return obj
end

function Elements:AddSlider(o)
    o = o or {}
    local min, max = o.Min or 0, o.Max or 100
    local inc = o.Increment or 1
    local suffix = o.Suffix or ""
    local dec = tostring(inc):match("%.(%d+)")
    dec = dec and #dec or 0
    local KN = 14

    local row = NewRow(self, 62)
    MakeLabel(row, o.Name or "Slider", UDim2.fromOffset(0, 8), UDim2.new(1, -(o.Info and 102 or 80), 0, 20))
    if o.Info then
        local i = MakeInfo(row, o.Info)
        i.Position = UDim2.new(1, -78, 0, 18)
    end

    local box = Create("TextBox", {
        Size = UDim2.fromOffset(70, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 8),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = false, Text = "", Parent = row,
    })
    Bind(box, "TextColor3", "Text")

    local track = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 8), Position = UDim2.fromOffset(0, 40), BorderSizePixel = 0, Parent = row,
    })
    Bind(track, "BackgroundColor3", "Element"); Corner(track, UDim.new(1, 0))
    local fill = Create("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = track })
    Bind(fill, "BackgroundColor3", "Accent"); Corner(fill, UDim.new(1, 0))
    local knob = Create("Frame", {
        Size = UDim2.fromOffset(KN, KN), AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 2, Parent = track,
    })
    Corner(knob, UDim.new(1, 0))
    local hit = Create("TextButton", {
        Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1,
        Text = "", ZIndex = 3, Parent = row,
    })

    local value = min
    local function snap(v)
        v = math.clamp(v, min, max)
        v = min + math.floor((v - min) / inc + 0.5) * inc
        v = math.clamp(v, min, max)
        return tonumber(string.format("%." .. dec .. "f", v))
    end
    local function render(animate)
        local rel = (max == min) and 0 or (value - min) / (max - min)
        local off = (0.5 - rel) * KN
        Apply(fill, { Size = UDim2.new(rel, off, 1, 0) }, animate, 0.08)
        Apply(knob, { Position = UDim2.new(rel, off, 0.5, 0) }, animate, 0.08)
        box.Text = string.format("%." .. dec .. "f", value) .. suffix
    end

    local obj = { Type = "Slider", Frame = row, Flag = o.Flag }
    function obj:Set(v, silent)
        v = snap(tonumber(v) or value)
        local changed = v ~= value
        value = v
        obj.Value = v
        SetFlag(o, v)
        render(true)
        if changed and not silent then Fire(o.Callback, v) end
    end
    function obj:Get() return value end

    local dragging = false
    local function fromX(x)
        local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        obj:Set(min + (max - min) * rel)
    end
    hit.InputBegan:Connect(function(i)
        if IsPress(i) then dragging = true; LockScroll(self, true); fromX(i.Position.X) end
    end)
    Connect(UserInputService.InputEnded, function(i)
        if IsPress(i) then
            if dragging then LockScroll(self, false) end
            dragging = false
        end
    end)
    Connect(UserInputService.InputChanged, function(i)
        if dragging and IsMove(i) then fromX(i.Position.X) end
    end)
    box.Focused:Connect(function() box.Text = tostring(value) end)
    box.FocusLost:Connect(function() obj:Set(tonumber(box.Text)) end)

    value = snap(o.Default or min)
    obj.Value = value
    SetFlag(o, value)
    render(false)
    Register(o, obj)
    return obj
end

function Elements:AddButton(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    local row = NewRow(self, 56)
    local btn = Create("TextButton", {
        Size = UDim2.new(1, 0, 0, 38), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        AutoButtonColor = false, Text = o.Name or "Button", Font = Enum.Font.GothamMedium, TextSize = 14,
        BorderSizePixel = 0, Parent = row,
    })
    Bind(btn, "BackgroundColor3", "Element"); Bind(btn, "TextColor3", "Text")
    Corner(btn, UDim.new(0, 6))
    local st = Stroke(btn, "Stroke")

    btn.MouseEnter:Connect(function() Tween(btn, { BackgroundColor3 = Library.Theme.ElementHover }, 0.12) end)
    btn.MouseLeave:Connect(function() Tween(btn, { BackgroundColor3 = Library.Theme.Element }, 0.12) end)
    btn.Activated:Connect(function()
        st.Color = Library.Theme.Accent
        Tween(st, { Color = Library.Theme.Stroke }, 0.35)
        Fire(o.Callback)
    end)

    local obj = { Type = "Button", Frame = row }
    function obj:SetText(t) btn.Text = t end
    function obj:Fire() Fire(o.Callback) end
    return obj
end

function Elements:AddTextbox(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    local BW = 180
    local row = NewRow(self, 52)
    MakeLabel(row, o.Name or "Textbox", UDim2.fromOffset(0, 0), UDim2.new(1, -(BW + (o.Info and 34 or 12)), 1, 0))
    if o.Info then
        local i = MakeInfo(row, o.Info)
        i.Position = UDim2.new(1, -(BW + 10), 0.5, 0)
    end
    local box = Create("TextBox", {
        Size = UDim2.fromOffset(BW, 30), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        BorderSizePixel = 0, Text = tostring(o.Default or ""), PlaceholderText = o.Placeholder or "Type here...",
        ClearTextOnFocus = o.ClearOnFocus == true, Font = Enum.Font.Gotham, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
    })
    Bind(box, "BackgroundColor3", "Element"); Bind(box, "TextColor3", "Text")
    box.PlaceholderColor3 = Library.Theme.SubText
    OnTheme(function() box.PlaceholderColor3 = Library.Theme.SubText end)
    Corner(box, UDim.new(0, 6))
    local st = Stroke(box, "Stroke")
    Create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = box })

    if o.Numeric then
        box:GetPropertyChangedSignal("Text"):Connect(function()
            local clean = box.Text:gsub("[^%d%.%-]", "")
            if clean ~= box.Text then box.Text = clean end
        end)
    end
    box.Focused:Connect(function() Tween(st, { Color = Library.Theme.Accent }, 0.12) end)

    local obj = { Type = "Textbox", Frame = row, Flag = o.Flag, Value = box.Text }
    box.FocusLost:Connect(function(enter)
        Tween(st, { Color = Library.Theme.Stroke }, 0.12)
        obj.Value = box.Text
        SetFlag(o, box.Text)
        Fire(o.Callback, box.Text, enter)
        if o.ClearAfter then box.Text = "" end
    end)
    function obj:Set(t, silent)
        box.Text = tostring(t)
        obj.Value = box.Text
        SetFlag(o, box.Text)
        if not silent then Fire(o.Callback, box.Text, false) end
    end
    function obj:Get() return box.Text end
    SetFlag(o, box.Text)
    Register(o, obj)
    return obj
end

function Elements:AddDropdown(o)
    o = o or {}
    local multi = o.Multi == true
    local options = {}
    for _, v in ipairs(o.Options or {}) do table.insert(options, tostring(v)) end
    local ITEM_H, MAXV = 28, o.MaxVisible or 6
    local COLLAPSED = 72

    local row = NewRow(self, COLLAPSED)
    MakeLabel(row, o.Name or "Dropdown", UDim2.fromOffset(0, 6), UDim2.new(1, -30, 0, 22))
    if o.Info then
        local i = MakeInfo(row, o.Info)
        i.Position = UDim2.new(1, 0, 0, 17)
    end

    local box = Create("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 32), AutoButtonColor = false,
        Text = "", BorderSizePixel = 0, Parent = row,
    })
    Bind(box, "BackgroundColor3", "Element"); Corner(box, UDim.new(0, 6)); Stroke(box, "Stroke")
    local valueLabel = Create("TextLabel", {
        Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Text = "", Parent = box,
    })
    Bind(valueLabel, "TextColor3", "Text")
    local chev = MakeChevron(box, 12)
    chev.Position = UDim2.new(1, -18, 0.5, 0)

    local list = Create("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 0), BorderSizePixel = 0,
        ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = row,
    })
    Bind(list, "BackgroundColor3", "Element"); Bind(list, "ScrollBarImageColor3", "Accent")
    Corner(list, UDim.new(0, 6)); Stroke(list, "Stroke")
    Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
    Create("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = list })

    local open, current, selected, items = false, nil, {}, {}
    local listH = 0

    local function getValue()
        if not multi then return current end
        local out = {}
        for _, n in ipairs(options) do if selected[n] then table.insert(out, n) end end
        return out
    end
    local function display()
        if multi then
            local v = getValue()
            valueLabel.Text = #v > 0 and table.concat(v, ", ") or (o.Placeholder or "None")
        else
            valueLabel.Text = current or (o.Placeholder or "Select...")
        end
        for name, it in pairs(items) do
            local sel = (multi and selected[name]) or (not multi and current == name)
            it.label.TextColor3 = sel and Library.Theme.Accent or Library.Theme.Text
        end
    end
    OnTheme(display)

    local function resize(animate)
        listH = math.min(#options, MAXV) * ITEM_H + 4
        local h = open and (68 + listH + 8) or COLLAPSED
        Apply(row, { Size = UDim2.new(1, 0, 0, h) }, animate, 0.18)
        Apply(list, { Size = UDim2.new(1, 0, 0, open and listH or 0) }, animate, 0.18)
        Apply(chev, { Rotation = open and 180 or 0 }, animate, 0.18)
        if open then
            list.Visible = true
        elseif animate then
            task.delay(0.2, function() if not open then list.Visible = false end end)
        else
            list.Visible = false
        end
    end

    local obj = { Type = "Dropdown", Frame = row, Flag = o.Flag }
    local function commit(silent)
        local v = getValue()
        obj.Value = v
        SetFlag(o, v)
        display()
        if not silent then Fire(o.Callback, v) end
    end

    local function rebuild()
        for _, it in pairs(items) do it.btn:Destroy() end
        items = {}
        for i, name in ipairs(options) do
            local b = Create("TextButton", {
                Size = UDim2.new(1, 0, 0, ITEM_H), BackgroundTransparency = 1, Text = "",
                AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i, Parent = list,
            })
            Bind(b, "BackgroundColor3", "ElementHover")
            local t = Create("TextLabel", {
                Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
                Text = name, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, Parent = b,
            })
            b.MouseEnter:Connect(function() b.BackgroundTransparency = 0 end)
            b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
            b.Activated:Connect(function()
                if multi then
                    selected[name] = (not selected[name]) or nil
                    commit(false)
                else
                    current = name
                    commit(false)
                    open = false
                    resize(true)
                end
            end)
            items[name] = { btn = b, label = t }
        end
        display()
    end

    function obj:Set(v, silent)
        if multi then
            selected = {}
            for _, n in ipairs(type(v) == "table" and v or {}) do selected[tostring(n)] = true end
        else
            current = v ~= nil and tostring(v) or nil
        end
        commit(silent)
    end
    function obj:Get() return getValue() end
    function obj:Refresh(newOptions, keep)
        options = {}
        for _, v in ipairs(newOptions or {}) do table.insert(options, tostring(v)) end
        if not keep then current, selected = nil, {} end
        rebuild(); resize(open); commit(true)
    end
    function obj:Open(state) open = state; resize(true) end

    box.Activated:Connect(function() open = not open; resize(true) end)

    rebuild()
    if multi then
        for _, n in ipairs(type(o.Default) == "table" and o.Default or {}) do selected[tostring(n)] = true end
    elseif o.Default ~= nil then
        current = tostring(o.Default)
    end
    resize(false)
    commit(true)
    Register(o, obj)
    return obj
end

function Elements:AddColorPicker(o)
    o = o or {}
    local HEAD = 48
    local PANEL_H = 118 + 8 + 28
    local EXPANDED = HEAD + PANEL_H + 12

    local row = NewRow(self, HEAD)
    local head = Create("TextButton", { Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 1, Text = "", Parent = row })
    MakeLabel(row, o.Name or "Color", UDim2.fromOffset(0, 0), UDim2.new(1, -(o.Info and 156 or 128), 0, HEAD))
    local swatch = Create("Frame", {
        Size = UDim2.fromOffset(42, 22), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, HEAD / 2),
        BorderSizePixel = 0, Parent = row,
    })
    Corner(swatch, UDim.new(0, 6)); Stroke(swatch, "Stroke")
    local hexLabel = Create("TextLabel", {
        Size = UDim2.fromOffset(70, 20), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -52, 0, HEAD / 2),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
    })
    Bind(hexLabel, "TextColor3", "SubText")
    if o.Info then
        local i = MakeInfo(row, o.Info)
        i.Position = UDim2.new(1, -132, 0, HEAD / 2)
    end

    local panel = Create("Frame", {
        Size = UDim2.new(1, 0, 0, PANEL_H), Position = UDim2.fromOffset(0, HEAD), BackgroundTransparency = 1, Parent = row,
    })
    local sv = Create("Frame", { Size = UDim2.new(1, -28, 0, 118), BorderSizePixel = 0, Parent = panel })
    Corner(sv, UDim.new(0, 6))
    local white = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = sv })
    Corner(white, UDim.new(0, 6))
    Create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Parent = sv })
    Corner(black, UDim.new(0, 6))
    Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local svKnob = Create("Frame", {
        Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3, Parent = sv,
    })
    Corner(svKnob, UDim.new(1, 0))
    Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = svKnob })
    local svHit = Create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 4, Parent = sv })

    local hue = Create("Frame", {
        Size = UDim2.fromOffset(18, 118), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = panel,
    })
    Corner(hue, UDim.new(0, 6))
    Create("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0,     Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1,     Color3.fromRGB(255, 0, 0)),
        }),
        Parent = hue,
    })
    local hueKnob = Create("Frame", {
        Size = UDim2.new(1, 4, 0, 6), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 3, Parent = hue,
    })
    Corner(hueKnob, UDim.new(1, 0))
    Create("UIStroke", { Color = Color3.fromRGB(20, 20, 20), Thickness = 1, Parent = hueKnob })
    local hueHit = Create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 4, Parent = hue })

    local hexTitle = Create("TextLabel", {
        Size = UDim2.fromOffset(40, 28), Position = UDim2.fromOffset(0, 126), BackgroundTransparency = 1, Text = "Hex",
        Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel,
    })
    Bind(hexTitle, "TextColor3", "SubText")
    local hexBox = Create("TextBox", {
        Size = UDim2.new(1, -44, 0, 28), Position = UDim2.fromOffset(44, 126), BorderSizePixel = 0,
        Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false, Text = "",
        TextXAlignment = Enum.TextXAlignment.Left, Parent = panel,
    })
    Bind(hexBox, "BackgroundColor3", "Element"); Bind(hexBox, "TextColor3", "Text")
    Corner(hexBox, UDim.new(0, 6)); Stroke(hexBox, "Stroke")
    Create("UIPadding", { PaddingLeft = UDim.new(0, 10), Parent = hexBox })

    local h, s, v = 0, 1, 1
    local open = false
    local obj = { Type = "ColorPicker", Frame = row, Flag = o.Flag }

    local function color() return Color3.fromHSV(h, s, v) end
    local function render()
        local c = color()
        swatch.BackgroundColor3 = c
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svKnob.Position = UDim2.fromScale(s, 1 - v)
        hueKnob.Position = UDim2.fromScale(0.5, h)
        hexLabel.Text = "#" .. ToHex(c)
        if not hexBox:IsFocused() then hexBox.Text = ToHex(c) end
    end
    local function changed(silent)
        render()
        obj.Value = color()
        SetFlag(o, obj.Value)
        if not silent then Fire(o.Callback, obj.Value) end
    end

    local dragSV, dragHue = false, false
    local function svFrom(pos)
        s = math.clamp((pos.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
        v = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
        changed()
    end
    local function hueFrom(pos)
        h = math.clamp((pos.Y - hue.AbsolutePosition.Y) / math.max(hue.AbsoluteSize.Y, 1), 0, 1)
        changed()
    end
    svHit.InputBegan:Connect(function(i) if IsPress(i) then dragSV = true; LockScroll(self, true); svFrom(i.Position) end end)
    hueHit.InputBegan:Connect(function(i) if IsPress(i) then dragHue = true; LockScroll(self, true); hueFrom(i.Position) end end)
    Connect(UserInputService.InputEnded, function(i)
        if IsPress(i) then
            if dragSV or dragHue then LockScroll(self, false) end
            dragSV, dragHue = false, false
        end
    end)
    Connect(UserInputService.InputChanged, function(i)
        if not IsMove(i) then return end
        if dragSV then svFrom(i.Position) elseif dragHue then hueFrom(i.Position) end
    end)
    hexBox.FocusLost:Connect(function()
        local c = ParseHex(hexBox.Text)
        if c then h, s, v = c:ToHSV() end
        changed()
    end)

    function obj:Set(c, silent)
        if typeof(c) == "string" then c = ParseHex(c) end
        if typeof(c) ~= "Color3" then return end
        h, s, v = c:ToHSV()
        changed(silent)
    end
    function obj:Get() return color() end

    head.Activated:Connect(function()
        open = not open
        Tween(row, { Size = UDim2.new(1, 0, 0, open and EXPANDED or HEAD) }, 0.2)
    end)

    h, s, v = (o.Default or Library.Theme.Accent):ToHSV()
    changed(true)
    Register(o, obj)
    return obj
end

function Elements:AddDivider(text)
    if type(text) == "table" then text = text.Name or text.Text end
    local row = NewRow(self, text and 32 or 18, true)
    local line = Create("Frame", { AnchorPoint = Vector2.new(0, 0.5), BorderSizePixel = 0, Parent = row })
    Bind(line, "BackgroundColor3", "Stroke")
    if text then
        local w = TextService:GetTextSize(tostring(text), 12, Enum.Font.GothamBold, Vector2.new(1000, 20)).X
        local lbl = Create("TextLabel", {
            Size = UDim2.new(0, w + 2, 1, 0), BackgroundTransparency = 1, Text = tostring(text),
            Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
        })
        Bind(lbl, "TextColor3", "SubText")
        line.Position = UDim2.new(0, w + 12, 0.5, 0)
        line.Size = UDim2.new(1, -(w + 12), 0, 1)
    else
        line.Position = UDim2.new(0, 0, 0.5, 0)
        line.Size = UDim2.new(1, 0, 0, 1)
    end
    return { Type = "Divider", Frame = row }
end

local function MakeProgress(parent, o, pos)
    local min, max = o.Min or 0, o.Max or 100
    local holder = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 54), Position = pos or UDim2.new(), BackgroundTransparency = 1, Parent = parent,
    })
    local title = Create("TextLabel", {
        Size = UDim2.new(1, -60, 0, 18), BackgroundTransparency = 1, Text = tostring(o.Name or o.Title or "Progress"),
        Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = holder,
    })
    Bind(title, "TextColor3", "Text")
    local pct = Create("TextLabel", {
        Size = UDim2.fromOffset(56, 18), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1, Text = "0%", Font = Enum.Font.GothamMedium, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right, Visible = o.ShowPercent ~= false, Parent = holder,
    })
    Bind(pct, "TextColor3", "Text")
    local track = Create("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.fromOffset(0, 25), BorderSizePixel = 0, Parent = holder })
    Bind(track, "BackgroundColor3", "Element"); Corner(track, UDim.new(1, 0))
    local fill = Create("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = track })
    Bind(fill, "BackgroundColor3", "Accent"); Corner(fill, UDim.new(1, 0))
    local sub = Create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 37), BackgroundTransparency = 1,
        Text = tostring(o.Subtitle or ""), Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = holder,
    })
    Bind(sub, "TextColor3", "SubText")

    local P = { Type = "Progress", Frame = holder, Flag = o.Flag }
    local function render(animate)
        local rel = (max == min) and 0 or math.clamp((P.Value - min) / (max - min), 0, 1)
        Apply(fill, { Size = UDim2.fromScale(rel, 1) }, animate, 0.2)
        pct.Text = string.format("%d%%", math.floor(rel * 100 + 0.5))
    end
    function P:Set(v)
        P.Value = math.clamp(tonumber(v) or P.Value, min, max)
        SetFlag(o, P.Value)
        render(true)
    end
    function P:Get() return P.Value end
    function P:SetTitle(t) title.Text = tostring(t) end
    function P:SetSubtitle(t) sub.Text = tostring(t) end

    P.Value = math.clamp(o.Default or min, min, max)
    SetFlag(o, P.Value)
    render(false)
    return P
end

function Elements:AddProgress(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    local row = NewRow(self, 72)
    local P = MakeProgress(row, o, UDim2.fromOffset(0, 10))
    P.Frame = row
    Register(o, P)
    return P
end

function Library:CreateProgress(o)
    o = o or {}
    local gui = self:_getGui()
    local frame = Create("Frame", {
        Name = "Progress", AnchorPoint = o.AnchorPoint or Vector2.new(0.5, 0), Position = o.Position or UDim2.new(0.5, 0, 0, 56),
        Size = UDim2.fromOffset(o.Width or 320, 78), BorderSizePixel = 0, BackgroundTransparency = 0.12, Parent = gui,
    })
    Bind(frame, "BackgroundColor3", "Background"); Corner(frame, UDim.new(0, 8))
    local st = Stroke(frame, "Stroke")
    if o.Background == false then
        frame.BackgroundTransparency = 1
        st.Enabled = false
    end
    local inner = Create("Frame", {
        Size = UDim2.new(1, -28, 1, -24), Position = UDim2.fromOffset(14, 12), BackgroundTransparency = 1, Parent = frame,
    })
    local P = MakeProgress(inner, o, UDim2.new())
    P.Frame = frame
    MakeDraggable(frame, frame)
    function P:SetVisible(v) frame.Visible = v end
    function P:Destroy() frame:Destroy() end
    return P
end

function Elements:AddKeybind(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    local mode = o.Mode or "Press"
    local row = NewRow(self, 48)
    if Library.HideKeybinds then row.Visible = false end
    MakeLabel(row, o.Name or "Keybind", UDim2.fromOffset(0, 0), UDim2.new(1, -(o.Info and 138 or 112), 1, 0))
    if o.Info then
        local i = MakeInfo(row, o.Info)
        i.Position = UDim2.new(1, -112, 0.5, 0)
    end

    local state = false
    local W = KeyWidget(row, { Default = o.Default, Flag = o.Flag, ChangedCallback = o.ChangedCallback },
        function()
            if mode == "Toggle" then
                state = not state
                Fire(o.Callback, state)
            elseif mode == "Hold" then
                state = true
                Fire(o.Callback, true)
            else
                Fire(o.Callback)
            end
        end,
        function()
            if mode == "Hold" and state then
                state = false
                Fire(o.Callback, false)
            end
        end)
    W.Type, W.Frame = "Keybind", row
    function W:GetState() return state end
    Register(o, W)
    return W
end

function Elements:AddColumns(gap)
    gap = gap or 12
    self._order = self._order + 1
    local holder = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = self._order, Parent = self.Frame,
    })
    local stack = self.Window and self.Window.Compact
    Create("UIListLayout", {
        FillDirection = stack and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Top, Padding = UDim.new(0, gap), Parent = holder,
    })
    local cols = {}
    for i = 1, 2 do
        local col = Create("Frame", {
            Size = stack and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -gap / 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, LayoutOrder = i, Parent = holder,
        })
        Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap), Parent = col })
        cols[i] = setmetatable({ Type = "Column", Frame = col, Window = self.Window, _order = 0, IsColumn = true }, Elements)
    end
    return cols[1], cols[2]
end

function Elements:AddCategory(o)
    if type(o) == "string" then o = { Name = o } end
    o = o or {}
    self._order = self._order + 1

    local wrap = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = self._order, Parent = self.Frame,
    })
    Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = wrap })

    local card = o.Card
    if card == nil then card = self.IsColumn == true end
    if card then
        Bind(wrap, "BackgroundColor3", "Card")
        wrap.BackgroundTransparency = 0.1
        Corner(wrap, UDim.new(0, 8)); Stroke(wrap, "Stroke")
        Create("UIPadding", {
            PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 4), Parent = wrap,
        })
    end

    local gap = o.Gap or (card and 0 or 14)
    if gap > 0 then
        Create("Frame", { Size = UDim2.new(1, 0, 0, gap), BackgroundTransparency = 1, LayoutOrder = 0, Parent = wrap })
        Create("Frame", { Size = UDim2.new(1, 0, 0, gap), BackgroundTransparency = 1, LayoutOrder = 3, Parent = wrap })
    end

    local header = Create("TextButton", {
        Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Text = "", LayoutOrder = 1, Parent = wrap,
    })
    MakeLabel(header, o.Name or "Category", UDim2.fromOffset(0, 0), UDim2.new(1, -30, 1, 0))
    local chev = MakeChevron(header, 12)
    chev.Position = UDim2.new(1, -8, 0.5, 0)
    local line = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BorderSizePixel = 0, Parent = header,
    })
    Bind(line, "BackgroundColor3", "Stroke")

    local body = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true, LayoutOrder = 2, Parent = wrap,
    })
    local bl = Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

    local open = not o.Collapsed
    local animating, token = false, 0
    local function target() return open and bl.AbsoluteContentSize.Y or 0 end
    local function apply(animate)
        if animate then
            animating = true
            token = token + 1
            local my = token
            local tw = Tween(body, { Size = UDim2.new(1, 0, 0, target()) }, 0.2)
            tw.Completed:Connect(function()
                if my == token then
                    animating = false
                    body.Size = UDim2.new(1, 0, 0, target())
                end
            end)
        else
            body.Size = UDim2.new(1, 0, 0, target())
        end
        Apply(chev, { Rotation = open and 0 or -90 }, animate, 0.2)
    end
    bl:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        if open and not animating then body.Size = UDim2.new(1, 0, 0, target()) end
    end)
    header.Activated:Connect(function() open = not open; apply(true) end)
    apply(false)

    local cat = setmetatable({ Type = "Category", Frame = body, Window = self.Window, _order = 0 }, Elements)
    function cat:SetCollapsed(state) open = not state; apply(true) end
    function cat:Toggle() open = not open; apply(true) end
    return cat
end


local WindowMT = {}
WindowMT.__index = WindowMT

local TabMT = setmetatable({}, { __index = Elements })
TabMT.__index = TabMT

function TabMT:_setActive(active, animate)
    local Theme = Library.Theme
    self.Active = active
    self.Page.Visible = active
    Apply(self._btn, { BackgroundTransparency = active and 0 or 1 }, animate, 0.15)
    self._ind.Visible = active
    Apply(self._text, { TextColor3 = active and Theme.Text or Theme.SubText }, animate, 0.15)
end

function TabMT:Select()
    for _, t in ipairs(self.Window.Tabs) do t:_setActive(t == self, true) end
    self.Window.ActiveTab = self
end

function WindowMT:_nextOrder()
    self._sideOrder = self._sideOrder + 1
    return self._sideOrder
end

function WindowMT:AddSection(name)
    local f = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = self:_nextOrder(), Parent = self._nav,
    })
    local l = Create("TextLabel", {
        Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(16, 10), BackgroundTransparency = 1,
        Text = tostring(name), Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = f,
    })
    Bind(l, "TextColor3", "Text")
    local line = Create("Frame", {
        Size = UDim2.new(1, -32, 0, 1), Position = UDim2.fromOffset(16, 38), BorderSizePixel = 0, Parent = f,
    })
    Bind(line, "BackgroundColor3", "Stroke")
end

function WindowMT:AddTab(opts, icon)
    if type(opts) == "string" then opts = { Name = opts, Icon = icon } end
    opts = opts or {}
    local name = opts.Name or "Tab"

    local btn = Create("TextButton", {
        Name = name, Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, BorderSizePixel = 0,
        AutoButtonColor = false, Text = "", LayoutOrder = self:_nextOrder(), Parent = self._nav,
    })
    Bind(btn, "BackgroundColor3", "TabActive")

    local img = ResolveIcon(opts.Icon)
    if img then
        local ic = Create("ImageLabel", {
            Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(18, 9), BackgroundTransparency = 1,
            Image = img, Parent = btn,
        })
        Bind(ic, "ImageColor3", "Accent")
    else
        local dot = Create("Frame", {
            Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(21, 12), BackgroundTransparency = 1, Parent = btn,
        })
        Corner(dot, UDim.new(1, 0)); Stroke(dot, "Accent", 2)
    end

    local text = Create("TextLabel", {
        Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(50, 0), BackgroundTransparency = 1, Text = name,
        Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn,
    })
    local ind = Create("Frame", {
        Size = UDim2.fromOffset(3, 22), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        BorderSizePixel = 0, Visible = false, Parent = btn,
    })
    Bind(ind, "BackgroundColor3", "Accent"); Corner(ind, UDim.new(1, 0))

    local page = Create("ScrollingFrame", {
        Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, Parent = self._content,
    })
    Bind(page, "ScrollBarImageColor3", "Accent")
    page.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        if input.Position.X >= page.AbsolutePosition.X + page.AbsoluteSize.X - 12 then return end
        self._beginDrag(input, false)
    end)
    Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
    Create("UIPadding", {
        PaddingTop = UDim.new(0, 20), PaddingBottom = UDim.new(0, 14),
        PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 22), Parent = page,
    })

    local tab = setmetatable({
        Type = "Tab", Name = name, Window = self, Frame = page, Page = page,
        _btn = btn, _text = text, _ind = ind, _order = 0, Active = false,
    }, TabMT)

    btn.Activated:Connect(function() tab:Select() end)
    btn.MouseEnter:Connect(function()
        if not tab.Active then Tween(btn, { BackgroundTransparency = 0.7 }, 0.12) end
    end)
    btn.MouseLeave:Connect(function()
        if not tab.Active then Tween(btn, { BackgroundTransparency = 1 }, 0.12) end
    end)
    OnTheme(function() tab:_setActive(tab.Active, false) end)

    table.insert(self.Tabs, tab)
    tab:_setActive(false, false)
    if #self.Tabs == 1 then tab:Select() end
    return tab
end

function WindowMT:SelectTab(ref)
    for i, t in ipairs(self.Tabs) do
        if t == ref or t.Name == ref or i == ref then t:Select() return end
    end
end

function WindowMT:SetVisible(state)
    self.Visible = state
    local scale, base = self._scale, self._curScale
    if state then
        self.Main.Visible = true
        scale.Scale = base * 0.94
        Tween(scale, { Scale = base }, 0.22, Enum.EasingStyle.Back)
    else
        local tw = Tween(scale, { Scale = base * 0.94 }, 0.12)
        tw.Completed:Connect(function() if not self.Visible then self.Main.Visible = false end end)
    end
end

function WindowMT:Toggle() self:SetVisible(not self.Visible) end

function WindowMT:SetToggleKey(key) self.ToggleKey = key end

function WindowMT:Notify(o) return Library:Notify(o) end

function WindowMT:Destroy()
    if self.Main then self.Main:Destroy() end
    if self._toggleBtn then self._toggleBtn:Destroy() end
end

function WindowMT:SetScale(n)
    self._userScale = tonumber(n) or 1
    if self._relayout then self._relayout(false) end
end

function Library:CreateWindow(cfg)
    cfg = cfg or {}
    if cfg.Theme then self:SetTheme(cfg.Theme) end
    if cfg.Accent then self:SetTheme({ Accent = cfg.Accent }) end
    if cfg.Mobile ~= nil then
        self.Mobile = cfg.Mobile
        if cfg.HideKeybinds == nil then self.HideKeybinds = cfg.Mobile end
    end
    if cfg.HideKeybinds ~= nil then self.HideKeybinds = cfg.HideKeybinds end
    local gui = self:_getGui()
    local mobile = self.Mobile

    local compact = cfg.Compact
    if compact == nil then compact = mobile end
    local topbar = cfg.TopBar
    if topbar == nil then topbar = compact end

    local Window = setmetatable({
        Library = self, Tabs = {}, Visible = true, _sideOrder = 0, Compact = compact, Mobile = mobile,
        ToggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift, _userScale = cfg.Scale or 1, _curScale = 1,
    }, WindowMT)

    local SIDE_W = compact and 150 or 200
    local TOP_H = topbar and 28 or 0
    local showUser = cfg.ShowUser ~= false
    local FOOT_H = showUser and 58 or 0
    local trans = cfg.Transparency or 0.12

    local function viewport()
        local v = gui.AbsoluteSize
        if v.X < 50 or v.Y < 50 then
            local cam = workspace.CurrentCamera
            if cam then v = cam.ViewportSize end
        end
        return v
    end

    local function baseSize()
        local s = cfg.Size
        if typeof(s) == "UDim2" then s = Vector2.new(s.X.Offset, s.Y.Offset) end
        if s then return s end
        if mobile then
            local v = viewport()
            return (v.Y > v.X) and Vector2.new(500, 640) or Vector2.new(600, 340)
        end
        return Vector2.new(720, 480)
    end

    local root = Create("Frame", {
        Name = "SynodeWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui,
    })
    local main = Create("Frame", {
        Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BorderSizePixel = 0, ClipsDescendants = true, BackgroundTransparency = trans, Parent = root,
    })
    Bind(main, "BackgroundColor3", "Background"); Corner(main, UDim.new(0, 10)); Stroke(main, "Stroke")
    local scale = Create("UIScale", { Scale = 1, Parent = main })
    Window.Main, Window._scale, Window._main = root, scale, main

    local function layout(recenter)
        local v = viewport()
        local base = baseSize()
        local fit = math.min((v.X - 16) / base.X, (v.Y - 16) / base.Y)
        local s = math.min(Window._userScale * math.min(fit, 1), fit)
        s = math.max(s, 0.4)
        Window._curScale = s
        root.Size = UDim2.fromOffset(math.floor(base.X * s), math.floor(base.Y * s))
        main.Size = UDim2.fromOffset(base.X, base.Y)
        if Window.Visible then scale.Scale = s end
        if recenter then root.Position = UDim2.fromScale(0.5, 0.5) end
    end
    Window._relayout = layout
    layout(true)
    Connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function() layout(true) end)

    local sidebar = Create("Frame", { Name = "Sidebar", Size = UDim2.new(0, SIDE_W, 1, 0), BorderSizePixel = 0, Parent = main })
    Bind(sidebar, "BackgroundColor3", "Sidebar"); Corner(sidebar, UDim.new(0, 10))
    sidebar.BackgroundTransparency = math.clamp(trans + 0.06, 0, 1)
    for _, y in ipairs({ 0, 1 }) do
        local corner = Create("Frame", {
            Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(1, y), Position = UDim2.fromScale(1, y),
            BorderSizePixel = 0, BackgroundTransparency = sidebar.BackgroundTransparency, Parent = sidebar,
        })
        Bind(corner, "BackgroundColor3", "Sidebar")
    end
    local divider = Create("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BorderSizePixel = 0, ZIndex = 2, Parent = sidebar })
    Bind(divider, "BackgroundColor3", "Stroke")

    local header = Create("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, Parent = sidebar })
    local logo = Create("Frame", { Size = UDim2.fromOffset(46, 32), Position = UDim2.fromOffset(14, 16), BorderSizePixel = 0, Parent = header })
    Bind(logo, "BackgroundColor3", "Accent"); Corner(logo, UDim.new(0, 6))
    local logoImg = ResolveIcon(cfg.Logo)
    local logoIsImage = logoImg and (type(cfg.Logo) == "number" or tostring(cfg.Logo):find("rbxasset"))
    if logoIsImage then
        Create("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = logoImg, Parent = logo })
    else
        local lt = Create("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = tostring(cfg.Logo or "UI"),
            Font = Enum.Font.GothamBlack, TextSize = 17, Parent = logo,
        })
        Bind(lt, "TextColor3", "OnAccent")
    end
    local nameL = Create("TextLabel", {
        Size = UDim2.new(1, -76, 0, 14), Position = UDim2.fromOffset(68, 17), BackgroundTransparency = 1,
        Text = tostring(cfg.Name or "SynodeUI"), Font = Enum.Font.GothamMedium, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = header,
    })
    Bind(nameL, "TextColor3", "Text")
    local subL = Create("TextLabel", {
        Size = UDim2.new(1, -76, 0, 16), Position = UDim2.fromOffset(68, 31), BackgroundTransparency = 1,
        Text = tostring(cfg.Subtitle or ""), Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = header,
    })
    Bind(subL, "TextColor3", "Text")

    local nav = Create("ScrollingFrame", {
        Name = "Nav", Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, -1, 1, -(64 + FOOT_H)),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar,
    })
    Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = nav })
    Create("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), Parent = nav })
    Window._nav = nav

    if showUser then
        local footer = Create("Frame", {
            Size = UDim2.new(1, -1, 0, FOOT_H), Position = UDim2.new(0, 0, 1, -FOOT_H), BackgroundTransparency = 1, Parent = sidebar,
        })
        Window._footer = footer
        local fl = Create("Frame", { Size = UDim2.new(1, -32, 0, 1), Position = UDim2.fromOffset(16, 0), BorderSizePixel = 0, Parent = footer })
        Bind(fl, "BackgroundColor3", "Stroke")
        local avatar = Create("ImageLabel", {
            Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(14, 12), BorderSizePixel = 0, Parent = footer,
        })
        Bind(avatar, "BackgroundColor3", "Element"); Corner(avatar, UDim.new(1, 0))
        task.spawn(function()
            local ok, img = pcall(function()
                return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
            end)
            if ok and img then avatar.Image = img end
        end)
        local dn = Create("TextLabel", {
            Size = UDim2.new(1, -64, 0, 17), Position = UDim2.fromOffset(58, 12), BackgroundTransparency = 1,
            Text = LocalPlayer.DisplayName, Font = Enum.Font.GothamBold, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = footer,
        })
        Bind(dn, "TextColor3", "Text")
        local un = Create("TextLabel", {
            Size = UDim2.new(1, -64, 0, 15), Position = UDim2.fromOffset(58, 29), BackgroundTransparency = 1,
            Text = "@" .. LocalPlayer.Name, Font = Enum.Font.Gotham, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = footer,
        })
        Bind(un, "TextColor3", "SubText")
    end

    local content = Create("Frame", {
        Name = "Content", Position = UDim2.fromOffset(SIDE_W, TOP_H), Size = UDim2.new(1, -SIDE_W, 1, -TOP_H),
        BackgroundTransparency = 1, ClipsDescendants = true, Parent = main,
    })
    Window._content = content

    local bar
    if topbar then
        bar = Create("Frame", {
            Name = "TopBar", Position = UDim2.fromOffset(SIDE_W, 0), Size = UDim2.new(1, -SIDE_W, 0, TOP_H),
            BackgroundTransparency = 1, Parent = main,
        })
        local grip = Create("Frame", {
            Size = UDim2.fromOffset(40, 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = bar,
        })
        Bind(grip, "BackgroundColor3", "SubText"); Corner(grip, UDim.new(1, 0))
        local close = Create("TextButton", {
            Size = UDim2.fromOffset(40, 26), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
            BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = bar,
        })
        for _, rot in ipairs({ 45, -45 }) do
            local x = Create("Frame", {
                Size = UDim2.fromOffset(14, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Rotation = rot, BorderSizePixel = 0, Parent = close,
            })
            Corner(x, UDim.new(1, 0)); Bind(x, "BackgroundColor3", "SubText")
        end
        close.Activated:Connect(function() Window:SetVisible(false) end)
    end

    local dragging, dragStart, startPos, dragInput = false, nil, nil, nil
    local function beginDrag(input, allowTouch)
        if dragging or not IsPress(input) or Library._listening then return end
        if input.UserInputType == Enum.UserInputType.Touch and not allowTouch then return end
        dragging, dragInput = true, input
        dragStart = input.Position
        startPos = root.Position
    end
    Window._beginDrag = beginDrag
    local function mouseOnly(input) beginDrag(input, false) end
    local function anyInput(input) beginDrag(input, true) end
    for _, obj in ipairs({ main, sidebar, nav, content }) do obj.InputBegan:Connect(mouseOnly) end
    header.InputBegan:Connect(anyInput)
    if bar then bar.InputBegan:Connect(anyInput) end
    if Window._footer then Window._footer.InputBegan:Connect(anyInput) end
    Connect(UserInputService.InputEnded, function(input)
        if dragging and IsPress(input) and (input == dragInput or input.UserInputType == dragInput.UserInputType) then
            dragging = false
        end
    end)
    Connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input ~= dragInput and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        local d = input.Position - dragStart
        root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end)

    Connect(UserInputService.InputBegan, function(input, processed)
        if processed or Library._listening then return end
        if input.KeyCode == Window.ToggleKey then Window:Toggle() end
    end)

    local showBtn = cfg.ToggleButton
    if showBtn == nil then showBtn = mobile end
    if showBtn then
        local fb = Create("TextButton", {
            Name = "SynodeToggle", Size = UDim2.fromOffset(46, 46), AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 12, 0.35, 0), AutoButtonColor = false, BorderSizePixel = 0,
            Font = Enum.Font.GothamBlack, TextSize = 15, ZIndex = 10,
            Text = logoIsImage and "UI" or tostring(cfg.Logo or "UI"), Parent = gui,
        })
        Bind(fb, "BackgroundColor3", "Accent"); Bind(fb, "TextColor3", "OnAccent")
        Corner(fb, UDim.new(1, 0)); Stroke(fb, "Stroke")
        Window._toggleBtn = fb
        local fInput, fDown, fStart, fMoved = nil, nil, nil, false
        fb.InputBegan:Connect(function(input)
            if not IsPress(input) or fInput then return end
            fInput, fDown, fStart, fMoved = input, input.Position, fb.Position, false
        end)
        Connect(UserInputService.InputChanged, function(input)
            if not fInput then return end
            if input ~= fInput and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            local d = input.Position - fDown
            if d.Magnitude > 8 then fMoved = true end
            if fMoved then
                fb.Position = UDim2.new(fStart.X.Scale, fStart.X.Offset + d.X, fStart.Y.Scale, fStart.Y.Offset + d.Y)
            end
        end)
        Connect(UserInputService.InputEnded, function(input)
            if fInput and IsPress(input) and (input == fInput or input.UserInputType == fInput.UserInputType) then
                if not fMoved then Window:Toggle() end
                fInput = nil
            end
        end)
    end

    table.insert(self._windows, Window)
    return Window
end

local ROOT = "SynodeUI"

function Library:SetFolder(name) ROOT = tostring(name) end
function Library:GetGameId() return game.GameId end

local function HasFS()
    return (writefile and readfile and isfile and isfolder and makefolder) and true or false
end

local function CleanName(n)
    n = tostring(n or ""):gsub("[^%w%s_%-]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return n:sub(1, 40)
end

local function ConfigFolder()
    if Library.PerGame then return ROOT .. "/" .. tostring(game.GameId) end
    return ROOT
end

local function EnsureFolders()
    if not isfolder(ROOT) then makefolder(ROOT) end
    local f = ConfigFolder()
    if not isfolder(f) then makefolder(f) end
    return f
end

function Library:GetConfigPath(name)
    return ConfigFolder() .. "/" .. CleanName(name) .. ".json"
end

function Library:SaveConfig(name)
    if not HasFS() then return false, "Fonctions fichier indisponibles (writefile...)" end
    name = CleanName(name)
    if name == "" then return false, "Nom de config invalide" end

    local flags = {}
    for flag, value in pairs(self.Flags) do
        if typeof(value) == "Color3" then
            flags[flag] = { __type = "Color3", hex = ToHex(value) }
        else
            flags[flag] = value
        end
    end
    local data = { Version = 2, GameId = game.GameId, PlaceId = game.PlaceId, SavedAt = os.time(), Flags = flags }
    local okInfo, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
    if okInfo and type(info) == "table" and info.Name then data.GameName = info.Name end

    local ok, err = pcall(function()
        local folder = EnsureFolders()
        writefile(folder .. "/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
    return ok, err
end

function Library:LoadConfig(name)
    if not HasFS() then return false, "Fonctions fichier indisponibles (readfile...)" end
    name = CleanName(name)
    local path = ConfigFolder() .. "/" .. name .. ".json"
    if name == "" or not isfile(path) then return false, "Config introuvable pour ce jeu" end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false, "Fichier de config illisible" end

    local flags = type(data.Flags) == "table" and data.Flags or data
    local applied = 0
    for flag, value in pairs(flags) do
        local opt = self.Options[flag]
        if opt and opt.Set then
            if type(value) == "table" and value.__type == "Color3" then value = ParseHex(value.hex) end
            if value ~= nil and pcall(function() opt:Set(value) end) then applied = applied + 1 end
        end
    end
    return true, applied
end

function Library:ListConfigs()
    local out = {}
    if not (listfiles and isfolder) then return out end
    local folder = ConfigFolder()
    if not isfolder(folder) then return out end
    local ok, files = pcall(listfiles, folder)
    if not ok or type(files) ~= "table" then return out end
    for _, p in ipairs(files) do
        local n = tostring(p):match("([^/\\]+)%.json$")
        if n then table.insert(out, n) end
    end
    table.sort(out, function(a, b) return a:lower() < b:lower() end)
    return out
end

function Library:DeleteConfig(name)
    if not (delfile and isfile) then return false, "delfile indisponible" end
    local path = self:GetConfigPath(name)
    if not isfile(path) then return false, "Config introuvable" end
    local ok, err = pcall(delfile, path)
    return ok, err
end

function Library:SetAutoLoad(name)
    if not HasFS() then return false, "Fonctions fichier indisponibles" end
    local path = ConfigFolder() .. "/autoload.txt"
    if name == nil then
        if isfile(path) and delfile then pcall(delfile, path) end
        return true
    end
    name = CleanName(name)
    if name == "" then return false, "Nom invalide" end
    local ok, err = pcall(function()
        EnsureFolders()
        writefile(path, name)
    end)
    return ok, err
end

function Library:GetAutoLoad()
    if not HasFS() then return nil end
    local path = ConfigFolder() .. "/autoload.txt"
    if not isfile(path) then return nil end
    local ok, txt = pcall(readfile, path)
    if not ok then return nil end
    local name = CleanName(txt)
    if name ~= "" and isfile(ConfigFolder() .. "/" .. name .. ".json") then return name end
    return nil
end

function Library:AutoLoad()
    local name = self:GetAutoLoad()
    if not name then return false, "Aucune config en auto-load" end
    return self:LoadConfig(name)
end

function Elements:AddConfigManager()
    self:AddLabel(Library.PerGame
        and ("Configs de ce jeu · Universe ID : " .. tostring(game.GameId))
        or "Configs partagées entre tous les jeux")

    local nameBox = self:AddTextbox({ Name = "Config name", Placeholder = "ex : legit, rage..." })
    local list = self:AddDropdown({
        Name = "Configs", Options = Library:ListConfigs(), Placeholder = "Select a config",
    })

    local function report(ok, title, detail)
        Library:Notify({
            Title = ok and title or "Erreur", Content = tostring(detail or ""),
            Type = ok and "Success" or "Error", Duration = 3,
        })
    end
    local function refresh(select)
        list:Refresh(Library:ListConfigs())
        if select then list:Set(select, true) end
    end
    local function current()
        local n = list:Get()
        if n == nil or n == "" then return nil end
        return n
    end

    self:AddButton({ Name = "Create config", Callback = function()
        local n = CleanName(nameBox:Get())
        if n == "" then return report(false, "", "Entre un nom de config.") end
        local ok, err = Library:SaveConfig(n)
        if ok then refresh(n); nameBox:Set("", true) end
        report(ok, "Config créée", ok and n or err)
    end })

    self:AddButton({ Name = "Load selected", Callback = function()
        local n = current()
        if not n then return report(false, "", "Sélectionne une config.") end
        local ok, res = Library:LoadConfig(n)
        report(ok, "Config chargée", ok and (n .. " (" .. tostring(res) .. " options)") or res)
    end })

    self:AddButton({ Name = "Overwrite selected", Callback = function()
        local n = current()
        if not n then return report(false, "", "Sélectionne une config.") end
        local ok, err = Library:SaveConfig(n)
        report(ok, "Config écrasée", ok and n or err)
    end })

    self:AddButton({ Name = "Delete selected", Callback = function()
        local n = current()
        if not n then return report(false, "", "Sélectionne une config.") end
        local ok, err = Library:DeleteConfig(n)
        if ok then
            if Library:GetAutoLoad() == nil then Library:SetAutoLoad(nil) end
            refresh()
        end
        report(ok, "Config supprimée", ok and n or err)
    end })

    self:AddButton({ Name = "Refresh list", Callback = function() refresh(current()) end })

    local auto
    auto = self:AddToggle({
        Name = "Auto-load on start", Default = Library:GetAutoLoad() ~= nil,
        Info = "Reloads the selected configuration at startup",
        Callback = function(state)
            if not state then Library:SetAutoLoad(nil) return end
            local n = current()
            if not n then
                auto:Set(false, true)
                return report(false, "", "Sélectionne d'abord une config.")
            end
            local ok, err = Library:SetAutoLoad(n)
            if not ok then auto:Set(false, true) end
            report(ok, "Auto-load activé", ok and n or err)
        end,
    })
    local al = Library:GetAutoLoad()
    if al then list:Set(al, true) end

    return { Refresh = refresh }
end


function Library:Destroy()
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    self._conns, self._themed, self._themeFns, self._notifs = {}, {}, {}, {}
    if self.Gui then self.Gui:Destroy() end
    self.Gui, self._tip, self._notifHolder = nil, nil, nil
    if env.__SynodeUI == self then env.__SynodeUI = nil end
end

return Library
