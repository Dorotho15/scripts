pcall(function()
    local setIdentity = setthreadidentity or setthreadcontext
    if type(setIdentity) == "function" then
        setIdentity(8)
    end
end)

do
    local environment = getgenv and getgenv() or _G
    local previousLibrary = environment._UBG
    if type(previousLibrary) == "table" and not previousLibrary.Unloaded then
        pcall(previousLibrary.Unload, previousLibrary)
    end
end

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Debris = game:GetService("Debris")
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

-- ============================================================================
-- TECH UI // MINIMALIST SCI-FI INTERFACE
-- ============================================================================
local Library, ThemeManager, SaveManager
do
    local TechUI = {
        Unloaded = false,
        IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled,
        ToggleKeybind = nil,
        Toggles = {},
        Options = {},
        Signals = {},
        UnloadCallbacks = {},
        AccentTargets = {},
        AccentColor = Color3.fromRGB(0, 224, 255),
        Theme = {
            BgMain = Color3.fromRGB(10, 13, 20),
            BgSidebar = Color3.fromRGB(13, 17, 26),
            BgCard = Color3.fromRGB(15, 20, 31),
            BgControl = Color3.fromRGB(22, 29, 44),
            BgControlHover = Color3.fromRGB(28, 37, 56),
            Stroke = Color3.fromRGB(33, 45, 68),
            TextPrimary = Color3.fromRGB(235, 242, 255),
            TextMuted = Color3.fromRGB(134, 150, 180),
            Danger = Color3.fromRGB(255, 78, 102),
        },
        AccentPresets = {
            ["赛博青 (Cyber Cyan)"] = Color3.fromRGB(0, 224, 255),
            ["极光蓝 (Ice Blue)"] = Color3.fromRGB(56, 189, 248),
            ["矩阵绿 (Matrix Green)"] = Color3.fromRGB(16, 232, 148),
            ["霓虹紫 (Neon Violet)"] = Color3.fromRGB(168, 85, 247),
            ["赤红核心 (Crimson)"] = Color3.fromRGB(255, 72, 108),
            ["琥珀脉冲 (Amber)"] = Color3.fromRGB(255, 178, 46),
        },
        KeybindEntries = {},
        Visible = true,
        DPIScale = 1,
    }

    local function getGuiParent()
        local ok, hui = pcall(function()
            return gethui and gethui()
        end)
        if ok and typeof(hui) == "Instance" then
            return hui
        end
        local coreOk = pcall(function()
            return CoreGui.Name
        end)
        if coreOk then
            return CoreGui
        end
        return LocalPlayer:WaitForChild("PlayerGui")
    end

    local function create(className, props, parent)
        local inst = Instance.new(className)
        if props then
            for k, v in pairs(props) do
                inst[k] = v
            end
        end
        if parent then
            inst.Parent = parent
        end
        return inst
    end

    local _getId = getthreadidentity or getthreadcontext
    local _setId = setthreadidentity or setthreadcontext
    local function withPluginIdentity(fn)
        if type(_getId) == "function" and type(_setId) == "function" then
            local okId, oldId = pcall(_getId)
            if okId and type(oldId) == "number" and oldId < 8 then
                pcall(_setId, 8)
                local ok, res = pcall(fn)
                pcall(_setId, oldId)
                return ok, res
            end
        end
        return pcall(fn)
    end

    local function tween(obj, duration, props, style, direction)
        if not obj or not props then return nil end
        local dur = duration or 0.16
        local tw
        local ok = withPluginIdentity(function()
            if dur <= 0 then
                for k, v in pairs(props) do
                    obj[k] = v
                end
                return
            end
            local info = TweenInfo.new(
                dur,
                style or Enum.EasingStyle.Quad,
                direction or Enum.EasingDirection.Out
            )
            tw = TweenService:Create(obj, info, props)
            tw:Play()
        end)
        if not ok then
            withPluginIdentity(function()
                for k, v in pairs(props) do
                    pcall(function() obj[k] = v end)
                end
            end)
        end
        return tw
    end

    local function registerAccent(obj, property, alphaFactor)
        TechUI.AccentTargets[#TechUI.AccentTargets + 1] = {
            Object = obj,
            Property = property,
            Factor = alphaFactor,
        }
        local col = TechUI.AccentColor
        if alphaFactor then
            col = col:Lerp(TechUI.Theme.BgControl, 1 - alphaFactor)
        end
        obj[property] = col
    end

    function TechUI:SetAccent(color)
        if typeof(color) ~= "Color3" then return end
        self.AccentColor = color
        for i = #self.AccentTargets, 1, -1 do
            local entry = self.AccentTargets[i]
            local obj = entry.Object
            if obj and obj.Parent then
                local col = color
                if entry.Factor then
                    col = color:Lerp(self.Theme.BgControl, 1 - entry.Factor)
                end
                pcall(function()
                    obj[entry.Property] = col
                end)
            else
                table.remove(self.AccentTargets, i)
            end
        end
    end

    function TechUI:GiveSignal(connection)
        if connection then
            self.Signals[#self.Signals + 1] = connection
        end
        return connection
    end

    function TechUI:OnUnload(callback)
        if type(callback) == "function" then
            self.UnloadCallbacks[#self.UnloadCallbacks + 1] = callback
        end
    end

    local RootGui = create("ScreenGui", {
        Name = "UBG_TechUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 100000,
    }, getGuiParent())

    -- Keybind HUD
    local KeybindFrame = create("Frame", {
        Name = "KeybindHUD",
        Size = UDim2.fromOffset(200, 32),
        AutomaticSize = Enum.AutomaticSize.Y,
        Position = UDim2.new(0, 16, 0.5, -60),
        BackgroundColor3 = TechUI.Theme.BgMain,
        BackgroundTransparency = 0.08,
        Visible = false,
    }, RootGui)
    create("UICorner", { CornerRadius = UDim.new(0, 8) }, KeybindFrame)
    local kbStroke = create("UIStroke", { Thickness = 1, Transparency = 0.25 }, KeybindFrame)
    registerAccent(kbStroke, "Color", 0.55)
    create("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, KeybindFrame)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
    }, KeybindFrame)
    local kbTitle = create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = "// KEYBINDS",
        Font = Enum.Font.Code,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = 0,
    }, KeybindFrame)
    registerAccent(kbTitle, "TextColor3")
    TechUI.KeybindFrame = KeybindFrame

    local function refreshKeybindHUD()
        withPluginIdentity(function()
            for _, entry in ipairs(TechUI.KeybindEntries) do
                if entry.Label and entry.Label.Parent then
                    local keyStr = tostring(entry.Picker.Value or "None")
                    local active = entry.ParentToggle and entry.ParentToggle.Value
                    entry.Label.Text = string.format("[%s] %s", keyStr, entry.Title)
                    entry.Label.TextColor3 = active and TechUI.AccentColor or TechUI.Theme.TextMuted
                    entry.Label.Visible = keyStr ~= "None" and keyStr ~= ""
                end
            end
        end)
    end

    -- Notification Stack
    local NotifyHolder = create("Frame", {
        Name = "Notifications",
        Size = UDim2.new(0, 290, 1, -32),
        Position = UDim2.new(1, -306, 0, 16),
        BackgroundTransparency = 1,
    }, RootGui)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        Padding = UDim.new(0, 8),
    }, NotifyHolder)

    function TechUI:Notify(text, duration)
        if self.Unloaded then return end
        duration = tonumber(duration) or 3.5

        local toast = create("Frame", {
            Size = UDim2.new(1, 0, 0, 40),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = self.Theme.BgMain,
            BackgroundTransparency = 0.06,
            ClipsDescendants = true,
        }, NotifyHolder)
        create("UICorner", { CornerRadius = UDim.new(0, 8) }, toast)
        create("UIStroke", { Color = self.Theme.Stroke, Thickness = 1 }, toast)

        local bar = create("Frame", {
            Size = UDim2.new(0, 3, 1, 0),
            BorderSizePixel = 0,
        }, toast)
        registerAccent(bar, "BackgroundColor3")

        local label = create("TextLabel", {
            Size = UDim2.new(1, -20, 0, 0),
            Position = UDim2.fromOffset(12, 10),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = tostring(text),
            TextColor3 = self.Theme.TextPrimary,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, toast)
        create("UIPadding", { PaddingBottom = UDim.new(0, 10) }, toast)

        toast.Position = UDim2.fromOffset(40, 0)
        toast.BackgroundTransparency = 1
        label.TextTransparency = 1
        tween(toast, 0.2, { BackgroundTransparency = 0.06 })
        tween(label, 0.2, { TextTransparency = 0 })

        task.delay(duration, function()
            if not toast.Parent then return end
            tween(toast, 0.2, { BackgroundTransparency = 1 })
            tween(label, 0.2, { TextTransparency = 1 })
            task.wait(0.22)
            if toast.Parent then
                toast:Destroy()
            end
        end)
    end

    local MainFrameRef = nil
    local MainScaleRef = nil

    function TechUI:SetDPIScale(percent)
        local scale = math.clamp((tonumber(percent) or 100) / 100, 0.2, 1.5)
        self.DPIScale = scale
        if MainScaleRef then
            MainScaleRef.Scale = scale
        end
    end

    function TechUI:Toggle(state)
        if state == nil then
            self.Visible = not self.Visible
        else
            self.Visible = state == true
        end
        if MainFrameRef then
            MainFrameRef.Visible = self.Visible
        end
    end

    function TechUI:Unload()
        if self.Unloaded then return end
        self.Unloaded = true
        for _, cb in ipairs(self.UnloadCallbacks) do
            pcall(cb)
        end
        for _, sig in ipairs(self.Signals) do
            if sig and sig.Connected then
                pcall(sig.Disconnect, sig)
            end
        end
        table.clear(self.Signals)
        if self.ControlButtonGui and self.ControlButtonGui.Parent then
            self.ControlButtonGui:Destroy()
        end
        if RootGui and RootGui.Parent then
            RootGui:Destroy()
        end
    end

    local function keyToString(keyCode)
        if typeof(keyCode) == "EnumItem" then
            return keyCode.Name
        end
        return tostring(keyCode or "None")
    end

    function TechUI:CreateWindow(config)
        config = config or {}
        local winSize = config.Size or UDim2.fromOffset(760, 520)

        local MainFrame = create("Frame", {
            Name = "MainFrame",
            Size = winSize,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            BackgroundColor3 = self.Theme.BgMain,
            BackgroundTransparency = 0.04,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, RootGui)
        MainFrameRef = MainFrame
        create("UICorner", { CornerRadius = UDim.new(0, 12) }, MainFrame)
        local mainStroke = create("UIStroke", { Thickness = 1.2, Transparency = 0.2 }, MainFrame)
        registerAccent(mainStroke, "Color", 0.35)

        MainScaleRef = create("UIScale", { Scale = self.DPIScale }, MainFrame)

        -- Subtle Top Glow Line
        local topGlow = create("Frame", {
            Size = UDim2.new(1, 0, 0, 2),
            Position = UDim2.fromOffset(0, 0),
            BorderSizePixel = 0,
        }, MainFrame)
        registerAccent(topGlow, "BackgroundColor3")

        -- Top Header Bar
        local Header = create("Frame", {
            Name = "Header",
            Size = UDim2.new(1, 0, 0, 44),
            Position = UDim2.fromOffset(0, 2),
            BackgroundColor3 = self.Theme.BgSidebar,
            BackgroundTransparency = 0.15,
            BorderSizePixel = 0,
        }, MainFrame)
        create("Frame", {
            Size = UDim2.new(1, 0, 0, 1),
            Position = UDim2.new(0, 0, 1, -1),
            BackgroundColor3 = self.Theme.Stroke,
            BorderSizePixel = 0,
        }, Header)

        local ledDot = create("Frame", {
            Size = UDim2.fromOffset(8, 8),
            Position = UDim2.new(0, 16, 0.5, -4),
            BorderSizePixel = 0,
        }, Header)
        create("UICorner", { CornerRadius = UDim.new(1, 0) }, ledDot)
        registerAccent(ledDot, "BackgroundColor3")

        local titleLabel = create("TextLabel", {
            Size = UDim2.new(0, 340, 1, 0),
            Position = UDim2.fromOffset(32, 0),
            BackgroundTransparency = 1,
            Text = string.upper(tostring(config.Title or "ULTIMATE BATTLEGROUNDS")),
            TextColor3 = self.Theme.TextPrimary,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Header)

        local badgeFrame = create("Frame", {
            Size = UDim2.fromOffset(128, 20),
            Position = UDim2.new(1, -206, 0.5, -10),
            BackgroundColor3 = self.Theme.BgControl,
        }, Header)
        create("UICorner", { CornerRadius = UDim.new(0, 5) }, badgeFrame)
        local badgeStroke = create("UIStroke", { Thickness = 1, Transparency = 0.4 }, badgeFrame)
        registerAccent(badgeStroke, "Color", 0.5)
        local badgeText = create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = tostring(config.Footer or "TECH // v2.0"),
            Font = Enum.Font.Code,
            TextSize = 10,
        }, badgeFrame)
        registerAccent(badgeText, "TextColor3", 0.85)

        local MinBtn = create("TextButton", {
            Size = UDim2.fromOffset(26, 26),
            Position = UDim2.new(1, -66, 0.5, -13),
            BackgroundColor3 = self.Theme.BgControl,
            Text = "—",
            TextColor3 = self.Theme.TextMuted,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            AutoButtonColor = false,
        }, Header)
        create("UICorner", { CornerRadius = UDim.new(0, 6) }, MinBtn)
        self:GiveSignal(MinBtn.MouseButton1Click:Connect(function()
            self:Toggle(false)
        end))

        local CloseBtn = create("TextButton", {
            Size = UDim2.fromOffset(26, 26),
            Position = UDim2.new(1, -34, 0.5, -13),
            BackgroundColor3 = self.Theme.BgControl,
            Text = "×",
            TextColor3 = self.Theme.Danger,
            Font = Enum.Font.GothamBold,
            TextSize = 16,
            AutoButtonColor = false,
        }, Header)
        create("UICorner", { CornerRadius = UDim.new(0, 6) }, CloseBtn)
        self:GiveSignal(CloseBtn.MouseButton1Click:Connect(function()
            self:Unload()
        end))

        -- Window Dragging (Mouse & Touch)
        do
            local dragging = false
            local dragStart, startPos
            self:GiveSignal(Header.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = true
                    dragStart = input.Position
                    startPos = MainFrame.Position
                end
            end))
            self:GiveSignal(Header.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    dragging = false
                end
            end))
            self:GiveSignal(UserInputService.InputChanged:Connect(function(input)
                if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
                    or input.UserInputType == Enum.UserInputType.Touch) then
                    local delta = input.Position - dragStart
                    MainFrame.Position = UDim2.new(
                        startPos.X.Scale, startPos.X.Offset + delta.X,
                        startPos.Y.Scale, startPos.Y.Offset + delta.Y
                    )
                end
            end))
        end

        -- Left Sidebar Rail
        local Sidebar = create("Frame", {
            Name = "Sidebar",
            Size = UDim2.new(0, 140, 1, -46),
            Position = UDim2.fromOffset(0, 46),
            BackgroundColor3 = self.Theme.BgSidebar,
            BorderSizePixel = 0,
        }, MainFrame)
        create("Frame", {
            Name = "SidebarDivider",
            Size = UDim2.new(0, 1, 1, -46),
            Position = UDim2.fromOffset(139, 46),
            BackgroundColor3 = self.Theme.Stroke,
            BorderSizePixel = 0,
            ZIndex = 2,
        }, MainFrame)
        create("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 10),
        }, Sidebar)
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6),
        }, Sidebar)

        local ContentArea = create("Frame", {
            Name = "ContentArea",
            Size = UDim2.new(1, -140, 1, -46),
            Position = UDim2.fromOffset(140, 46),
            BackgroundTransparency = 1,
        }, MainFrame)

        local WindowObj = {
            MainFrame = MainFrame,
            Tabs = {},
            ActiveTab = nil,
        }

        local iconGlyphs = {
            skull = "01",
            list = "02",
            box = "03",
            settings = "04",
        }

        function WindowObj:AddTab(name, iconName)
            local glyph = iconGlyphs[tostring(iconName)] or "--"
            local TabBtn = create("TextButton", {
                Size = UDim2.new(1, 0, 0, 36),
                BackgroundColor3 = TechUI.Theme.BgCard,
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = #self.Tabs + 1,
            }, Sidebar)
            create("UICorner", { CornerRadius = UDim.new(0, 8) }, TabBtn)

            local Indicator = create("Frame", {
                Size = UDim2.new(0, 3, 0, 18),
                Position = UDim2.new(0, 0, 0.5, -9),
                Visible = false,
                BorderSizePixel = 0,
            }, TabBtn)
            create("UICorner", { CornerRadius = UDim.new(1, 0) }, Indicator)
            registerAccent(Indicator, "BackgroundColor3")

            local TabLabel = create("TextLabel", {
                Size = UDim2.new(1, -16, 1, 0),
                Position = UDim2.fromOffset(12, 0),
                BackgroundTransparency = 1,
                Text = string.format("%s  %s", glyph, tostring(name)),
                TextColor3 = TechUI.Theme.TextMuted,
                Font = Enum.Font.GothamMedium,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, TabBtn)

            local TabPage = create("Frame", {
                Name = tostring(name) .. "_Page",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Visible = false,
            }, ContentArea)
            create("UIPadding", {
                PaddingTop = UDim.new(0, 12),
                PaddingBottom = UDim.new(0, 12),
                PaddingLeft = UDim.new(0, 12),
                PaddingRight = UDim.new(0, 12),
            }, TabPage)

            local LeftCol = create("ScrollingFrame", {
                Size = UDim2.new(0.5, -6, 1, 0),
                Position = UDim2.fromScale(0, 0),
                BackgroundTransparency = 1,
                ScrollBarThickness = 4,
                ScrollBarImageColor3 = TechUI.Theme.TextMuted,
                ScrollBarImageTransparency = 0.45,
                CanvasSize = UDim2.fromOffset(0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                BorderSizePixel = 0,
            }, TabPage)
            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 10),
            }, LeftCol)
            create("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 12) }, LeftCol)

            local RightCol = create("ScrollingFrame", {
                Size = UDim2.new(0.5, -6, 1, 0),
                Position = UDim2.new(0.5, 6, 0, 0),
                BackgroundTransparency = 1,
                ScrollBarThickness = 4,
                ScrollBarImageColor3 = TechUI.Theme.TextMuted,
                ScrollBarImageTransparency = 0.45,
                CanvasSize = UDim2.fromOffset(0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                BorderSizePixel = 0,
            }, TabPage)
            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 10),
            }, RightCol)
            create("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 12) }, RightCol)

            local TabObj = {
                Button = TabBtn,
                Indicator = Indicator,
                Label = TabLabel,
                Page = TabPage,
                _groupOrder = 0,
            }

            function TabObj:Show()
                if WindowObj.ActiveTab == self then return end
                for _, t in ipairs(WindowObj.Tabs) do
                    t.Page.Visible = false
                    t.Indicator.Visible = false
                    tween(t.Button, 0.14, { BackgroundTransparency = 1 })
                    tween(t.Label, 0.14, { TextColor3 = TechUI.Theme.TextMuted })
                end
                WindowObj.ActiveTab = self
                self.Page.Visible = true
                self.Indicator.Visible = true
                tween(self.Button, 0.14, { BackgroundTransparency = 0.25 })
                tween(self.Label, 0.14, { TextColor3 = TechUI.Theme.TextPrimary })
            end

            TechUI:GiveSignal(TabBtn.MouseButton1Click:Connect(function()
                TabObj:Show()
            end))

            function TabObj:AddGroupbox(opts)
                opts = opts or {}
                local parentCol = (opts.Side == "Right") and RightCol or LeftCol

                self._groupOrder = (self._groupOrder or 0) + 1
                local Card = create("Frame", {
                    Size = UDim2.new(1, 0, 0, 40),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundColor3 = TechUI.Theme.BgCard,
                    BorderSizePixel = 0,
                    LayoutOrder = self._groupOrder,
                }, parentCol)
                create("UICorner", { CornerRadius = UDim.new(0, 8) }, Card)
                create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, Card)
                create("UIPadding", {
                    PaddingTop = UDim.new(0, 10),
                    PaddingBottom = UDim.new(0, 10),
                    PaddingLeft = UDim.new(0, 10),
                    PaddingRight = UDim.new(0, 10),
                }, Card)
                create("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 6),
                }, Card)

                local HeaderRow = create("Frame", {
                    Size = UDim2.new(1, 0, 0, 20),
                    BackgroundTransparency = 1,
                    LayoutOrder = 0,
                }, Card)
                local Slash = create("TextLabel", {
                    Size = UDim2.fromOffset(18, 20),
                    BackgroundTransparency = 1,
                    Text = "//",
                    Font = Enum.Font.Code,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, HeaderRow)
                registerAccent(Slash, "TextColor3")
                create("TextLabel", {
                    Size = UDim2.new(1, -18, 1, 0),
                    Position = UDim2.fromOffset(18, 0),
                    BackgroundTransparency = 1,
                    Text = tostring(opts.Name or "MODULE"),
                    TextColor3 = TechUI.Theme.TextPrimary,
                    Font = Enum.Font.GothamBold,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, HeaderRow)

                local GroupObj = { _order = 1 }
                local function nextOrder()
                    GroupObj._order = GroupObj._order + 1
                    return GroupObj._order
                end

                local function attachKeyPicker(containerRow, parentToggle, id, kOpts)
                    kOpts = kOpts or {}
                    local defaultKey = kOpts.Default or "None"
                    local pickerObj = {
                        Value = defaultKey,
                        Mode = kOpts.Mode or "Toggle",
                        SyncToggleState = kOpts.SyncToggleState == true,
                        ParentToggle = parentToggle,
                        Listening = false,
                        _callbacks = {},
                    }

                    local KeyBtn = create("TextButton", {
                        Size = UDim2.fromOffset(54, 18),
                        Position = UDim2.new(1, parentToggle and -96 or -54, 0.5, -9),
                        BackgroundColor3 = TechUI.Theme.BgMain,
                        Text = "[" .. tostring(defaultKey) .. "]",
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.Code,
                        TextSize = 10,
                        AutoButtonColor = false,
                    }, containerRow)
                    create("UICorner", { CornerRadius = UDim.new(0, 4) }, KeyBtn)
                    create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, KeyBtn)

                    function pickerObj:SetValue(val)
                        if type(val) == "table" then
                            self.Value = tostring(val[1] or "None")
                            if val[2] then self.Mode = val[2] end
                        elseif val ~= nil then
                            self.Value = tostring(val)
                        end
                        KeyBtn.Text = "[" .. self.Value .. "]"
                        KeyBtn.TextColor3 = TechUI.Theme.TextMuted
                        refreshKeybindHUD()
                        for _, cb in ipairs(self._callbacks) do
                            pcall(cb, self.Value)
                        end
                    end

                    function pickerObj:OnChanged(cb)
                        if type(cb) == "function" then
                            self._callbacks[#self._callbacks + 1] = cb
                        end
                    end

                    TechUI:GiveSignal(KeyBtn.MouseButton1Click:Connect(function()
                        if pickerObj.Listening then return end
                        pickerObj.Listening = true
                        KeyBtn.Text = "[...]"
                        KeyBtn.TextColor3 = TechUI.AccentColor
                    end))

                    TechUI:GiveSignal(UserInputService.InputBegan:Connect(function(input, processed)
                        if pickerObj.Listening then
                            if input.UserInputType == Enum.UserInputType.Keyboard then
                                pickerObj.Listening = false
                                local kName = keyToString(input.KeyCode)
                                if kName == "Escape" or kName == "Backspace" then
                                    kName = "None"
                                end
                                pickerObj:SetValue({ kName, pickerObj.Mode })
                            end
                            return
                        end

                        if processed then return end
                        if pickerObj.Value == "None" or pickerObj.Value == "" then return end
                        if input.UserInputType == Enum.UserInputType.Keyboard
                            and keyToString(input.KeyCode) == pickerObj.Value then
                            if TechUI.ToggleKeybind == pickerObj then
                                TechUI:Toggle()
                            elseif pickerObj.SyncToggleState and pickerObj.ParentToggle then
                                pickerObj.ParentToggle:SetValue(not pickerObj.ParentToggle.Value)
                            end
                        end
                    end))

                    TechUI.Options[id] = pickerObj
                    TechUI.KeybindEntries[#TechUI.KeybindEntries + 1] = {
                        Picker = pickerObj,
                        ParentToggle = parentToggle,
                        Title = kOpts.Text or id,
                        Label = create("TextLabel", {
                            Size = UDim2.new(1, 0, 0, 14),
                            BackgroundTransparency = 1,
                            Text = "",
                            Font = Enum.Font.Code,
                            TextSize = 11,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            Visible = false,
                        }, KeybindFrame),
                    }
                    refreshKeybindHUD()
                    return pickerObj
                end

                function GroupObj:AddToggle(id, tOpts)
                    tOpts = tOpts or {}
                    local row = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 26),
                        BackgroundTransparency = 1,
                        LayoutOrder = nextOrder(),
                    }, Card)

                    local textBtn = create("TextButton", {
                        Size = UDim2.new(1, -44, 1, 0),
                        BackgroundTransparency = 1,
                        Text = tostring(tOpts.Text or id),
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        AutoButtonColor = false,
                    }, row)

                    local switchTrack = create("Frame", {
                        Size = UDim2.fromOffset(34, 16),
                        Position = UDim2.new(1, -34, 0.5, -8),
                        BackgroundColor3 = TechUI.Theme.BgControl,
                        BorderSizePixel = 0,
                    }, row)
                    create("UICorner", { CornerRadius = UDim.new(1, 0) }, switchTrack)
                    local switchStroke = create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, switchTrack)

                    local knob = create("Frame", {
                        Size = UDim2.fromOffset(12, 12),
                        Position = UDim2.fromOffset(2, 2),
                        BackgroundColor3 = TechUI.Theme.TextMuted,
                        BorderSizePixel = 0,
                    }, switchTrack)
                    create("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

                    local toggleObj = {
                        Value = tOpts.Default == true,
                        _callbacks = {},
                    }
                    if type(tOpts.Callback) == "function" then
                        toggleObj._callbacks[1] = tOpts.Callback
                    end

                    local function renderToggle(val, instant)
                        local dur = instant and 0 or 0.15
                        if val then
                            tween(switchTrack, dur, { BackgroundColor3 = TechUI.AccentColor:Lerp(TechUI.Theme.BgMain, 0.45) })
                            tween(switchStroke, dur, { Color = TechUI.AccentColor })
                            tween(knob, dur, { Position = UDim2.fromOffset(20, 2), BackgroundColor3 = TechUI.AccentColor })
                            tween(textBtn, dur, { TextColor3 = TechUI.Theme.TextPrimary })
                        else
                            tween(switchTrack, dur, { BackgroundColor3 = TechUI.Theme.BgControl })
                            tween(switchStroke, dur, { Color = TechUI.Theme.Stroke })
                            tween(knob, dur, { Position = UDim2.fromOffset(2, 2), BackgroundColor3 = TechUI.Theme.TextMuted })
                            tween(textBtn, dur, { TextColor3 = TechUI.Theme.TextMuted })
                        end
                        refreshKeybindHUD()
                    end

                    function toggleObj:SetValue(val)
                        val = val == true
                        self.Value = val
                        renderToggle(val, false)
                        for _, cb in ipairs(self._callbacks) do
                            pcall(cb, val)
                        end
                    end

                    function toggleObj:OnChanged(cb)
                        if type(cb) == "function" then
                            self._callbacks[#self._callbacks + 1] = cb
                        end
                    end

                    function toggleObj:AddKeyPicker(kId, kOpts)
                        return attachKeyPicker(row, self, kId, kOpts)
                    end

                    local clickArea = create("TextButton", {
                        Size = UDim2.new(1, 0, 1, 0),
                        BackgroundTransparency = 1,
                        Text = "",
                        ZIndex = 0,
                    }, row)
                    TechUI:GiveSignal(clickArea.MouseButton1Click:Connect(function()
                        toggleObj:SetValue(not toggleObj.Value)
                    end))
                    TechUI:GiveSignal(textBtn.MouseButton1Click:Connect(function()
                        toggleObj:SetValue(not toggleObj.Value)
                    end))

                    renderToggle(toggleObj.Value, true)
                    TechUI.Toggles[id] = toggleObj
                    return toggleObj
                end

                function GroupObj:AddSlider(id, sOpts)
                    sOpts = sOpts or {}
                    local minVal = tonumber(sOpts.Min) or 0
                    local maxVal = tonumber(sOpts.Max) or 100
                    local rounding = tonumber(sOpts.Rounding) or 0
                    local suffix = tostring(sOpts.Suffix or "")
                    local defaultVal = math.clamp(tonumber(sOpts.Default) or minVal, minVal, maxVal)

                    local container = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 36),
                        BackgroundTransparency = 1,
                        LayoutOrder = nextOrder(),
                    }, Card)

                    create("TextLabel", {
                        Size = UDim2.new(0.65, 0, 0, 16),
                        BackgroundTransparency = 1,
                        Text = tostring(sOpts.Text or id),
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                    }, container)

                    local valLabel = create("TextLabel", {
                        Size = UDim2.new(0.35, 0, 0, 16),
                        Position = UDim2.fromScale(0.65, 0),
                        BackgroundTransparency = 1,
                        Text = "",
                        Font = Enum.Font.Code,
                        TextSize = 11,
                        TextXAlignment = Enum.TextXAlignment.Right,
                    }, container)
                    registerAccent(valLabel, "TextColor3", 0.9)

                    local trackBg = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 5),
                        Position = UDim2.fromOffset(0, 24),
                        BackgroundColor3 = TechUI.Theme.BgControl,
                        BorderSizePixel = 0,
                    }, container)
                    create("UICorner", { CornerRadius = UDim.new(1, 0) }, trackBg)

                    local fill = create("Frame", {
                        Size = UDim2.fromScale(0, 1),
                        BorderSizePixel = 0,
                    }, trackBg)
                    create("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
                    registerAccent(fill, "BackgroundColor3")

                    local sliderObj = {
                        Value = defaultVal,
                        _callbacks = {},
                    }
                    if type(sOpts.Callback) == "function" then
                        sliderObj._callbacks[1] = sOpts.Callback
                    end

                    local function roundNum(num)
                        local mult = 10 ^ rounding
                        return math.floor(num * mult + 0.5) / mult
                    end

                    local function renderSlider(val)
                        local pct = maxVal > minVal and math.clamp((val - minVal) / (maxVal - minVal), 0, 1) or 0
                        fill.Size = UDim2.fromScale(pct, 1)
                        valLabel.Text = tostring(val) .. suffix
                    end

                    function sliderObj:SetValue(val)
                        local clamped = roundNum(math.clamp(tonumber(val) or minVal, minVal, maxVal))
                        self.Value = clamped
                        renderSlider(clamped)
                        for _, cb in ipairs(self._callbacks) do
                            pcall(cb, clamped)
                        end
                    end

                    function sliderObj:OnChanged(cb)
                        if type(cb) == "function" then
                            self._callbacks[#self._callbacks + 1] = cb
                        end
                    end

                    local hitZone = create("TextButton", {
                        Size = UDim2.new(1, 0, 0, 18),
                        Position = UDim2.fromOffset(0, 18),
                        BackgroundTransparency = 1,
                        Text = "",
                    }, container)

                    local dragging = false
                    local function updateFromInput(input)
                        local absPos = trackBg.AbsolutePosition.X
                        local absSize = math.max(trackBg.AbsoluteSize.X, 1)
                        local pct = math.clamp((input.Position.X - absPos) / absSize, 0, 1)
                        sliderObj:SetValue(minVal + (maxVal - minVal) * pct)
                    end

                    TechUI:GiveSignal(hitZone.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1
                            or input.UserInputType == Enum.UserInputType.Touch then
                            dragging = true
                            updateFromInput(input)
                        end
                    end))
                    TechUI:GiveSignal(UserInputService.InputEnded:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1
                            or input.UserInputType == Enum.UserInputType.Touch then
                            dragging = false
                        end
                    end))
                    TechUI:GiveSignal(UserInputService.InputChanged:Connect(function(input)
                        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
                            or input.UserInputType == Enum.UserInputType.Touch) then
                            updateFromInput(input)
                        end
                    end))

                    renderSlider(defaultVal)
                    TechUI.Options[id] = sliderObj
                    return sliderObj
                end

                function GroupObj:AddButton(text, callback)
                    local btn = create("TextButton", {
                        Size = UDim2.new(1, 0, 0, 28),
                        BackgroundColor3 = TechUI.Theme.BgControl,
                        Text = tostring(text),
                        TextColor3 = TechUI.Theme.TextPrimary,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        AutoButtonColor = false,
                        LayoutOrder = nextOrder(),
                    }, Card)
                    create("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
                    local bStroke = create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, btn)

                    TechUI:GiveSignal(btn.MouseEnter:Connect(function()
                        tween(btn, 0.12, { BackgroundColor3 = TechUI.Theme.BgControlHover })
                        tween(bStroke, 0.12, { Color = TechUI.AccentColor })
                    end))
                    TechUI:GiveSignal(btn.MouseLeave:Connect(function()
                        tween(btn, 0.12, { BackgroundColor3 = TechUI.Theme.BgControl })
                        tween(bStroke, 0.12, { Color = TechUI.Theme.Stroke })
                    end))
                    TechUI:GiveSignal(btn.MouseButton1Click:Connect(function()
                        if type(callback) == "function" then
                            task.spawn(callback)
                        end
                    end))
                    return btn
                end

                function GroupObj:AddInput(id, iOpts)
                    iOpts = iOpts or {}
                    local container = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 44),
                        BackgroundTransparency = 1,
                        LayoutOrder = nextOrder(),
                    }, Card)

                    create("TextLabel", {
                        Size = UDim2.new(1, 0, 0, 16),
                        BackgroundTransparency = 1,
                        Text = tostring(iOpts.Text or id),
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                    }, container)

                    local box = create("TextBox", {
                        Size = UDim2.new(1, 0, 0, 24),
                        Position = UDim2.fromOffset(0, 18),
                        BackgroundColor3 = TechUI.Theme.BgControl,
                        Text = tostring(iOpts.Default or ""),
                        PlaceholderText = tostring(iOpts.Placeholder or "..."),
                        PlaceholderColor3 = TechUI.Theme.TextMuted,
                        TextColor3 = TechUI.Theme.TextPrimary,
                        Font = Enum.Font.Code,
                        TextSize = 12,
                        ClearTextOnFocus = false,
                    }, container)
                    create("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
                    local boxStroke = create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, box)
                    create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)

                    local inputObj = {
                        Value = tostring(iOpts.Default or ""),
                        _callbacks = {},
                    }
                    if type(iOpts.Callback) == "function" then
                        inputObj._callbacks[1] = iOpts.Callback
                    end

                    function inputObj:SetValue(val)
                        val = tostring(val or "")
                        self.Value = val
                        if box.Text ~= val then
                            box.Text = val
                        end
                        for _, cb in ipairs(self._callbacks) do
                            pcall(cb, val)
                        end
                    end

                    function inputObj:OnChanged(cb)
                        if type(cb) == "function" then
                            self._callbacks[#self._callbacks + 1] = cb
                        end
                    end

                    TechUI:GiveSignal(box.Focused:Connect(function()
                        tween(boxStroke, 0.12, { Color = TechUI.AccentColor })
                    end))
                    TechUI:GiveSignal(box.FocusLost:Connect(function()
                        tween(boxStroke, 0.12, { Color = TechUI.Theme.Stroke })
                        local txt = box.Text
                        if iOpts.Numeric then
                            txt = txt:match("%-?%d*%.?%d*") or ""
                        end
                        inputObj:SetValue(txt)
                    end))

                    TechUI.Options[id] = inputObj
                    return inputObj
                end

                function GroupObj:AddLabel(text)
                    local row = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 22),
                        BackgroundTransparency = 1,
                        LayoutOrder = nextOrder(),
                    }, Card)
                    create("TextLabel", {
                        Size = UDim2.new(1, -60, 1, 0),
                        BackgroundTransparency = 1,
                        Text = tostring(text),
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                    }, row)
                    local labelObj = {}
                    function labelObj:AddKeyPicker(kId, kOpts)
                        return attachKeyPicker(row, nil, kId, kOpts)
                    end
                    return labelObj
                end

                function GroupObj:AddDropdown(id, dOpts)
                    dOpts = dOpts or {}
                    local values = dOpts.Values or {}
                    local isMulti = dOpts.Multi == true
                    local searchable = dOpts.Searchable == true

                    local wrapper = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 44),
                        AutomaticSize = Enum.AutomaticSize.Y,
                        BackgroundTransparency = 1,
                        LayoutOrder = nextOrder(),
                    }, Card)
                    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, wrapper)

                    create("TextLabel", {
                        Size = UDim2.new(1, 0, 0, 16),
                        BackgroundTransparency = 1,
                        Text = tostring(dOpts.Text or id),
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        LayoutOrder = 1,
                    }, wrapper)

                    local HeaderBtn = create("TextButton", {
                        Size = UDim2.new(1, 0, 0, 26),
                        BackgroundColor3 = TechUI.Theme.BgControl,
                        Text = "",
                        AutoButtonColor = false,
                        LayoutOrder = 2,
                    }, wrapper)
                    create("UICorner", { CornerRadius = UDim.new(0, 6) }, HeaderBtn)
                    local hStroke = create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, HeaderBtn)

                    local DisplayText = create("TextLabel", {
                        Size = UDim2.new(1, -28, 1, 0),
                        Position = UDim2.fromOffset(8, 0),
                        BackgroundTransparency = 1,
                        Text = "--",
                        TextColor3 = TechUI.Theme.TextPrimary,
                        Font = Enum.Font.GothamMedium,
                        TextSize = 12,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                    }, HeaderBtn)

                    local Chevron = create("TextLabel", {
                        Size = UDim2.fromOffset(20, 26),
                        Position = UDim2.new(1, -22, 0, 0),
                        BackgroundTransparency = 1,
                        Text = "v",
                        TextColor3 = TechUI.Theme.TextMuted,
                        Font = Enum.Font.GothamBold,
                        TextSize = 12,
                    }, HeaderBtn)

                    local ListContainer = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y,
                        BackgroundColor3 = TechUI.Theme.BgMain,
                        Visible = false,
                        LayoutOrder = 3,
                    }, wrapper)
                    create("UICorner", { CornerRadius = UDim.new(0, 6) }, ListContainer)
                    create("UIStroke", { Color = TechUI.Theme.Stroke, Thickness = 1 }, ListContainer)
                    create("UIPadding", {
                        PaddingTop = UDim.new(0, 4),
                        PaddingBottom = UDim.new(0, 4),
                        PaddingLeft = UDim.new(0, 4),
                        PaddingRight = UDim.new(0, 4),
                    }, ListContainer)
                    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, ListContainer)

                    local SearchBox
                    if searchable then
                        SearchBox = create("TextBox", {
                            Size = UDim2.new(1, 0, 0, 22),
                            BackgroundColor3 = TechUI.Theme.BgControl,
                            Text = "",
                            PlaceholderText = "搜索...",
                            PlaceholderColor3 = TechUI.Theme.TextMuted,
                            TextColor3 = TechUI.Theme.TextPrimary,
                            Font = Enum.Font.Gotham,
                            TextSize = 11,
                            ClearTextOnFocus = false,
                            LayoutOrder = 0,
                        }, ListContainer)
                        create("UICorner", { CornerRadius = UDim.new(0, 4) }, SearchBox)
                        create("UIPadding", { PaddingLeft = UDim.new(0, 6) }, SearchBox)
                    end

                    local ScrollList = create("ScrollingFrame", {
                        Size = UDim2.new(1, 0, 0, 110),
                        BackgroundTransparency = 1,
                        ScrollBarThickness = 2,
                        ScrollBarImageColor3 = TechUI.Theme.Stroke,
                        CanvasSize = UDim2.fromOffset(0, 0),
                        AutomaticCanvasSize = Enum.AutomaticSize.Y,
                        BorderSizePixel = 0,
                        LayoutOrder = 1,
                    }, ListContainer)
                    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, ScrollList)

                    local initialVal
                    if isMulti then
                        initialVal = type(dOpts.Default) == "table" and dOpts.Default or {}
                    else
                        if type(dOpts.Default) == "number" then
                            initialVal = values[dOpts.Default]
                        else
                            initialVal = dOpts.Default or values[1]
                        end
                    end

                    local dropObj = {
                        Values = values,
                        Value = initialVal,
                        Multi = isMulti,
                        _callbacks = {},
                        _open = false,
                    }
                    if type(dOpts.Callback) == "function" then
                        dropObj._callbacks[1] = dOpts.Callback
                    end

                    local function updateDisplay()
                        if isMulti then
                            local selected = {}
                            for k, v in pairs(dropObj.Value) do
                                if v then selected[#selected + 1] = tostring(k) end
                            end
                            table.sort(selected)
                            DisplayText.Text = #selected > 0 and table.concat(selected, ", ") or "未选择"
                        else
                            DisplayText.Text = dropObj.Value ~= nil and tostring(dropObj.Value) or "--"
                        end
                    end

                    local function rebuildOptions()
                        for _, child in ipairs(ScrollList:GetChildren()) do
                            if child:IsA("TextButton") then
                                child:Destroy()
                            end
                        end

                        local filter = SearchBox and string.lower(SearchBox.Text) or ""
                        local visibleCount = 0
                        for idx, itemVal in ipairs(dropObj.Values) do
                            local itemStr = tostring(itemVal)
                            if filter == "" or string.find(string.lower(itemStr), filter, 1, true) then
                                visibleCount = visibleCount + 1
                                local isSelected = isMulti
                                    and (dropObj.Value[itemVal] == true)
                                    or (dropObj.Value == itemVal)

                                local optBtn = create("TextButton", {
                                    Size = UDim2.new(1, 0, 0, 22),
                                    BackgroundColor3 = isSelected and TechUI.Theme.BgControlHover or TechUI.Theme.BgCard,
                                    Text = (isSelected and "> " or "  ") .. itemStr,
                                    TextColor3 = isSelected and TechUI.AccentColor or TechUI.Theme.TextMuted,
                                    Font = Enum.Font.GothamMedium,
                                    TextSize = 11,
                                    TextXAlignment = Enum.TextXAlignment.Left,
                                    AutoButtonColor = false,
                                    LayoutOrder = idx,
                                }, ScrollList)
                                create("UICorner", { CornerRadius = UDim.new(0, 4) }, optBtn)
                                create("UIPadding", { PaddingLeft = UDim.new(0, 6) }, optBtn)

                                TechUI:GiveSignal(optBtn.MouseButton1Click:Connect(function()
                                    if isMulti then
                                        local nextMap = {}
                                        for k, v in pairs(dropObj.Value) do
                                            nextMap[k] = v
                                        end
                                        nextMap[itemVal] = not (nextMap[itemVal] == true)
                                        dropObj:SetValue(nextMap)
                                    else
                                        dropObj:SetValue(itemVal)
                                        dropObj._open = false
                                        ListContainer.Visible = false
                                        Chevron.Text = "v"
                                    end
                                end))
                            end
                        end
                        ScrollList.Size = UDim2.new(1, 0, 0, math.clamp(visibleCount * 24, 24, 120))
                        updateDisplay()
                    end

                    function dropObj:SetValue(val)
                        if isMulti then
                            self.Value = type(val) == "table" and val or {}
                        else
                            if type(val) == "number" then
                                self.Value = self.Values[val]
                            else
                                self.Value = val
                            end
                        end
                        rebuildOptions()
                        for _, cb in ipairs(self._callbacks) do
                            pcall(cb, self.Value)
                        end
                    end

                    function dropObj:SetValues(newList)
                        self.Values = type(newList) == "table" and newList or {}
                        if not isMulti and self.Value ~= nil and not table.find(self.Values, self.Value) then
                            self.Value = self.Values[1]
                        end
                        rebuildOptions()
                    end

                    function dropObj:OnChanged(cb)
                        if type(cb) == "function" then
                            self._callbacks[#self._callbacks + 1] = cb
                        end
                    end

                    TechUI:GiveSignal(HeaderBtn.MouseButton1Click:Connect(function()
                        dropObj._open = not dropObj._open
                        ListContainer.Visible = dropObj._open
                        Chevron.Text = dropObj._open and "^" or "v"
                        tween(hStroke, 0.12, { Color = dropObj._open and TechUI.AccentColor or TechUI.Theme.Stroke })
                        if dropObj._open then
                            rebuildOptions()
                        end
                    end))

                    if SearchBox then
                        TechUI:GiveSignal(SearchBox:GetPropertyChangedSignal("Text"):Connect(rebuildOptions))
                    end

                    rebuildOptions()
                    TechUI.Options[id] = dropObj
                    return dropObj
                end

                return GroupObj
            end

            self.Tabs[#self.Tabs + 1] = TabObj
            return TabObj
        end

        return WindowObj
    end

    -- Built-in ThemeManager (Tech Accent Presets)
    local TechThemeManager = {
        _lib = TechUI,
        _folder = "EltonsHub",
    }
    function TechThemeManager:SetLibrary(lib) self._lib = lib end
    function TechThemeManager:SetFolder(f) self._folder = f end
    function TechThemeManager:SetDefaultTheme(_) end
    function TechThemeManager:ApplyToTab(tab)
        local group = tab:AddGroupbox({ Side = "Left", Name = "主题配色 // THEME" })
        local presetNames = {}
        for k in pairs(TechUI.AccentPresets) do
            presetNames[#presetNames + 1] = k
        end
        table.sort(presetNames)

        group:AddDropdown("TechAccentTheme", {
            Text = "科技光效主题",
            Values = presetNames,
            Multi = false,
            Default = 1,
            Callback = function(val)
                local col = TechUI.AccentPresets[val]
                if col then
                    TechUI:SetAccent(col)
                end
            end,
        })
    end

    -- Built-in SaveManager (JSON Config Persistence + Obsidian Legacy Support)
    local TechSaveManager = {
        _lib = TechUI,
        _folder = "EltonsHub/Saves/Ultimate Battlegrounds1",
        _ignore = { ConfigNameInput = true, ConfigListDropdown = true },
        _ignoreTheme = false,
        _autoloadLoaded = false,
        _autoloadHadDPI = false,
    }
    function TechSaveManager:SetLibrary(lib) self._lib = lib end
    function TechSaveManager:IgnoreThemeSettings()
        self._ignoreTheme = true
        self._ignore["TechAccentTheme"] = true
    end
    function TechSaveManager:SetIgnoreIndexes(list)
        self._ignore = { ConfigNameInput = true, ConfigListDropdown = true }
        if self._ignoreTheme then
            self._ignore["TechAccentTheme"] = true
        end
        if type(list) == "table" then
            for _, k in ipairs(list) do
                self._ignore[k] = true
            end
        end
    end
    function TechSaveManager:SetFolder(f) self._folder = f end

    local function ensureFolder(path)
        local parts = string.split(path, "/")
        local cur = ""
        for _, p in ipairs(parts) do
            cur = cur == "" and p or (cur .. "/" .. p)
            pcall(function()
                if isfolder and makefolder and not isfolder(cur) then
                    makefolder(cur)
                end
            end)
        end
    end

    function TechSaveManager:GetConfigs()
        local seen = {}
        local out = {}
        local function scanDir(dir)
            pcall(function()
                if isfolder and isfolder(dir) and listfiles then
                    for _, file in ipairs(listfiles(dir)) do
                        local name = file:match("([^/\\]+)%.json$")
                        if name and not seen[name] then
                            seen[name] = true
                            out[#out + 1] = name
                        end
                    end
                end
            end)
        end
        pcall(function() ensureFolder(self._folder) end)
        scanDir(self._folder)
        scanDir(self._folder .. "/settings")
        table.sort(out)
        if #out == 0 then out[1] = "default" end
        return out
    end

    local function sanitizeJsonValue(val, depth)
        depth = depth or 0
        if depth > 4 then return nil end
        local tv = type(val)
        if tv == "string" or tv == "number" or tv == "boolean" then
            return val
        elseif tv == "table" then
            local out = {}
            for k, v in pairs(val) do
                if type(k) == "string" or type(k) == "number" then
                    local sv = sanitizeJsonValue(v, depth + 1)
                    if sv ~= nil then
                        out[tostring(k)] = sv
                    end
                end
            end
            return out
        end
        return nil
    end

    function TechSaveManager:Save(name)
        if not name or name == "" then return false end
        local data = { Toggles = {}, Options = {} }
        for id, t in pairs(self._lib.Toggles) do
            if not self._ignore[id] then
                data.Toggles[id] = t.Value == true
            end
        end
        for id, o in pairs(self._lib.Options) do
            if not self._ignore[id] and o.Value ~= nil then
                local safeVal = sanitizeJsonValue(o.Value)
                if safeVal ~= nil then
                    data.Options[id] = safeVal
                end
            end
        end
        local ok = pcall(function()
            ensureFolder(self._folder)
            local encoded = HttpService:JSONEncode(data)
            writefile(self._folder .. "/" .. name .. ".json", encoded)
            -- Clean up legacy settings/ duplicate of the same name if present
            local legacyPath = self._folder .. "/settings/" .. name .. ".json"
            if isfile and delfile and isfile(legacyPath) then
                pcall(delfile, legacyPath)
            end
        end)
        return ok
    end

    function TechSaveManager:Load(name)
        if not name or name == "" then return false end
        local candidates = {
            self._folder .. "/" .. name .. ".json",
            self._folder .. "/settings/" .. name .. ".json",
        }
        local raw
        for _, p in ipairs(candidates) do
            local ok, content = pcall(function()
                return isfile and isfile(p) and readfile(p)
            end)
            if ok and content and content ~= "" then
                raw = content
                break
            end
        end
        if not raw then return false end
        local decodedOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
        if not decodedOk or type(data) ~= "table" then return false end

        self._autoloadHadDPI = false
        withPluginIdentity(function()
            -- TechUI native format
            if type(data.Toggles) == "table" then
                for id, val in pairs(data.Toggles) do
                    local t = self._lib.Toggles[id]
                    if t and not self._ignore[id] then
                        pcall(t.SetValue, t, val)
                    end
                end
            end
            if type(data.Options) == "table" then
                for id, val in pairs(data.Options) do
                    local o = self._lib.Options[id]
                    if o and not self._ignore[id] then
                        if id == "LibraryDPIScale" then
                            self._autoloadHadDPI = true
                        end
                        pcall(o.SetValue, o, val)
                    end
                end
            end
            -- Legacy Obsidian SaveManager format (data.objects)
            if type(data.objects) == "table" then
                for _, obj in ipairs(data.objects) do
                    if type(obj) == "table" and obj.idx and not self._ignore[obj.idx] then
                        if obj.type == "Toggle" and self._lib.Toggles[obj.idx] then
                            pcall(self._lib.Toggles[obj.idx].SetValue, self._lib.Toggles[obj.idx], obj.value == true)
                        elseif obj.type == "KeyPicker" and self._lib.Options[obj.idx] then
                            pcall(self._lib.Options[obj.idx].SetValue, self._lib.Options[obj.idx], { obj.key or "None", obj.mode or "Toggle" })
                        elseif self._lib.Options[obj.idx] and obj.value ~= nil then
                            if obj.idx == "LibraryDPIScale" then
                                self._autoloadHadDPI = true
                            end
                            pcall(self._lib.Options[obj.idx].SetValue, self._lib.Options[obj.idx], obj.value)
                        end
                    end
                end
            end
        end)
        return true
    end

    function TechSaveManager:Delete(name)
        if not name or name == "" then return false end
        local deleted = false
        local targets = {
            self._folder .. "/" .. name .. ".json",
            self._folder .. "/settings/" .. name .. ".json",
        }
        for _, p in ipairs(targets) do
            pcall(function()
                if isfile and delfile and isfile(p) then
                    delfile(p)
                    deleted = true
                end
            end)
        end
        pcall(function()
            local autoCandidates = {
                self._folder .. "/autoload.txt",
                self._folder .. "/settings/autoload.txt",
            }
            for _, autoPath in ipairs(autoCandidates) do
                if isfile and isfile(autoPath) then
                    local cur = (readfile(autoPath):match("^%s*(.-)%s*$") or "")
                    if cur == name and delfile then
                        delfile(autoPath)
                    end
                end
            end
        end)
        return deleted
    end

    function TechSaveManager:LoadAutoloadConfig()
        pcall(function()
            local autoCandidates = {
                self._folder .. "/autoload.txt",
                self._folder .. "/settings/autoload.txt",
            }
            for _, autoPath in ipairs(autoCandidates) do
                if isfile and isfile(autoPath) then
                    local name = (readfile(autoPath):match("^%s*(.-)%s*$") or "")
                    if name ~= "" and name ~= "none" then
                        self._autoloadLoaded = self:Load(name)
                        break
                    end
                end
            end
        end)
    end

    function TechSaveManager:BuildConfigSection(tab)
        local group = tab:AddGroupbox({ Side = "Left", Name = "配置管理 // CONFIG" })
        local nameInput = group:AddInput("ConfigNameInput", {
            Text = "配置名称",
            Default = "default",
        })
        local listDrop = group:AddDropdown("ConfigListDropdown", {
            Text = "已保存配置",
            Values = self:GetConfigs(),
            Multi = false,
            Default = 1,
            Callback = function(val)
                if val and val ~= "" then
                    nameInput:SetValue(tostring(val))
                end
            end,
        })
        group:AddButton("保存配置", function()
            local cfgName = (nameInput.Value ~= "" and nameInput.Value) or tostring(listDrop.Value)
            if self:Save(cfgName) then
                listDrop:SetValues(self:GetConfigs())
                listDrop:SetValue(cfgName)
                TechUI:Notify("配置已保存: " .. cfgName, 2.5)
            else
                TechUI:Notify("配置保存失败，请检查文件权限", 3)
            end
        end)
        group:AddButton("加载配置", function()
            local cfgName = tostring(listDrop.Value)
            if self:Load(cfgName) then
                TechUI:Notify("配置已加载: " .. cfgName, 2.5)
            else
                TechUI:Notify("未找到配置: " .. cfgName, 2.5)
            end
        end)
        group:AddButton("设为自动加载", function()
            local cfgName = tostring(listDrop.Value)
            pcall(function()
                ensureFolder(self._folder)
                writefile(self._folder .. "/autoload.txt", cfgName)
                TechUI:Notify("已设为默认配置: " .. cfgName, 2.5)
            end)
        end)
        group:AddButton("删除配置", function()
            local cfgName = tostring(listDrop.Value)
            if self:Delete(cfgName) then
                local nextList = self:GetConfigs()
                listDrop:SetValues(nextList)
                if nextList[1] then
                    listDrop:SetValue(nextList[1])
                    nameInput:SetValue(nextList[1])
                end
                TechUI:Notify("配置已删除: " .. cfgName, 2.5)
            else
                TechUI:Notify("未找到可删除的配置: " .. cfgName, 2.5)
            end
        end)
        group:AddButton("刷新配置列表", function()
            listDrop:SetValues(self:GetConfigs())
        end)
    end

    -- Minimalist Tech Floating Pill Button (PC & Mobile)
    task.spawn(function()
        repeat task.wait() until game:IsLoaded()
        if TechUI.Unloaded then return end

        local FloatGui = create("ScreenGui", {
            Name = "ControlButtonGUI",
            ResetOnSpawn = false,
            DisplayOrder = 999999999,
        }, getGuiParent())
        TechUI.ControlButtonGui = FloatGui

        local PillBtn = create("TextButton", {
            Size = UDim2.fromOffset(92, 30),
            Position = UDim2.new(0, 18, 0.22, 0),
            BackgroundColor3 = TechUI.Theme.BgMain,
            BackgroundTransparency = 0.08,
            Text = "",
            AutoButtonColor = false,
        }, FloatGui)
        create("UICorner", { CornerRadius = UDim.new(1, 0) }, PillBtn)
        local pStroke = create("UIStroke", { Thickness = 1.2, Transparency = 0.2 }, PillBtn)
        registerAccent(pStroke, "Color", 0.7)

        local pDot = create("Frame", {
            Size = UDim2.fromOffset(6, 6),
            Position = UDim2.new(0, 12, 0.5, -3),
            BorderSizePixel = 0,
        }, PillBtn)
        create("UICorner", { CornerRadius = UDim.new(1, 0) }, pDot)
        registerAccent(pDot, "BackgroundColor3")

        local pText = create("TextLabel", {
            Size = UDim2.new(1, -24, 1, 0),
            Position = UDim2.fromOffset(22, 0),
            BackgroundTransparency = 1,
            Text = "UBG // UI",
            TextColor3 = TechUI.Theme.TextPrimary,
            Font = Enum.Font.Code,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, PillBtn)

        local dragging = false
        local moved = false
        local dragStart, startPos

        TechUI:GiveSignal(PillBtn.MouseEnter:Connect(function()
            tween(PillBtn, 0.12, { BackgroundColor3 = TechUI.Theme.BgControlHover })
        end))
        TechUI:GiveSignal(PillBtn.MouseLeave:Connect(function()
            tween(PillBtn, 0.12, { BackgroundColor3 = TechUI.Theme.BgMain })
        end))
        TechUI:GiveSignal(PillBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                moved = false
                dragStart = input.Position
                startPos = PillBtn.Position
            end
        end))
        TechUI:GiveSignal(PillBtn.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
                if not moved then
                    TechUI:Toggle()
                end
            end
        end))
        TechUI:GiveSignal(UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                if delta.Magnitude > 4 then
                    moved = true
                end
                PillBtn.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end))
    end)

    Library = TechUI
    ThemeManager = TechThemeManager
    SaveManager = TechSaveManager
end

local Options = Library.Options
local IsMobileDevice = Library.IsMobile == true
do
    local environment = getgenv and getgenv() or _G
    environment._UBG = Library
end

local Window = Library:CreateWindow({
    Title = "终极战场",
    Footer = "by Doro",
    Size = IsMobileDevice
        and UDim2.fromOffset(720, 440)
        or UDim2.fromOffset(780, 520),
})

if IsMobileDevice then
    Library:SetDPIScale(75)
end

local TabPages = {
    Rage = Window:AddTab("暴力", "skull"),
    Farm = Window:AddTab("刷取", "list"),
    Misc = Window:AddTab("杂项", "box"),
    Settings = Window:AddTab("设置", "settings"),
}

local Groups = {
    RageKillAura = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "杀戮光环设置", PopOut = false }),
    RageDamage = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "伤害倍率设置", PopOut = false }),
    RageGodMode = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "上帝模式", PopOut = false }),
    RageVoidDefense = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "卡虚空防御 (防攻击)", PopOut = false }),
    RageCombat = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "战斗功能", PopOut = false }),
    RageLagServer = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "卡服", PopOut = false }),
    RageFakeLag = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "假延迟", PopOut = false }),
    RageAntiLag = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "防止服务器滞后", PopOut = false }),
    RageWallCombo = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "组合墙", PopOut = false }),
    RageSpamAbility = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "延迟/重复攻击", PopOut = false }),
    RageOmega = TabPages.Rage:AddGroupbox({ Side = "Left", Name = "终极狂暴攻击 (全引擎合击)", PopOut = false }),
    RageSameFrameAbility = TabPages.Rage:AddGroupbox({ Side = "Right", Name = "单帧多技能连发", PopOut = false }),
    FarmPlayerTeleport = TabPages.Farm:AddGroupbox({ Side = "Left", Name = "传送服务器玩家", PopOut = false }),
    FarmAutoFarm = TabPages.Farm:AddGroupbox({ Side = "Right", Name = "杀戮全图", PopOut = false }),
    FarmServerHop = TabPages.Farm:AddGroupbox({ Side = "Left", Name = "自动切换服务器", PopOut = false }),
    MiscGeneral = TabPages.Misc:AddGroupbox({ Side = "Left", Name = "常规杂项", PopOut = false }),
    MiscESP = TabPages.Misc:AddGroupbox({ Side = "Right", Name = "ESP设置", PopOut = false }),
}

local SettingsFolder = ReplicatedStorage:WaitForChild("Settings", 5)
local Folders = {
    Toggles = SettingsFolder and SettingsFolder:WaitForChild("Toggles", 5) or nil,
    Multipliers = SettingsFolder and SettingsFolder:WaitForChild("Multipliers", 5) or nil,
    Cooldowns = SettingsFolder and SettingsFolder:WaitForChild("Cooldowns", 5) or nil,
}

local KillAuraConfig = {
    KillAuraEnabled = false,
    KillAuraRangeEnabled = false,
    KillAuraDistance = 67.5,
    KillAuraV2Enabled = false,
    KillAuraV2Distance = 67.5,
    TargetSelection = "Closest",
    IgnoreFriends = false,
    IgnoreTeammates = true,
    IgnoreDeadPlayers = true,
    BypassStateChecks = false,
    PauseWhenControlled = true,
    SkipBlocking = false,
    AutoEscapeActive = false,
    Whitelist = {},
    V2BlacklistOnly = false,
    V2Blacklist = {},
    KillAuraLoop = nil,
    AttackLoop = nil,
    FriendCache = {},
    KillAuraInterval = 0.1,
    TargetRefreshInterval = 0.2,
    LastTargetRefresh = 0,
    CachedTargets = {},
    CachedSelection = nil,
    CachedCharacter = nil,
    HitBuffer = {},
    RangeVisualEnabled = false,
    RangeVisualPart = nil,
    RangeVisualConnection = nil,
    RangeVisualElapsed = 0,
    RangeVisualRadius = 0,
    RangeVisualVisible = false,
    RangeVisualAttachments = {},
    RangeVisualBeams = {},
}

local RemoteCache = {
    CharactersFolder = nil,
    RemotesFolder = nil,
    AbilitiesRemote = nil,
    CombatRemote = nil,
    Core = nil,
    RemoteLibrary = nil,
    RageAutoBlockEnabled = false,
}

local GrabSpin = {
    Enabled = false,
    Speed = 1440,
    Connection = nil,
    GrabModule = nil,
    FaceModule = nil,
    ValidateModule = nil,
    LastModuleAttempt = 0,
    FacingLocked = false,
    Target = nil,
}

local function getGrabModules()
    if GrabSpin.GrabModule and GrabSpin.FaceModule and GrabSpin.ValidateModule then
        return GrabSpin.GrabModule, GrabSpin.FaceModule, GrabSpin.ValidateModule
    end

    local now = os.clock()
    if now - GrabSpin.LastModuleAttempt < 1 then
        return nil
    end
    GrabSpin.LastModuleAttempt = now

    local ok, grab, face, validate = pcall(function()
        local core = RemoteCache.Core or require(ReplicatedStorage:WaitForChild("Core"))
        RemoteCache.Core = core
        return core.Get("Combat", "Grab"),
            core.Get("Character", "Face"),
            core.Get("Character", "Validate")
    end)
    if ok and type(grab) == "table" and type(grab.GetGrabbing) == "function"
        and type(face) == "table" and type(face.AutoRotate) == "function"
        and type(validate) == "table" and type(validate.CFrame) == "function" then
        GrabSpin.GrabModule = grab
        GrabSpin.FaceModule = face
        GrabSpin.ValidateModule = validate
        return grab, face, validate
    end
end

local function releaseGrabSpinFacing()
    if not GrabSpin.FacingLocked then return end
    GrabSpin.FacingLocked = false
    local face = GrabSpin.FaceModule
    if face then
        pcall(face.AutoRotate, "GrabSpin", true)
    end
end

local function stopGrabSpin()
    if GrabSpin.Connection then
        GrabSpin.Connection:Disconnect()
        GrabSpin.Connection = nil
    end
    releaseGrabSpinFacing()
    GrabSpin.Target = nil
end

local function startGrabSpin()
    stopGrabSpin()
    if not GrabSpin.Enabled then return end

    GrabSpin.Connection = RunService.Heartbeat:Connect(function(deltaTime)
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local grab, face, validate = getGrabModules()
        if not root or not humanoid or humanoid.Health <= 0 or not grab then
            releaseGrabSpinFacing()
            GrabSpin.Target = nil
            return
        end

        local ok, target = pcall(grab.GetGrabbing, character)
        if not ok or typeof(target) ~= "Instance" or not target:IsDescendantOf(workspace) then
            releaseGrabSpinFacing()
            GrabSpin.Target = nil
            return
        end

        GrabSpin.Target = target
        if not GrabSpin.FacingLocked then
            GrabSpin.FacingLocked = true
            face.AutoRotate("GrabSpin", false)
        end

        local angle = math.rad(GrabSpin.Speed) * math.min(deltaTime, 1 / 20)
        local spinCFrame = root.CFrame * CFrame.Angles(0, angle, 0)
        local moved = pcall(validate.CFrame, spinCFrame)
        if not moved then
            root.CFrame = spinCFrame
        end
    end)
end

local getThreadIdentity = getthreadidentity or getthreadcontext
local setThreadIdentity = setthreadidentity or setthreadcontext
local hasGetIdentity = type(getThreadIdentity) == "function"
local hasSetIdentity = type(setThreadIdentity) == "function"

local function RunWithIdentity(identity, callback, ...)
    if not hasSetIdentity then
        return pcall(callback, ...)
    end

    local originalIdentity = 8
    if hasGetIdentity then
        local success, currentIdentity = pcall(getThreadIdentity)
        if success and type(currentIdentity) == "number" then
            originalIdentity = currentIdentity
        end
    end

    pcall(setThreadIdentity, identity)
    local results = table.pack(pcall(callback, ...))
    pcall(setThreadIdentity, originalIdentity)

    return table.unpack(results, 1, results.n)
end

local function CallWithIdentity(identity, callback, ...)
    if not hasSetIdentity then
        return pcall(callback, ...)
    end

    local originalIdentity = 8
    if hasGetIdentity then
        local success, currentIdentity = pcall(getThreadIdentity)
        if success and type(currentIdentity) == "number" then
            originalIdentity = currentIdentity
        end
    end

    pcall(setThreadIdentity, identity)
    local success, err = pcall(callback, ...)
    pcall(setThreadIdentity, originalIdentity)
    return success, err
end

local SharedRuntime = {
    PlayerData = {},
    PlayerOrder = {},
    PlayerConnections = {},
    SchedulerJobs = {
        Heartbeat = {},
        Render = {},
    },
    SchedulerConnections = {},
}

function SharedRuntime:RefreshCharacter(player, character)
    local data = self.PlayerData[player]
    if not data then
        data = {}
        self.PlayerData[player] = data
    end

    character = character or player.Character
    data.Character = character
    data.Humanoid = character and character:FindFirstChildOfClass("Humanoid") or nil
    data.Root = character and character:FindFirstChild("HumanoidRootPart") or nil
    return data
end

function SharedRuntime:GetCharacterData(player)
    if not player then return nil end
    local data = self.PlayerData[player]
    local character = player.Character
    if not data or data.Character ~= character then
        data = self:RefreshCharacter(player, character)
    elseif character then
        if not data.Humanoid or data.Humanoid.Parent ~= character then
            data.Humanoid = character:FindFirstChildOfClass("Humanoid")
        end
        if not data.Root or data.Root.Parent ~= character then
            data.Root = character:FindFirstChild("HumanoidRootPart")
        end
    end
    return data
end

function SharedRuntime:BindPlayer(player)
    if self.PlayerData[player] then return end
    self.PlayerOrder[#self.PlayerOrder + 1] = player
    self:RefreshCharacter(player, player.Character)
    self.PlayerConnections[player] = player.CharacterAdded:Connect(function(character)
        self:RefreshCharacter(player, character)
    end)
end

function SharedRuntime:UnbindPlayer(player)
    local connection = self.PlayerConnections[player]
    if connection then
        connection:Disconnect()
        self.PlayerConnections[player] = nil
    end
    self.PlayerData[player] = nil
    local index = table.find(self.PlayerOrder, player)
    if index then table.remove(self.PlayerOrder, index) end
end

function SharedRuntime:ForEachPlayer(callback, includeLocalPlayer)
    for index = 1, #self.PlayerOrder do
        local player = self.PlayerOrder[index]
        if player and player.Parent and (includeLocalPlayer or player ~= LocalPlayer) then
            callback(player, self:GetCharacterData(player))
        end
    end
end

function SharedRuntime:GetCharacterHealth(data)
    local humanoid = data and data.Humanoid
    if not humanoid or not humanoid.Parent then return 0 end
    local attributeHealth = humanoid:GetAttribute("Health")
    if typeof(attributeHealth) == "number" then
        return attributeHealth
    end
    return humanoid.Health
end

function SharedRuntime:ForEachAliveTarget(callback, originRoot, maxDistance)
    local originPosition = originRoot and originRoot.Position
    local distanceLimit = tonumber(maxDistance) or math.huge

    for index = 1, #self.PlayerOrder do
        local player = self.PlayerOrder[index]
        if player and player ~= LocalPlayer and player.Parent then
            local data = self:GetCharacterData(player)
            local root = data and data.Root
            local health = self:GetCharacterHealth(data)
            if data and data.Character and root and health > 0 then
                local distance = originPosition
                    and (root.Position - originPosition).Magnitude
                    or 0
                if distance <= distanceLimit then
                    callback(player, data, distance, health)
                end
            end
        end
    end
end

function SharedRuntime:GetPlayerByName(name)
    for index = 1, #self.PlayerOrder do
        local player = self.PlayerOrder[index]
        if player and player.Parent and player.Name == name then
            return player
        end
    end
end

function SharedRuntime:GetLocalCharacterName()
    local charVal = self._LocalCharValue
    if not charVal or not charVal.Parent then
        local data = LocalPlayer:FindFirstChild("Data")
        charVal = data and data:FindFirstChild("Character")
        self._LocalCharValue = charVal
    end
    local value = charVal and charVal.Value
    return (value and value ~= "") and value or nil
end

function SharedRuntime:_DisconnectSchedulerIfIdle(mode)
    if next(self.SchedulerJobs[mode]) ~= nil then return end
    local connection = self.SchedulerConnections[mode]
    if connection then
        connection:Disconnect()
        self.SchedulerConnections[mode] = nil
    end
end

function SharedRuntime:_EnsureScheduler(mode)
    if self.SchedulerConnections[mode] then return end
    local signal = mode == "Render" and RunService.RenderStepped or RunService.Heartbeat
    local snapshot = {}
    self.SchedulerConnections[mode] = signal:Connect(function(deltaTime)
        local jobs = self.SchedulerJobs[mode]
        local count = 0
        for _, job in pairs(jobs) do
            count = count + 1
            snapshot[count] = job
        end
        for i = count + 1, #snapshot do
            snapshot[i] = nil
        end
        for i = 1, count do
            local job = snapshot[i]
            if job then
                job.Elapsed = job.Elapsed + deltaTime
                if job.Interval <= 0 or job.Elapsed >= job.Interval then
                    local elapsed = job.Elapsed
                    job.Elapsed = 0
                    pcall(job.Callback, elapsed)
                end
            end
        end
    end)
end

function SharedRuntime:AddJob(name, mode, interval, callback)
    mode = mode == "Render" and "Render" or "Heartbeat"
    self.SchedulerJobs[mode][name] = {
        Interval = math.max(tonumber(interval) or 0, 0),
        Elapsed = 0,
        Callback = callback,
    }
    self:_EnsureScheduler(mode)
end

function SharedRuntime:RemoveJob(name, mode)
    mode = mode == "Render" and "Render" or "Heartbeat"
    self.SchedulerJobs[mode][name] = nil
    self:_DisconnectSchedulerIfIdle(mode)
end

function SharedRuntime:Destroy()
    for mode, jobs in pairs(self.SchedulerJobs) do
        table.clear(jobs)
        local connection = self.SchedulerConnections[mode]
        if connection then connection:Disconnect() end
        self.SchedulerConnections[mode] = nil
    end
    for player in pairs(self.PlayerData) do
        self:UnbindPlayer(player)
    end
    self._LocalCharValue = nil
end

for _, player in ipairs(Players:GetPlayers()) do
    SharedRuntime:BindPlayer(player)
end
SharedRuntime.PlayerAddedConnection = Players.PlayerAdded:Connect(function(player)
    SharedRuntime:BindPlayer(player)
end)
SharedRuntime.PlayerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
    SharedRuntime:UnbindPlayer(player)
end)

Library:OnUnload(function()
    if SharedRuntime.PlayerAddedConnection then SharedRuntime.PlayerAddedConnection:Disconnect() end
    if SharedRuntime.PlayerRemovingConnection then SharedRuntime.PlayerRemovingConnection:Disconnect() end
    SharedRuntime:Destroy()
end)

local function InitializeRemoteCache()
    task.spawn(function()
        RemoteCache.CharactersFolder = ReplicatedStorage:WaitForChild("Characters")
        RemoteCache.RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
        RemoteCache.AbilitiesRemote = RemoteCache.RemotesFolder:WaitForChild("Abilities"):WaitForChild("Ability")
        RemoteCache.CombatRemote = RemoteCache.RemotesFolder:WaitForChild("Combat"):WaitForChild("Action")
        local coreModule = ReplicatedStorage:WaitForChild("Core")
        local success, core = pcall(require, coreModule)
        if success and type(core) == "table" then
            RemoteCache.Core = core
            local remoteSuccess, remoteLibrary = pcall(core.Library, "Remote")
            if remoteSuccess and type(remoteLibrary) == "table" then
                RemoteCache.RemoteLibrary = remoteLibrary
            end
        end
    end)
end

InitializeRemoteCache()

local function startKillAuraRange()
    if KillAuraConfig.KillAuraLoop then return end

    KillAuraConfig.KillAuraLoop = task.spawn(function()
        while KillAuraConfig.KillAuraRangeEnabled do
            local localData = SharedRuntime:GetCharacterData(LocalPlayer)
            local root = localData and localData.Root
            local remoteLibrary = RemoteCache.RemoteLibrary
            if root and remoteLibrary and type(remoteLibrary.Send) == "function" then
                pcall(remoteLibrary.Send, "Dash", root.CFrame, "L", 1)
            end
            task.wait(0.1)
        end

        KillAuraConfig.KillAuraLoop = nil
    end)
end

local function stopKillAuraRange()
    KillAuraConfig.KillAuraRangeEnabled = false
    if KillAuraConfig.KillAuraLoop then
        task.cancel(KillAuraConfig.KillAuraLoop)
        KillAuraConfig.KillAuraLoop = nil
    end
end

local function destroyKillAuraRangeVisual()
    if KillAuraConfig.RangeVisualConnection then
        KillAuraConfig.RangeVisualConnection:Disconnect()
        KillAuraConfig.RangeVisualConnection = nil
    end

    if KillAuraConfig.RangeVisualPart then
        KillAuraConfig.RangeVisualPart:Destroy()
        KillAuraConfig.RangeVisualPart = nil
    end

    KillAuraConfig.RangeVisualElapsed = 0
    KillAuraConfig.RangeVisualRadius = 0
    KillAuraConfig.RangeVisualVisible = false
    table.clear(KillAuraConfig.RangeVisualAttachments)
    table.clear(KillAuraConfig.RangeVisualBeams)
end

local function updateKillAuraRangeGeometry(radius)
    if KillAuraConfig.RangeVisualRadius == radius then return end

    local attachments = KillAuraConfig.RangeVisualAttachments
    local segmentCount = #attachments
    for index = 1, segmentCount do
        local angle = ((index - 1) / segmentCount) * math.pi * 2
        attachments[index].Position = Vector3.new(
            math.cos(angle) * radius,
            0,
            math.sin(angle) * radius
        )
    end

    KillAuraConfig.RangeVisualRadius = radius
end

local function setKillAuraRangeVisualVisible(visible)
    if KillAuraConfig.RangeVisualVisible == visible then return end
    KillAuraConfig.RangeVisualVisible = visible

    local beams = KillAuraConfig.RangeVisualBeams
    for index = 1, #beams do
        beams[index].Enabled = visible
    end
end

local function getKillAuraRangeVisualRadius()
    if KillAuraConfig.KillAuraV2Enabled then
        return KillAuraConfig.KillAuraV2Distance
    end
    return KillAuraConfig.KillAuraDistance
end

local function createKillAuraRangeVisual()
    local currentPart = KillAuraConfig.RangeVisualPart
    if currentPart and currentPart.Parent then
        return currentPart
    end

    table.clear(KillAuraConfig.RangeVisualAttachments)
    table.clear(KillAuraConfig.RangeVisualBeams)

    local anchor = Instance.new("Part")
    anchor.Name = "_KillAuraRangeVisual"
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.CastShadow = false
    anchor.Transparency = 1
    anchor.Size = Vector3.new(0.05, 0.05, 0.05)

    local segmentCount = 48
    local attachments = KillAuraConfig.RangeVisualAttachments
    local beams = KillAuraConfig.RangeVisualBeams
    for index = 1, segmentCount do
        local attachment = Instance.new("Attachment")
        attachment.Name = "Point" .. index
        attachment.Parent = anchor
        attachments[index] = attachment
    end

    for index = 1, segmentCount do
        local beam = Instance.new("Beam")
        beam.Name = "Segment" .. index
        beam.Attachment0 = attachments[index]
        beam.Attachment1 = attachments[(index % segmentCount) + 1]
        beam.Color = ColorSequence.new(Color3.fromRGB(255, 70, 70))
        beam.Transparency = NumberSequence.new(0.15)
        beam.Width0 = 0.22
        beam.Width1 = 0.22
        beam.LightEmission = 1
        beam.LightInfluence = 0
        beam.FaceCamera = true
        beam.Parent = anchor
        beams[index] = beam
    end

    anchor.Parent = workspace
    KillAuraConfig.RangeVisualPart = anchor
    KillAuraConfig.RangeVisualRadius = 0
    updateKillAuraRangeGeometry(getKillAuraRangeVisualRadius())
    return anchor
end

local function updateKillAuraRangeVisual(forceSizeUpdate)
    if not KillAuraConfig.RangeVisualEnabled then return end

    local characterData = SharedRuntime:GetCharacterData(LocalPlayer)
    local root = characterData and characterData.Root
    local anchor = createKillAuraRangeVisual()
    if not root then
        setKillAuraRangeVisualVisible(false)
        return
    end

    local visualRadius = getKillAuraRangeVisualRadius()
    if forceSizeUpdate or KillAuraConfig.RangeVisualRadius ~= visualRadius then
        updateKillAuraRangeGeometry(visualRadius)
    end

    anchor.CFrame = CFrame.new(root.Position)
    setKillAuraRangeVisualVisible(true)
end

local function startKillAuraRangeVisual()
    KillAuraConfig.RangeVisualEnabled = true
    updateKillAuraRangeVisual(true)
    if KillAuraConfig.RangeVisualConnection then return end

    KillAuraConfig.RangeVisualElapsed = 0
    KillAuraConfig.RangeVisualConnection = RunService.Heartbeat:Connect(function(deltaTime)
        KillAuraConfig.RangeVisualElapsed = KillAuraConfig.RangeVisualElapsed + deltaTime
        if KillAuraConfig.RangeVisualElapsed < (1 / 30) then return end
        KillAuraConfig.RangeVisualElapsed = 0
        updateKillAuraRangeVisual(false)
    end)
end

local function stopKillAuraRangeVisual()
    KillAuraConfig.RangeVisualEnabled = false
    destroyKillAuraRangeVisual()
end


local function isRankedTeammate(player)
    if not KillAuraConfig.IgnoreTeammates or not player or player == LocalPlayer then
        return false
    end

    if LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team then
        return true
    end
    if not LocalPlayer.Neutral and not player.Neutral and LocalPlayer.TeamColor == player.TeamColor then
        return true
    end

    local localChar = LocalPlayer.Character
    local targetChar = player.Character
    for _, attr in ipairs({ "Team", "Party", "Squad", "MatchTeam", "Side" }) do
        local lpAttr = player:GetAttribute(attr) or (targetChar and targetChar:GetAttribute(attr))
        local myAttr = LocalPlayer:GetAttribute(attr) or (localChar and localChar:GetAttribute(attr))
        if myAttr ~= nil and lpAttr ~= nil and myAttr == lpAttr then
            return true
        end
    end

    local myData = LocalPlayer:FindFirstChild("Data")
    local tpData = player:FindFirstChild("Data")
    if myData and tpData then
        local myTeamVal = myData:FindFirstChild("Team")
        local tpTeamVal = tpData:FindFirstChild("Team")
        if myTeamVal and tpTeamVal and myTeamVal.Value ~= nil and myTeamVal.Value ~= "" and myTeamVal.Value == tpTeamVal.Value then
            return true
        end
    end

    return false
end

local function isCachedFriend(player)
    local userId = player.UserId
    local cached = KillAuraConfig.FriendCache[userId]
    if cached ~= nil then return cached end

    local success, result = pcall(LocalPlayer.IsFriendsWith, LocalPlayer, userId)
    cached = success and result == true
    KillAuraConfig.FriendCache[userId] = cached
    return cached
end

Library:GiveSignal(Players.PlayerRemoving:Connect(function(player)
    KillAuraConfig.FriendCache[player.UserId] = nil
end))

local function getKillAuraHealth(humanoid)
    if not humanoid then return 0, 0 end

    local health = humanoid:GetAttribute("Health") or humanoid.Health or 0
    local maximumHealth = humanoid:GetAttribute("MaxHealth") or humanoid.MaxHealth or 0
    return health, maximumHealth
end

local function getKillAuraRepetitions(characterName, health, maximumHealth)
    local maximumRepetitions = characterName == "Gon" and 200 or 500
    if health <= 0 or maximumHealth <= 0 or health >= maximumHealth then
        return maximumRepetitions
    end

    local proportional = math.ceil(maximumRepetitions * (health / maximumHealth)) + 2
    local minimum = math.ceil(maximumRepetitions * 0.25)
    return math.clamp(proportional, minimum, maximumRepetitions)
end

local function isValidKillAuraTarget(player, targetData, character, localPosition, maximumDistanceSquared)
    if not targetData or not targetData.Character then return false end

    local targetCharacter = targetData.Character
    local targetHumanoid = targetData.Humanoid
    local targetRoot = targetData.Root
    if not targetRoot or not targetRoot.Parent or not targetHumanoid then return false end

    local health = getKillAuraHealth(targetHumanoid)
    local validState = true

    if not KillAuraConfig.BypassStateChecks then
        local targetCutscene = targetCharacter:GetAttribute("Cutscene")
        local sameCutscene = targetCutscene == character:GetAttribute("Cutscene") or targetCutscene == nil
        local grabbedBy = targetCharacter:GetAttribute("Grabbed")
        local victimOf = targetCharacter:GetAttribute("Victim")
        validState = not targetCharacter:GetAttribute("Ignore")
            and sameCutscene
            and (not grabbedBy or grabbedBy == character.Name)
            and (not victimOf or victimOf == character.Name)
            and not targetCharacter:GetAttribute("Invincible")
            and not targetCharacter:GetAttribute("Grabbing")
    end

    if KillAuraConfig.SkipBlocking and (
        targetCharacter:GetAttribute("Blocking") == true
        or targetCharacter:GetAttribute("Block") == true
    ) then
        return false
    end

    if (KillAuraConfig.IgnoreDeadPlayers and health <= 0)
        or not validState
        or isRankedTeammate(player)
        or (KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name])
        or (KillAuraConfig.IgnoreFriends and isCachedFriend(player)) then
        return false
    end

    local offset = targetRoot.Position - localPosition
    return offset:Dot(offset) < maximumDistanceSquared, health
end

local function refreshKillAuraTargets(character, localPosition, maximumDistanceSquared, selection)
    local cachedTargets = KillAuraConfig.CachedTargets
    table.clear(cachedTargets)

    local bestTarget
    local bestMetric = math.huge
    for index = 1, #SharedRuntime.PlayerOrder do
        local player = SharedRuntime.PlayerOrder[index]
        local targetData = player ~= LocalPlayer and SharedRuntime:GetCharacterData(player) or nil
        local valid, health = isValidKillAuraTarget(
            player,
            targetData,
            character,
            localPosition,
            maximumDistanceSquared
        )

        if valid then
            if selection == "全范围" then
                cachedTargets[#cachedTargets + 1] = { Player = player, Data = targetData }
            else
                local offset = targetData.Root.Position - localPosition
                local distanceSquared = offset:Dot(offset)
                local metric
                if selection == "最低的" then
                    metric = health
                elseif selection == "近距残血" then
                    local _, maxHealth = getKillAuraHealth(targetData.Humanoid)
                    local ratio = maxHealth > 0 and math.clamp(health / maxHealth, 0.05, 1) or 1
                    metric = distanceSquared * (ratio <= 0.3 and ratio * 0.5 or ratio)
                else
                    metric = distanceSquared
                end
                if metric < bestMetric then
                    bestMetric = metric
                    bestTarget = { Player = player, Data = targetData }
                end
            end
        end
    end

    if bestTarget then
        cachedTargets[1] = bestTarget
    end

    KillAuraConfig.LastTargetRefresh = os.clock()
    KillAuraConfig.CachedSelection = selection
    KillAuraConfig.CachedCharacter = character
end

local function executeKillAuraAttack()
    if not KillAuraConfig.KillAuraEnabled then return end

    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local character = localData and localData.Character
    local localRoot = localData and localData.Root
    local humanoid = localData and localData.Humanoid
    if not character or not localRoot or not humanoid or humanoid.Health <= 0 then return end
    if KillAuraConfig.PauseWhenControlled and (
        character:GetAttribute("Ragdoll") ~= nil
        or character:GetAttribute("Grabbed") ~= nil
        or character:GetAttribute("Cutscene") ~= nil
    ) then
        return
    end

    local characterName = SharedRuntime:GetLocalCharacterName()
    local characterFolder = characterName
        and RemoteCache.CharactersFolder
        and RemoteCache.CharactersFolder:FindFirstChild(characterName)
    local wallCombo = characterFolder and characterFolder:FindFirstChild("WallCombo")
    if not wallCombo or not RemoteCache.AbilitiesRemote or not RemoteCache.CombatRemote then return end

    local selection = KillAuraConfig.TargetSelection
    local localPosition = localRoot.Position
    local maximumDistanceSquared = KillAuraConfig.KillAuraDistance ^ 2
    local now = os.clock()
    if KillAuraConfig.CachedSelection ~= selection
        or KillAuraConfig.CachedCharacter ~= character
        or now - KillAuraConfig.LastTargetRefresh >= KillAuraConfig.TargetRefreshInterval then
        refreshKillAuraTargets(character, localPosition, maximumDistanceSquared, selection)
    end

    local hitCharacters = KillAuraConfig.HitBuffer
    table.clear(hitCharacters)
    local cachedTargets = KillAuraConfig.CachedTargets
    for index = 1, #cachedTargets do
        local cachedTarget = cachedTargets[index]
        local targetData = cachedTarget.Data
        local valid, health = isValidKillAuraTarget(
            cachedTarget.Player,
            targetData,
            character,
            localPosition,
            maximumDistanceSquared
        )

        if valid then
            local _, maximumHealth = getKillAuraHealth(targetData.Humanoid)
            local repetitions = getKillAuraRepetitions(characterName, health, maximumHealth)
            for _ = 1, repetitions do
                hitCharacters[#hitCharacters + 1] = targetData.Character
            end
        end
    end

    if #hitCharacters == 0 then return end
    CallWithIdentity(5, function()
        RemoteCache.AbilitiesRemote:FireServer(wallCombo, 69)
        RemoteCache.CombatRemote:FireServer(wallCombo, "", 4, 69, {
            BestHitCharacter = nil,
            HitCharacters = hitCharacters,
            Ignore = {},
            Actions = {},
        })
    end)
end

local function startKillAuraAttack()
    if KillAuraConfig.AttackLoop then return end
    KillAuraConfig.LastTargetRefresh = 0
    KillAuraConfig.AttackLoop = task.spawn(function()
        while KillAuraConfig.KillAuraEnabled do
            pcall(executeKillAuraAttack)
            task.wait(KillAuraConfig.KillAuraInterval)
        end
        KillAuraConfig.AttackLoop = nil
    end)
end

local function stopKillAuraAttack()
    if KillAuraConfig.AttackLoop then
        task.cancel(KillAuraConfig.AttackLoop)
        KillAuraConfig.AttackLoop = nil
    end
    KillAuraConfig.LastTargetRefresh = 0
    KillAuraConfig.CachedSelection = nil
    KillAuraConfig.CachedCharacter = nil
    table.clear(KillAuraConfig.CachedTargets)
    table.clear(KillAuraConfig.HitBuffer)
end


local state = {
    enabled = false,
    method = "Override",
    sizeX = 40,
    sizeY = 40,
    sizeZ = 40,
    legitify = false,
    hitboxVisualizer = false,
    enhancerEnabled = false,
    enhancerMultiplier = 0,
    core = nil,
    originalHitBox = nil,
    hitboxWrapper = nil,
    originalHitProcess = nil,
    hitProcessWrapper = nil,
    originalHitProjectile = nil,
    hitProjectileWrapper = nil,
    antiCounterEnabled = false,
    countering = {},
    counterConnections = {},
    counterHooksInstalled = false,
    visualCleanup = nil,
    initialized = false,
    initializing = false,
    shutdown = false,
}

local function doDash()
    if state.legitify then
        return
    end

    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local root = localData and localData.Root
    local remoteLibrary = RemoteCache.RemoteLibrary
    if root and remoteLibrary and type(remoteLibrary.Send) == "function" then
        pcall(remoteLibrary.Send, "Dash", root.CFrame, "L", 1)
    end
end

local function getCombatModule()
    if not state.core or type(state.core.Get) ~= "function" then
        return nil
    end

    local ok, combat = pcall(state.core.Get, "Combat", "Hit")
    if not ok or type(combat) ~= "table" then
        return nil
    end
    return combat
end

local function getHitModule()
    local ok, hit = RunWithIdentity(5, function()
        return require(LocalPlayer.PlayerScripts.Combat.Hit)
    end)
    if not ok or type(hit) ~= "table" then
        return nil
    end
    return hit
end

local function filterExcluded(bestTarget, validTargets)
    local excludedCharacter = getgenv().isExcludedCharacter
    local function shouldExclude(character)
        if state.antiCounterEnabled then
            local player = Players:GetPlayerFromCharacter(character)
            if player and state.countering[player] then
                return true
            end
        end
        return excludedCharacter and excludedCharacter(character) or false
    end

    if bestTarget and shouldExclude(bestTarget) then
        bestTarget = nil
    end

    if validTargets and type(validTargets) == "table" then
        for i = #validTargets, 1, -1 do
            if shouldExclude(validTargets[i]) then
                table.remove(validTargets, i)
            end
        end
    end

    return bestTarget, validTargets
end

local function getNewSize(originalArg)
    if state.method == "Add" then
        local originalSize = (originalArg and originalArg.Size) or Vector3.new(0, 0, 0)
        return Vector3.new(
            originalSize.X + state.sizeX,
            originalSize.Y + state.sizeY,
            originalSize.Z + state.sizeZ
        )
    end

    return Vector3.new(
        state.sizeX,
        state.sizeY,
        state.sizeZ
    )
end

local function visualizeHitbox(args, size)
    if not state.hitboxVisualizer then
        return
    end

    local hitData = args[3]
    local hitboxCFrame = hitData.CFrame or hitData.cf or hitData.Frame
    if not hitboxCFrame and typeof(args[2]) == "CFrame" then
        hitboxCFrame = args[2]
    elseif not hitboxCFrame and typeof(args[2]) == "Instance" and args[2]:IsA("BasePart") then
        hitboxCFrame = args[2].CFrame
    end

    if not hitboxCFrame then
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        hitboxCFrame = root and root.CFrame or CFrame.new()
    end

    local visual = Instance.new("Part")
    visual.Name = "HitboxVisualizer"
    visual.Anchored = true
    visual.CanCollide = false
    visual.CanQuery = false
    visual.CanTouch = false
    visual.Material = Enum.Material.ForceField
    visual.Color = Color3.fromRGB(255, 0, 0)
    visual.Transparency = 0.7
    visual.Size = size
    visual.CFrame = hitboxCFrame
    visual.CastShadow = false
    visual.Parent = workspace
    Debris:AddItem(visual, 0.08)
end

local function initializeCombatHooks()
    if state.shutdown or state.initialized or state.initializing then return end
    state.initializing = true

    local CoreModule = ReplicatedStorage:WaitForChild("Core", 10)
    if not CoreModule then
        state.initializing = false
        return
    end

    local coreModule = RemoteCache.Core
    for _ = 1, 30 do
        if state.shutdown then
            state.initializing = false
            return
        end
        if coreModule and type(coreModule.Get) == "function" then break end
        local success, result = pcall(function()
            return require(CoreModule)
        end)

        if success and result and type(result.Get) == "function" then
            coreModule = result
            break
        end

        task.wait(0.25)
    end

    if not coreModule then
        state.initializing = false
        return
    end
    state.core = coreModule
    RemoteCache.Core = coreModule
    if not RemoteCache.RemoteLibrary then
        local success, remoteLibrary = pcall(coreModule.Library, "Remote")
        if success and type(remoteLibrary) == "table" then
            RemoteCache.RemoteLibrary = remoteLibrary
        end
    end

    local combat
    for _ = 1, 30 do
        if state.shutdown then
            state.initializing = false
            return
        end
        local success, result = pcall(function()
            return coreModule.Get("Combat", "Hit")
        end)

        if success and result and type(result.Box) == "function" then
            combat = result
            break
        end

        task.wait(0.25)
    end

    if not combat then
        state.initializing = false
        return
    end

    state.originalHitBox = state.originalHitBox or combat.Box

    state.hitboxWrapper = function(...)
        local args = { ... }
        if not state.enabled then
            local bestTarget, validTargets = state.originalHitBox(...)
            return filterExcluded(bestTarget, validTargets)
        end

        if not args[3] or type(args[3]) ~= "table" then
            return state.originalHitBox(...)
        end

        local newSize = getNewSize(args[3])
        visualizeHitbox(args, newSize)
        if state.legitify then
            local modifiedArg3 = {}
            for key, value in pairs(args[3]) do
                modifiedArg3[key] = value
            end
            modifiedArg3.Size = newSize
            local bestTarget, validTargets = state.originalHitBox(args[1], args[2], modifiedArg3)
            return filterExcluded(bestTarget, validTargets)
        else
            local bestTarget, validTargets = state.originalHitBox(args[1], args[2], { Size = newSize })
            return filterExcluded(bestTarget, validTargets)
        end
    end
    if state.enabled or state.antiCounterEnabled then
        combat.Box = state.hitboxWrapper
    end

    local hit = getHitModule()
    if hit and type(hit.Process) == "function" then
        state.originalHitProcess = state.originalHitProcess or hit.Process
        state.hitProcessWrapper = function(...)
            if not state.enhancerEnabled then
                return state.originalHitProcess(...)
            end

            local bestTarget, validTargets, blockedTargets = state.originalHitProcess(...)
            bestTarget, validTargets = filterExcluded(bestTarget, validTargets)

            if not validTargets or #validTargets == 0 then
                return bestTarget, validTargets, blockedTargets
            end

            doDash()

            CallWithIdentity(5, function()
                local charValue = SharedRuntime:GetLocalCharacterName()
                local charactersFolder = RemoteCache.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
                local characterData = charValue and charactersFolder and charactersFolder:FindFirstChild(charValue)
                local abilityRemote = RemoteCache.AbilitiesRemote
                local actionRemote = RemoteCache.CombatRemote
                if not characterData or not abilityRemote or not actionRemote then
                    return
                end

                if state.enhancerMultiplier == 0 then
                    abilityRemote:FireServer(nil, 69)
                    actionRemote:FireServer(nil, "", 4, 69, {
                        BestHitCharacter = nil,
                        HitCharacters = validTargets,
                        Ignore = {},
                        Actions = {},
                    })
                    return
                end

                local wallCombo = characterData:FindFirstChild("WallCombo")
                if wallCombo then
                    for _ = 1, state.enhancerMultiplier do
                        abilityRemote:FireServer(wallCombo, 69)
                        actionRemote:FireServer(wallCombo, "", 4, 69, {
                            BestHitCharacter = nil,
                            HitCharacters = validTargets,
                            Ignore = {},
                            Actions = {},
                        })
                    end
                end
            end)

            return bestTarget, validTargets, blockedTargets
        end
        if state.enhancerEnabled then
            hit.Process = state.hitProcessWrapper
        end

        if type(hit.Projectile) == "function" then
            state.originalHitProjectile = state.originalHitProjectile or hit.Projectile
            state.hitProjectileWrapper = function(...)
                local targets, result2, result3, result4 = state.originalHitProjectile(...)
                if state.antiCounterEnabled and type(targets) == "table" then
                    for index = #targets, 1, -1 do
                        local player = Players:GetPlayerFromCharacter(targets[index])
                        if player and state.countering[player] then
                            table.remove(targets, index)
                        end
                    end
                end
                return targets, result2, result3, result4
            end
            if state.antiCounterEnabled then
                hit.Projectile = state.hitProjectileWrapper
            end
        end
    end
    state.initialized = state.hitboxWrapper ~= nil and state.hitProcessWrapper ~= nil
    state.initializing = false
end

state.restore = function()
    state.shutdown = true
    state.enabled = false
    state.enhancerEnabled = false
    state.antiCounterEnabled = false
    local currentCombat = getCombatModule()
    if currentCombat and state.originalHitBox then
        currentCombat.Box = state.originalHitBox
    end

    local currentHit = getHitModule()
    if currentHit and state.originalHitProcess then
        currentHit.Process = state.originalHitProcess
    end
    if currentHit and state.originalHitProjectile
        and currentHit.Projectile == state.hitProjectileWrapper then
        currentHit.Projectile = state.originalHitProjectile
    end
    for _, connection in ipairs(state.counterConnections) do
        pcall(connection.Disconnect, connection)
    end
    table.clear(state.counterConnections)
    table.clear(state.countering)
    state.initialized = false
    state.initializing = false
end

local function setDamageMultiplierEnabled(enabled)
    state.enhancerEnabled = enabled
    local hit = getHitModule()
    if enabled then
        if hit and state.hitProcessWrapper then
            hit.Process = state.hitProcessWrapper
        else
            task.spawn(initializeCombatHooks)
        end
    elseif hit and state.originalHitProcess and hit.Process == state.hitProcessWrapper then
        hit.Process = state.originalHitProcess
    end
end



-- ========== RAGE TAB ==========

Groups.RageCombat:AddToggle("GrabSpinToggle", {
    Text = "抓取旋转",
    Default = false,
    Callback = function(Value)
        GrabSpin.Enabled = Value
        if Value then
            startGrabSpin()
        else
            stopGrabSpin()
        end
    end,
})

Groups.RageCombat:AddSlider("GrabSpinSpeed", {
    Text = "抓取旋转速度",
    Default = 1440,
    Min = 180,
    Max = 3600,
    Rounding = 0,
    Suffix = "°/s",
    Callback = function(Value)
        GrabSpin.Speed = Value
    end,
})

Library:OnUnload(function()
    GrabSpin.Enabled = false
    stopGrabSpin()
end)

local KillAuraToggle = Groups.RageKillAura:AddToggle("KillAuraToggle", {
    Text = "杀戮光环",
    Default = false,
    Callback = function(Value)
        KillAuraConfig.KillAuraEnabled = Value
        if Value then
            KillAuraConfig.KillAuraRangeEnabled = true
            startKillAuraRange()
            startKillAuraAttack()
        else
            KillAuraConfig.KillAuraRangeEnabled = false
            stopKillAuraRange()
            stopKillAuraAttack()
        end
    end
})

Groups.RageKillAura:AddDropdown("KillAuraTargetSelection", {
    Text = "目标选择",
    Values = { "Closest", "最低的", "全范围", "近距残血" },
    Multi = false,
    Default = 1,
    Callback = function(Value)
        KillAuraConfig.TargetSelection = Value
    end,
})

Groups.RageKillAura:AddSlider("KillAuraRange", {
    Text = "范围",
    Default = 67.5,
    Min = 1,
    Max = 67.5,
    Rounding = 1,
    Suffix = " studs",
    Callback = function(Value)
        KillAuraConfig.KillAuraDistance = Value
        updateKillAuraRangeVisual(true)
    end,
})

Groups.RageKillAura:AddToggle("KillAuraRangeVisualToggle", {
    Text = "显示范围",
    Tooltip = "Displays the 杀戮光环 range around your character.",
    Default = false,
    Callback = function(Value)
        if Value then
            startKillAuraRangeVisual()
        else
            stopKillAuraRangeVisual()
        end
    end,
})

Groups.RageKillAura:AddToggle("IgnoreFriendsToggle", {
    Text = "忽略好友",
    Default = false,
    Callback = function(Value)
        KillAuraConfig.IgnoreFriends = Value
    end
})

Groups.RageKillAura:AddToggle("IgnoreTeammatesToggle", {
    Text = "忽略排位队友 (2v2)",
    Default = true,
    Callback = function(Value)
        KillAuraConfig.IgnoreTeammates = Value == true
    end,
})

Groups.RageKillAura:AddToggle("IgnoreDeadPlayerToggle", {
    Text = "忽略已死亡玩家",
    Default = true,
    Callback = function(Value)
        KillAuraConfig.IgnoreDeadPlayers = Value
    end,
})

Groups.RageKillAura:AddToggle("BypassStateChecksToggle", {
    Text = "无视保护状态 (无敌/过场/抓取)",
    Default = false,
    Callback = function(Value)
        KillAuraConfig.BypassStateChecks = Value
    end,
})

Groups.RageKillAura:AddToggle("PauseWhenControlledToggle", {
    Text = "受控/倒地时暂停发包",
    Default = true,
    Callback = function(Value)
        KillAuraConfig.PauseWhenControlled = Value
    end,
})

Groups.RageKillAura:AddToggle("SkipBlockingToggle", {
    Text = "跳过正在格挡的目标",
    Default = false,
    Callback = function(Value)
        KillAuraConfig.SkipBlocking = Value
    end,
})

do
    local runtime = {
        Enabled = false,
        Thread = nil,
        Delay = 0.01,
        Range = 67.5,
        RangeSquared = 67.5 ^ 2,
        TargetScanInterval = 0.1,
        NextTargetScan = 0,
        CurrentTarget = nil,
        CurrentTargetData = nil,
        CurrentTargetPlayer = nil,
        CurrentTargets = {},
        CachedSelection = nil,
        CachedCharacterName = nil,
        CachedAbility = nil,
        CachedAbilityName = nil,
        CharacterValue = nil,
        CancelRemote = nil,
        EmptyPayloadTable = {},
        DefaultHitInfo = { IsFacing = true, IsInFront = true, Blocked = false },
        HitboxCFrames3 = { nil, nil, nil },
        HitCharacters3 = { nil, nil, nil },
        HitboxCFrames5 = { nil, nil, nil, nil, nil },
        HitCharacters5 = { nil, nil, nil, nil, nil },
    }

    function runtime:IsTargetValid(player, targetData)
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local root = localData and localData.Root
        local character = localData and localData.Character
        local target = targetData and targetData.Character
        local targetRoot = targetData and targetData.Root
        local humanoid = targetData and targetData.Humanoid
        if not character or not root or not target or not target.Parent
            or not targetRoot or not targetRoot.Parent or not humanoid then
            return false
        end

        if KillAuraConfig.V2BlacklistOnly
            and not (player and KillAuraConfig.V2Blacklist and KillAuraConfig.V2Blacklist[player.Name]) then
            return false
        end

        return isValidKillAuraTarget(
            player,
            targetData,
            character,
            root.Position,
            self.RangeSquared
        )
    end

    function runtime:FindTargets()
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local character = localData and localData.Character
        local root = localData and localData.Root
        local humanoid = localData and localData.Humanoid
        local targets = self.CurrentTargets
        table.clear(targets)
        if not character or not root or not humanoid or humanoid.Health <= 0 then
            return targets
        end

        local selection = KillAuraConfig.TargetSelection
        local bestTarget
        local bestMetric = math.huge
        local rootPosition = root.Position
        for index = 1, #SharedRuntime.PlayerOrder do
            local player = SharedRuntime.PlayerOrder[index]
            local blacklistAllowed = not KillAuraConfig.V2BlacklistOnly
                or (player and KillAuraConfig.V2Blacklist and KillAuraConfig.V2Blacklist[player.Name])
            local targetData = (blacklistAllowed and player ~= LocalPlayer) and SharedRuntime:GetCharacterData(player) or nil
            local valid, health = isValidKillAuraTarget(
                player,
                targetData,
                character,
                rootPosition,
                self.RangeSquared
            )
            if valid then
                local entry = {
                    Target = targetData.Character,
                    Data = targetData,
                    Player = player,
                }
                if selection == "全范围" then
                    targets[#targets + 1] = entry
                else
                    local offset = targetData.Root.Position - rootPosition
                    local distanceSquared = offset:Dot(offset)
                    local metric
                    if selection == "最低的" then
                        metric = health
                    elseif selection == "近距残血" then
                        local _, maxHealth = getKillAuraHealth(targetData.Humanoid)
                        local ratio = maxHealth > 0 and math.clamp(health / maxHealth, 0.05, 1) or 1
                        metric = distanceSquared * (ratio <= 0.3 and ratio * 0.5 or ratio)
                    else
                        metric = distanceSquared
                    end
                    if metric < bestMetric then
                        bestMetric = metric
                        bestTarget = entry
                    end
                end
            end
        end
        if bestTarget then
            targets[1] = bestTarget
        end
        self.CachedSelection = selection
        return targets
    end

    function runtime:GetTargets()
        local now = os.clock()
        local targets = self.CurrentTargets
        if now < self.NextTargetScan and self.CachedSelection == KillAuraConfig.TargetSelection then
            local valid = #targets > 0
            for index = 1, #targets do
                local entry = targets[index]
                if not self:IsTargetValid(entry.Player, entry.Data) then
                    valid = false
                    break
                end
            end
            if valid then
                return targets
            end
        end

        targets = self:FindTargets()
        self.NextTargetScan = now + self.TargetScanInterval
        return targets
    end

    function runtime:GetAbility(characterName)
        if self.CachedCharacterName == characterName
            and self.CachedAbility
            and self.CachedAbility.Parent then
            return self.CachedAbility, self.CachedAbilityName
        end

        local characters = RemoteCache.CharactersFolder
            or ReplicatedStorage:FindFirstChild("Characters")
        local characterFolder = characters and characters:FindFirstChild(characterName)
        if not characterFolder then return nil end

        local abilities = characterFolder:FindFirstChild("Abilities")
        local ability = characterFolder:FindFirstChild("SlamDown")
            or characterFolder:FindFirstChild("Melee")
            or abilities and abilities:FindFirstChild("SlamDown")
            or characterFolder:FindFirstChild("WallCombo")
        if not ability then return nil end

        self.CachedCharacterName = characterName
        self.CachedAbility = ability
        self.CachedAbilityName = "Characters:" .. characterName .. ":SlamDown"
        return ability, self.CachedAbilityName
    end

    function runtime:CreateAction(target, targetCFrame, targetPosition, finishing, actionKey)
        return {
            [actionKey] = {
                [target.Name] = {
                    StartCFrameStr = tostring(targetCFrame),
                    Local = true,
                    Collision = false,
                    Animation = finishing and "Ragdoll" or "SlamDown",
                    Preset = finishing and "PoundHeavy" or "Pound",
                    Velocity = finishing
                        and Vector3.new(999999, 999999, 999999)
                        or Vector3.new(1901, -25000, 291),
                    FromPosition = targetPosition,
                    Seed = math.random(1, 1000000000),
                    Damage = finishing and 999 or 5,
                    Heal = finishing and 15 or nil,
                    Instakill = finishing or nil,
                    Duration = finishing and 0.01 or 2,
                    Rocks = finishing and "PoundHeavy" or nil,
                    ImpulseVelocity = finishing
                        and Vector3.new(999999, -999999, 999999)
                        or Vector3.new(1901, -25000, 291),
                    RotImpulseVelocity = finishing
                        and Vector3.new(999999, 999999, 999999)
                        or Vector3.new(5868, -6649, -7414),
                    VelocityStr = finishing
                        and "999999,999999,999999"
                        or "1.900635,0.010867,0.291061",
                    RotVelocityStr = finishing and "999999,999999,999999" or "0,0,0",
                },
            },
        }
    end

    function runtime:Attack(target, targetData)
        local characterValue = self.CharacterValue
        if not characterValue or not characterValue.Parent then
            local data = LocalPlayer:FindFirstChild("Data")
            characterValue = data and data:FindFirstChild("Character")
            self.CharacterValue = characterValue
        end
        local characterName = characterValue and characterValue.Value
        local targetRoot = targetData and targetData.Root
            or target and target:FindFirstChild("HumanoidRootPart")
        local ability, abilityName
        if characterName then
            ability, abilityName = self:GetAbility(characterName)
        end
        if not targetRoot or not ability then return end

        local abilityRemote = RemoteCache.AbilitiesRemote
        local actionRemote = RemoteCache.CombatRemote
        local cancelRemote = self.CancelRemote
        if not cancelRemote or not cancelRemote.Parent then
            local remotes = RemoteCache.RemotesFolder
            local abilitiesRemote = remotes and remotes:FindFirstChild("Abilities")
            cancelRemote = abilitiesRemote and abilitiesRemote:FindFirstChild("AbilityCanceled")
            self.CancelRemote = cancelRemote
        end
        if not abilityRemote or not cancelRemote or not actionRemote then return end

        local targetCFrame = targetRoot.CFrame
        local targetPosition = targetRoot.Position
        local randomId = math.random(100000, 999999)
        local actionKey = "Action" .. tostring(math.random(1000, 9999))
        local serverTime = tick()
        local hitboxCFrames3 = self.HitboxCFrames3
        local hitCharacters3 = self.HitCharacters3
        for i = 1, 3 do
            hitboxCFrames3[i] = targetCFrame
            hitCharacters3[i] = target
        end

        local hitboxCFrames5 = self.HitboxCFrames5
        local hitCharacters5 = self.HitCharacters5
        for i = 1, 5 do
            hitboxCFrames5[i] = targetCFrame
            hitCharacters5[i] = target
        end

        local normalAction = self:CreateAction(target, targetCFrame, targetPosition, false, actionKey)
        local finishingAction = self:CreateAction(target, targetCFrame, targetPosition, true, actionKey)
        local emptyTable = self.EmptyPayloadTable
        local hitInfo = self.DefaultHitInfo

        CallWithIdentity(5, function()
            abilityRemote:FireServer(
                ability,
                randomId,
                nil,
                target,
                targetPosition + Vector3.new(0, 2.5, 0)
            )

            for eventNumber = 1, 3 do
                local finishing = eventNumber == 3
                actionRemote:FireServer(
                    ability,
                    abilityName,
                    eventNumber,
                    randomId,
                    {
                        HitboxCFrames = hitboxCFrames3,
                        BestHitCharacter = target,
                        HitCharacters = hitCharacters3,
                        Ignore = emptyTable,
                        DeathInfo = emptyTable,
                        Actions = finishing and finishingAction or normalAction,
                        BlockedCharacters = emptyTable,
                        HitInfo = hitInfo,
                        ServerTime = serverTime,
                        FromCFrame = targetCFrame,
                    },
                    "Action" .. tostring(140 + eventNumber)
                )
            end

            actionRemote:FireServer(
                ability,
                abilityName,
                7,
                999999999,
                {
                    HitboxCFrames = hitboxCFrames5,
                    BestHitCharacter = target,
                    HitCharacters = hitCharacters5,
                    Ignore = emptyTable,
                    DeathInfo = emptyTable,
                    Actions = finishingAction,
                    BlockedCharacters = emptyTable,
                    HitInfo = hitInfo,
                    ServerTime = serverTime,
                    FromCFrame = targetCFrame,
                    RockCFrame = targetCFrame,
                },
                "Action147"
            )

            cancelRemote:FireServer(ability)
        end)
    end

    function runtime:Start()
        if self.Thread then return end
        self.Enabled = true
        self.NextTargetScan = 0
        self.Thread = task.spawn(function()
            while runtime.Enabled do
                local started = os.clock()
                pcall(function()
                    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
                    local localChar = localData and localData.Character
                    if KillAuraConfig.PauseWhenControlled and localChar and (
                        localChar:GetAttribute("Ragdoll") ~= nil
                        or localChar:GetAttribute("Grabbed") ~= nil
                        or localChar:GetAttribute("Cutscene") ~= nil
                    ) then
                        return
                    end
                    local targets = runtime:GetTargets()
                    for index = 1, #targets do
                        local entry = targets[index]
                        if runtime:IsTargetValid(entry.Player, entry.Data) then
                            runtime:Attack(entry.Target, entry.Data)
                        end
                    end
                end)
                task.wait(math.max(runtime.Delay - (os.clock() - started), 0.005))
            end
            runtime.Thread = nil
        end)
    end

    function runtime:Stop()
        self.Enabled = false
        if self.Thread then
            task.cancel(self.Thread)
            self.Thread = nil
        end
        self.NextTargetScan = 0
        self.CurrentTarget = nil
        self.CurrentTargetData = nil
        self.CurrentTargetPlayer = nil
        table.clear(self.CurrentTargets)
        self.CachedSelection = nil
    end

    KillAuraConfig.V2Attack = function(target, targetData)
        return runtime:Attack(target, targetData)
    end

    Groups.RageKillAura:AddToggle("KillAuraV2Toggle", {
        Text = "杀戮光环 V2",
        Default = false,
        Callback = function(value)
            KillAuraConfig.KillAuraV2Enabled = value
            updateKillAuraRangeVisual(true)
            if value then
                runtime:Start()
            else
                runtime:Stop()
            end
        end,
    })

    Groups.RageKillAura:AddSlider("KillAuraV2Range", {
        Text = "杀戮光环 V2 范围",
        Default = 67.5,
        Min = 1,
        Max = 8000,
        Rounding = 1,
        Suffix = " studs",
        Callback = function(value)
            runtime.Range = value
            runtime.RangeSquared = value * value
            KillAuraConfig.KillAuraV2Distance = value
            runtime.NextTargetScan = 0
            updateKillAuraRangeVisual(true)
        end,
    })

    Groups.RageKillAura:AddSlider("KillAuraV2Delay", {
        Text = "杀戮光环 V2 间隔(ms)",
        Default = 30,
        Min = 10,
        Max = 200,
        Rounding = 0,
        Suffix = " ms",
        Callback = function(value)
            runtime.Delay = math.max((tonumber(value) or 30) / 1000, 0.01)
        end,
    })

    local function getV2BlacklistPlayers()
        local list = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                list[#list + 1] = player.Name
            end
        end
        table.sort(list)
        if #list == 0 then
            list[1] = "No players"
        end
        return list
    end

    Groups.RageKillAura:AddToggle("KillAuraV2BlacklistToggle", {
        Text = "V2 仅攻击黑名单",
        Default = false,
        Callback = function(value)
            KillAuraConfig.V2BlacklistOnly = value == true
            runtime.NextTargetScan = 0
            runtime.CurrentTarget = nil
            runtime.CurrentTargetData = nil
            runtime.CurrentTargetPlayer = nil
            table.clear(runtime.CurrentTargets)
        end,
    })

    local KillAuraV2BlacklistDropdown = Groups.RageKillAura:AddDropdown("KillAuraV2BlacklistDropdown", {
        Text = "V2 黑名单目标",
        Values = getV2BlacklistPlayers(),
        Multi = true,
        Default = {},
        Searchable = true,
        Callback = function(value)
            KillAuraConfig.V2Blacklist = {}
            if type(value) == "table" then
                for name, selected in pairs(value) do
                    if selected and name ~= "No players" then
                        KillAuraConfig.V2Blacklist[name] = true
                    end
                end
            end
            runtime.NextTargetScan = 0
            runtime.CurrentTarget = nil
            runtime.CurrentTargetData = nil
            runtime.CurrentTargetPlayer = nil
            table.clear(runtime.CurrentTargets)
        end,
    })

    local function refreshV2BlacklistDropdown()
        if not KillAuraV2BlacklistDropdown then return end
        local list = getV2BlacklistPlayers()
        KillAuraV2BlacklistDropdown:SetValues(list)
        KillAuraV2BlacklistDropdown:SetValue(KillAuraConfig.V2Blacklist)
    end

    Library:GiveSignal(Players.PlayerAdded:Connect(function()
        task.defer(refreshV2BlacklistDropdown)
    end))

    Library:GiveSignal(Players.PlayerRemoving:Connect(function()
        task.defer(refreshV2BlacklistDropdown)
    end))

    Library:OnUnload(function()
        runtime:Stop()
    end)
end


Groups.RageDamage:AddToggle("KillAuraOnHitToggle", {
    Text = "伤害倍率",
    Default = false,
    Callback = function(Value)
        setDamageMultiplierEnabled(Value)
    end
})

Groups.RageDamage:AddSlider("Input", {
    Text = "倍率",
    Default = 0,
    Min = 0,
    Max = 30,
    Rounding = 0,
    Callback = function(Value)
        state.enhancerMultiplier = Value
    end,
})

do
    local GodModeState = {
        Method1Enabled = false,
        Method2Enabled = false,
        V3Enabled = false,
        V3AntiLock = true,
        V3LastDash = 0,
        Interval = 0.2,
        CharacterValue = nil,
        CachedCharacterName = nil,
        CachedWallCombo = nil,
        CachedAbilityString = nil,
        CachedUltimateBum = nil,
        RespawnConn = nil,
    }

    local EmptyTable = {}
    local SharedHitboxCFrames = { nil }
    local SharedHitInfo = {
        Blocked = false,
        IsFacing = true,
        IsInFront = true,
    }
    local SharedHitCharacters = { nil }
    local SharedIgnoreList = { nil }
    local SharedPayload = {
        HitboxCFrames = SharedHitboxCFrames,
        BestHitCharacter = nil,
        HitCharacters = SharedHitCharacters,
        Ignore = {},
        DeathInfo = EmptyTable,
        Actions = {},
        HitInfo = SharedHitInfo,
        BlockedCharacters = EmptyTable,
        ServerTime = 0,
        FromCFrame = nil,
    }

    local function getGodModeWallCombo()
        local characterValue = GodModeState.CharacterValue
        if not characterValue or not characterValue.Parent then
            local data = LocalPlayer:FindFirstChild("Data")
            characterValue = data and data:FindFirstChild("Character")
            GodModeState.CharacterValue = characterValue
        end

        local characterName = characterValue and characterValue.Value
        if not characterName or characterName == "" then
            return nil, nil, nil
        end

        if GodModeState.CachedCharacterName == characterName
            and GodModeState.CachedWallCombo
            and GodModeState.CachedWallCombo.Parent then
            return characterName, GodModeState.CachedWallCombo, GodModeState.CachedAbilityString
        end

        local charactersFolder = RemoteCache.CharactersFolder
            or ReplicatedStorage:FindFirstChild("Characters")
        local characterFolder = charactersFolder and charactersFolder:FindFirstChild(characterName)
        local wallCombo = characterFolder and characterFolder:FindFirstChild("WallCombo")
        if not wallCombo then
            return nil, nil, nil
        end

        GodModeState.CachedCharacterName = characterName
        GodModeState.CachedWallCombo = wallCombo
        GodModeState.CachedAbilityString = "Characters:" .. characterName .. ":WallCombo"
        return characterName, wallCombo, GodModeState.CachedAbilityString
    end

    local function getUltimateBum()
        local cached = GodModeState.CachedUltimateBum
        if cached and cached.Parent then
            return cached
        end

        local characters = workspace:FindFirstChild("Characters")
        local npcs = characters and characters:FindFirstChild("NPCs")
        if npcs then
            local target = npcs:FindFirstChild("The Ultimate Bum")
                or npcs:FindFirstChild("Attacking Bum")
            if not target then
                for _, child in ipairs(npcs:GetChildren()) do
                    if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
                        target = child
                        break
                    end
                end
            end
            if target and target:IsA("Model") then
                GodModeState.CachedUltimateBum = target
                return target
            end
        end

        GodModeState.CachedUltimateBum = nil
        return nil
    end

    local function applyGodModeToCharacter(targetCharacter)
        if not targetCharacter or not targetCharacter.Parent then
            return false
        end

        local abilityRemote = RemoteCache.AbilitiesRemote
        local combatRemote = RemoteCache.CombatRemote
        if not abilityRemote or not combatRemote then
            return false
        end

        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        if not localData or not localData.Character
            or not localData.Root
            or SharedRuntime:GetCharacterHealth(localData) <= 0 then
            return false
        end

        local _, wallCombo, abilityString = getGodModeWallCombo()
        if not wallCombo then
            return false
        end

        local actionNumber = "Action" .. tostring(math.random(1000, 9999))
        local randomId = math.random(100000, 999999)

        SharedHitCharacters[1] = targetCharacter
        SharedIgnoreList[1] = targetCharacter
        SharedPayload.BestHitCharacter = targetCharacter
        SharedPayload.ServerTime = tick()

        table.clear(SharedPayload.Ignore)
        SharedPayload.Ignore[actionNumber] = SharedIgnoreList

        table.clear(SharedPayload.Actions)
        SharedPayload.Actions[actionNumber] = EmptyTable

        local success = RunWithIdentity(5, function()
            abilityRemote:FireServer(wallCombo, randomId)
            combatRemote:FireServer(
                wallCombo,
                abilityString,
                1,
                randomId,
                SharedPayload,
                actionNumber
            )
        end)
        return success == true
    end

    local function getGodMode1Target()
        return getUltimateBum() or LocalPlayer.Character
    end

    local function setGodModeMethod1(enabled)
        GodModeState.Method1Enabled = enabled == true
        if GodModeState.Method1Enabled then
            applyGodModeToCharacter(getGodMode1Target())
            SharedRuntime:AddJob("GodModeMethod1", "Heartbeat", GodModeState.Interval, function()
                if not GodModeState.Method1Enabled then return end
                pcall(applyGodModeToCharacter, getGodMode1Target())
            end)
        else
            SharedRuntime:RemoveJob("GodModeMethod1", "Heartbeat")
        end
    end

    local function setGodModeMethod2(enabled)
        GodModeState.Method2Enabled = enabled == true
        if GodModeState.Method2Enabled then
            applyGodModeToCharacter(LocalPlayer.Character)
            SharedRuntime:AddJob("GodModeMethod2", "Heartbeat", GodModeState.Interval, function()
                if not GodModeState.Method2Enabled then return end
                pcall(applyGodModeToCharacter, LocalPlayer.Character)
            end)
        else
            SharedRuntime:RemoveJob("GodModeMethod2", "Heartbeat")
        end
    end

    local function runGodModeV3Step()
        if not GodModeState.V3Enabled then return end
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local char = localData and localData.Character
        local root = localData and localData.Root
        local hum = localData and localData.Humanoid
        if not char or not root or not hum then return end

        -- 1. Zero-interval WallCombo state sync (Self + NPC if available)
        pcall(applyGodModeToCharacter, char)
        local bum = getUltimateBum()
        if bum then
            pcall(applyGodModeToCharacter, bum)
        end

        -- 2. Anti-Void & Anti-Knockback velocity clamp
        local voidFloor = workspace.FallenPartsDestroyHeight + 25
        local vel = root.AssemblyLinearVelocity
        if root.Position.Y < voidFloor or vel.Magnitude > 220 then
            local safeCF = SharedRuntime.LastSafeCFrame or CFrame.new(root.Position.X, 50, root.Position.Z)
            root.CFrame = safeCF + Vector3.new(0, 3, 0)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        elseif root.Position.Y > voidFloor + 5 and hum.FloorMaterial ~= Enum.Material.Air then
            SharedRuntime.LastSafeCFrame = root.CFrame
        end

        -- 3. Anti-Grab / Ragdoll / External Force Guard
        local isGrabbed = char:GetAttribute("Grabbed") ~= nil
            or char:GetAttribute("Victim") ~= nil
            or char:GetAttribute("Ragdoll") ~= nil
        if isGrabbed then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            for _, inst in ipairs(root:GetChildren()) do
                if inst:IsA("LinearVelocity") or inst:IsA("BodyVelocity")
                    or inst:IsA("AlignPosition") or inst:IsA("BodyPosition") then
                    pcall(inst.Destroy, inst)
                end
            end
            local now = os.clock()
            local remoteLib = RemoteCache.RemoteLibrary
            if remoteLib and type(remoteLib.Send) == "function" and (now - GodModeState.V3LastDash >= 0.15) then
                GodModeState.V3LastDash = now
                pcall(remoteLib.Send, "Dash", root.CFrame, "L", 1)
            end
        end
    end

    local function setGodModeV3(enabled)
        GodModeState.V3Enabled = enabled == true
        if GodModeState.V3Enabled then
            if GodModeState.V3AntiLock and type(SharedRuntime.SetInvisible) == "function" then
                pcall(SharedRuntime.SetInvisible, true)
            end
            pcall(runGodModeV3Step)
            SharedRuntime:AddJob("GodModeV3", "Heartbeat", 0, function()
                pcall(runGodModeV3Step)
            end)
        else
            SharedRuntime:RemoveJob("GodModeV3", "Heartbeat")
            local invisToggle = Library.Toggles and Library.Toggles.InvisibilityToggle
            if type(SharedRuntime.SetInvisible) == "function" and not (invisToggle and invisToggle.Value == true) then
                pcall(SharedRuntime.SetInvisible, false)
            end
        end
    end

    GodModeState.RespawnConn = LocalPlayer.CharacterAdded:Connect(function()
        GodModeState.CachedCharacterName = nil
        GodModeState.CachedWallCombo = nil
        if GodModeState.Method1Enabled or GodModeState.Method2Enabled or GodModeState.V3Enabled then
            task.delay(0.2, function()
                if GodModeState.Method1Enabled then
                    pcall(applyGodModeToCharacter, getGodMode1Target())
                end
                if GodModeState.Method2Enabled then
                    pcall(applyGodModeToCharacter, LocalPlayer.Character)
                end
                if GodModeState.V3Enabled then
                    pcall(runGodModeV3Step)
                end
            end)
        end
    end)

    Groups.RageGodMode:AddToggle("GodModeToggle", {
        Text = "上帝模式 1 (NPC同步)",
        Default = false,
        Callback = setGodModeMethod1,
    })

    Groups.RageGodMode:AddToggle("AutoTargetToggle", {
        Text = "上帝模式 2 (自身同步)",
        Default = false,
        Callback = setGodModeMethod2,
    })

    Groups.RageGodMode:AddToggle("GodModeV3Toggle", {
        Text = "上帝模式 V3 (0间隔全防护)",
        Default = false,
        Callback = setGodModeV3,
    })

    Groups.RageGodMode:AddToggle("GodModeV3AntiLockToggle", {
        Text = "V3 联动防锁定 (坐标下沉)",
        Default = true,
        Callback = function(Value)
            GodModeState.V3AntiLock = Value == true
            if GodModeState.V3Enabled and type(SharedRuntime.SetInvisible) == "function" then
                local invisToggle = Library.Toggles and Library.Toggles.InvisibilityToggle
                if GodModeState.V3AntiLock then
                    pcall(SharedRuntime.SetInvisible, true)
                elseif not (invisToggle and invisToggle.Value == true) then
                    pcall(SharedRuntime.SetInvisible, false)
                end
            end
        end,
    })

    Groups.RageGodMode:AddSlider("GodModeInterval", {
        Text = "上帝模式刷新间隔(ms)",
        Default = 200,
        Min = 50,
        Max = 1000,
        Rounding = 0,
        Suffix = " ms",
        Callback = function(Value)
            GodModeState.Interval = math.max((tonumber(Value) or 200) / 1000, 0.05)
            if GodModeState.Method1Enabled then
                setGodModeMethod1(true)
            end
            if GodModeState.Method2Enabled then
                setGodModeMethod2(true)
            end
        end,
    })

    Library:OnUnload(function()
        setGodModeMethod1(false)
        setGodModeMethod2(false)
        setGodModeV3(false)
        if GodModeState.RespawnConn then
            GodModeState.RespawnConn:Disconnect()
            GodModeState.RespawnConn = nil
        end
        GodModeState.CachedWallCombo = nil
        GodModeState.CachedUltimateBum = nil
    end)
end

do
    local multipliers = Folders.Multipliers

    local VoidKillState = {
        Enabled = false,
        Installed = false,
        OriginalProcess = nil,
        RestoreGeneration = 0,
        NormalPower = 100,
    }

    local function installTargetOnlyVoidKill()
        if VoidKillState.Installed then return true end
        if type(hookfunction) ~= "function" then return false end

        local combat = LocalPlayer:FindFirstChild("PlayerScripts")
        combat = combat and combat:FindFirstChild("Combat")
        local ragdollModule = combat and combat:FindFirstChild("Ragdoll")
        if not ragdollModule or not ragdollModule:IsA("ModuleScript") then
            return false
        end

        local success, ragdoll = RunWithIdentity(8, function()
            return require(ragdollModule)
        end)
        if not success or type(ragdoll) ~= "table"
            or type(ragdoll.Process) ~= "function" then
            return false
        end

        local originalProcess
        local protectedReplacement = function(victim, ragdollData, attacker, ...)
            local localCharacter = LocalPlayer.Character
            local shouldAmplify = VoidKillState.Enabled
                and localCharacter ~= nil
                and attacker == localCharacter
                and victim ~= localCharacter

            if not shouldAmplify then
                return originalProcess(victim, ragdollData, attacker, ...)
            end

            local ragdollPower = (multipliers and multipliers:FindFirstChild("RagdollPower"))
            if not ragdollPower then
                return originalProcess(victim, ragdollData, attacker, ...)
            end

            local previousValue = ragdollPower.Value
            if previousValue < 1e12 then
                VoidKillState.NormalPower = previousValue
            end
            VoidKillState.RestoreGeneration += 1
            local generation = VoidKillState.RestoreGeneration
            ragdollPower.Value = 1e14

            task.defer(function()
                if VoidKillState.RestoreGeneration == generation
                    and ragdollPower.Parent then
                    ragdollPower.Value = VoidKillState.NormalPower
                end
            end)

            return originalProcess(victim, ragdollData, attacker, ...)
        end
        local replacement = function(victim, ragdollData, attacker, ...)
            return protectedReplacement(victim, ragdollData, attacker, ...)
        end
        if type(newcclosure) == "function" then
            replacement = newcclosure(replacement)
        end

        local hooked, previous = pcall(hookfunction, ragdoll.Process, replacement)
        if not hooked or type(previous) ~= "function" then return false end
        originalProcess = previous
        VoidKillState.OriginalProcess = previous
        VoidKillState.Installed = true
        return true
    end

    Groups.RageCombat:AddToggle("VoidKillToggle", {
        Text = "虚空杀",
        Default = false,
        Callback = function(value)
            VoidKillState.Enabled = value == true
            local ragdollPower = (multipliers and multipliers:FindFirstChild("RagdollPower"))
            if ragdollPower and ragdollPower.Value >= 1e12 then
                ragdollPower.Value = VoidKillState.NormalPower
            elseif ragdollPower then
                VoidKillState.NormalPower = ragdollPower.Value
            end
            if VoidKillState.Enabled and not installTargetOnlyVoidKill() then
                VoidKillState.Enabled = false
                Library:Notify("Void Kill unavailable: Ragdoll.Process could not be hooked.", 4)
            end
        end,
    })

    Library:OnUnload(function()
        VoidKillState.Enabled = false
        VoidKillState.RestoreGeneration += 1
        local ragdollPower = (multipliers and multipliers:FindFirstChild("RagdollPower"))
        if ragdollPower and ragdollPower.Value >= 1e12 then
            ragdollPower.Value = VoidKillState.NormalPower
        end
    end)

    local combatFolder = ReplicatedStorage
        :WaitForChild("Remotes")
        :WaitForChild("Combat")
    local blockRemote = combatFolder:IsA("RemoteEvent")
        and combatFolder
        or combatFolder:FindFirstChild("Block")

    local BlockState = {
        SimpleEnabled = false,
        SimpleThread = nil,
        LastSent = nil,
        LastSendTime = 0,
    }

    local function sendCoordinatedBlock(wanted, force)
        if not blockRemote or not blockRemote:IsA("RemoteEvent") then
            return
        end
        local desired = BlockState.SimpleEnabled or wanted == true
        local now = os.clock()
        if force or desired ~= BlockState.LastSent
            or (desired and now - BlockState.LastSendTime >= 0.1) then
            pcall(function()
                blockRemote:FireServer(desired)
            end)
            BlockState.LastSent = desired
            BlockState.LastSendTime = now
        end
    end
    Groups.RageCombat:AddToggle("AutoBlockToggle", {
        Text = "自动屏蔽",
        Default = false,
        Callback = function(Value)
            BlockState.SimpleEnabled = Value
            RemoteCache.RageAutoBlockEnabled = Value
            if Value and not BlockState.SimpleThread then
                BlockState.SimpleThread = task.spawn(function()
                    while BlockState.SimpleEnabled do
                        sendCoordinatedBlock(true, true)
                        task.wait(0.1)
                    end
                    BlockState.SimpleThread = nil
                end)
            end
            sendCoordinatedBlock(false, true)
        end,
    })

    local CounterAnimations = {
        ["rbxassetid://15853335966"] = true,
        ["rbxassetid://17561546657"] = true,
    }
    local CustomCounterAnimations = {}

    local function parseCustomCounterIds(raw)
        table.clear(CustomCounterAnimations)
        for token in string.gmatch(tostring(raw or ""), "[^,%s]+") do
            local normalized = token:match("^rbxassetid://") and token or ("rbxassetid://" .. token)
            CustomCounterAnimations[normalized] = true
        end
    end

    local function hookCounterCharacter(character, player)
        local humanoid = character:FindFirstChildOfClass("Humanoid")
            or character:WaitForChild("Humanoid", 5)
        if not humanoid then return end

        local connection = humanoid.AnimationPlayed:Connect(function(track)
            if not state.antiCounterEnabled then return end
            local animationId = track.Animation and track.Animation.AnimationId
            if animationId and (CounterAnimations[animationId] or CustomCounterAnimations[animationId]) then
                state.countering[player] = true
                local stoppedConnection
                stoppedConnection = track.Stopped:Connect(function()
                    state.countering[player] = nil
                    if stoppedConnection then stoppedConnection:Disconnect() end
                end)
            end
        end)
        state.counterConnections[#state.counterConnections + 1] = connection
    end

    local function installCounterTracking()
        if state.counterHooksInstalled then return end
        state.counterHooksInstalled = true

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                if player.Character then
                    hookCounterCharacter(player.Character, player)
                end
                state.counterConnections[#state.counterConnections + 1] = player.CharacterAdded:Connect(function(character)
                    hookCounterCharacter(character, player)
                end)
            end
        end

        state.counterConnections[#state.counterConnections + 1] = Players.PlayerAdded:Connect(function(player)
            state.counterConnections[#state.counterConnections + 1] = player.CharacterAdded:Connect(function(character)
                hookCounterCharacter(character, player)
            end)
        end)
    end

    Groups.RageCombat:AddInput("CustomCounterIdsInput", {
        Text = "自定义反击动画ID (逗号分隔)",
        Default = "",
        Placeholder = "例如: 15853335966,17561546657",
        Callback = function(Value)
            parseCustomCounterIds(Value)
        end,
    })

    Groups.RageCombat:AddToggle("AntiCounterToggle", {
        Text = "防伪",
        Default = false,
        Callback = function(Value)
            state.antiCounterEnabled = Value
            if Value then
                installCounterTracking()
                local combat = getCombatModule()
                if combat and state.hitboxWrapper then
                    combat.Box = state.hitboxWrapper
                else
                    task.spawn(initializeCombatHooks)
                end
                local hit = getHitModule()
                if hit and state.hitProjectileWrapper then
                    hit.Projectile = state.hitProjectileWrapper
                end
            else
                table.clear(state.countering)
                if not state.enabled then
                    local combat = getCombatModule()
                    if combat and state.originalHitBox and combat.Box == state.hitboxWrapper then
                        combat.Box = state.originalHitBox
                    end
                end
                local hit = getHitModule()
                if hit and state.originalHitProjectile
                    and hit.Projectile == state.hitProjectileWrapper then
                    hit.Projectile = state.originalHitProjectile
                end
            end
        end,
    })

    Library:OnUnload(function()
        BlockState.SimpleEnabled = false
        RemoteCache.RageAutoBlockEnabled = false
        if BlockState.SimpleThread then
            pcall(task.cancel, BlockState.SimpleThread)
            BlockState.SimpleThread = nil
        end
        sendCoordinatedBlock(false, true)
    end)
end

do
    local BringAllConfig = {
        Enabled = false,
        PullInterval = 5.0,
        AbilityRepeatCount = 1,
        DamageMultiplier = 3,
        Generation = 0,
        PullLoopThread = nil,
        AbilityLoopThread = nil,
        ActiveTasks = {},
        TargetMode = "All",
        SelectedPlayers = {},
    }

    local bringAllDependencies = {}
    bringAllDependencies.Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    bringAllDependencies.AbilitiesRemotes = bringAllDependencies.Remotes and bringAllDependencies.Remotes:FindFirstChild("Abilities")
    bringAllDependencies.CombatRemotes = bringAllDependencies.Remotes and bringAllDependencies.Remotes:FindFirstChild("Combat")
    bringAllDependencies.AbilityRemote = bringAllDependencies.AbilitiesRemotes
        and bringAllDependencies.AbilitiesRemotes:FindFirstChild("Ability")
    bringAllDependencies.AbilityCanceledRemote = bringAllDependencies.AbilitiesRemotes
        and bringAllDependencies.AbilitiesRemotes:FindFirstChild("AbilityCanceled")
    bringAllDependencies.ActionRemote = bringAllDependencies.CombatRemotes
        and bringAllDependencies.CombatRemotes:FindFirstChild("Action")
    bringAllDependencies.GonAbilities = ReplicatedStorage:FindFirstChild("Characters")
    bringAllDependencies.GonAbilities = bringAllDependencies.GonAbilities and bringAllDependencies.GonAbilities:FindFirstChild("Gon")
    bringAllDependencies.GonAbilities = bringAllDependencies.GonAbilities and bringAllDependencies.GonAbilities:FindFirstChild("Abilities")
    bringAllDependencies.RemoteLibrary = RemoteCache.RemoteLibrary

    local function getLocalRootPart()
        return LocalPlayer.Character
            and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    end

    local function getBringTargets()
        local targets = table.create(math.max(#SharedRuntime.PlayerOrder - 1, 0))
        SharedRuntime:ForEachAliveTarget(function(player, data)
            if isRankedTeammate(player) then return end
            if BringAllConfig.TargetMode == "All"
                or BringAllConfig.SelectedPlayers[player.Name] == true then
                targets[#targets + 1] = data.Character
            end
        end)
        return targets
    end

    local function getBringPlayerNames()
        local names = {}
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                names[#names + 1] = player.Name
            end
        end
        table.sort(names, function(first, second)
            return first:lower() < second:lower()
        end)
        if #names == 0 then
            names[1] = "No players"
        end
        return names
    end

    local function sendBringDash()
        local rootPart = getLocalRootPart()
        if rootPart then
            pcall(function()
                if not bringAllDependencies.RemoteLibrary then
                    local core = RemoteCache.Core or require(ReplicatedStorage:WaitForChild("Core"))
                    bringAllDependencies.RemoteLibrary = core.Library("Remote")
                    RemoteCache.RemoteLibrary = bringAllDependencies.RemoteLibrary
                end
                bringAllDependencies.RemoteLibrary.Send("Dash", rootPart.CFrame, "L", 1)
            end)
        end
    end

    local function sendBringAbility(abilityNumber, targets, generation)
        if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end
        local character = LocalPlayer.Character
        if not character then return end
        local rootPart = getLocalRootPart()
        if not rootPart then return end
        targets = targets or getBringTargets()
        if #targets == 0 then return end

        local ability = bringAllDependencies.GonAbilities and bringAllDependencies.GonAbilities:FindFirstChild(abilityNumber)
        if not ability
            or not bringAllDependencies.AbilityRemote
            or not bringAllDependencies.ActionRemote
            or not bringAllDependencies.AbilityCanceledRemote then
            return
        end

        for _, targetCharacter in ipairs(targets) do
            if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end
            local targetRootPart = targetCharacter:FindFirstChild("HumanoidRootPart")
            if targetRootPart then
                local hitboxCFrame = targetRootPart.CFrame * CFrame.new(
                    math.random(-300, 300),
                    math.random(-30, 30),
                    math.random(-300, 300)
                )

                local actionId = math.random(100000, 9999999)
                local actionNumber = "Action" .. math.random(1000, 9999)
                local damageMultiplier = math.max(
                    math.floor(tonumber(BringAllConfig.DamageMultiplier) or 1),
                    1
                )
                local repeatedHitCharacters = table.create(damageMultiplier, targetCharacter)

                pcall(function()
                    if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end
                    bringAllDependencies.AbilityRemote:FireServer(ability, actionId)
                    bringAllDependencies.ActionRemote:FireServer(
                        ability,
                        "Gon:Abilities:" .. abilityNumber,
                        1,
                        actionId,
                        {
                            HitboxCFrames = { hitboxCFrame },
                            BestHitCharacter = targetCharacter,
                            HitCharacters = repeatedHitCharacters,
                            Ignore = { [actionNumber] = { targetCharacter } },
                            DeathInfo = {},
                            Actions = { [actionNumber] = {} },
                            HitInfo = { Blocked = false, IsFacing = true, IsInFront = true },
                            BlockedCharacters = {},
                            ServerTime = tick(),
                            FromCFrame = hitboxCFrame,
                        },
                        actionNumber
                    )

                    task.wait(0.1)
                    if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end
                    pcall(function()
                        bringAllDependencies.AbilityCanceledRemote:FireServer(ability)
                    end)
                end)
            end
        end
    end

    local function startBringAllTask(generation, callback)
        if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end

        local activeTask
        activeTask = coroutine.create(function()
            if BringAllConfig.Enabled and generation == BringAllConfig.Generation then
                pcall(callback)
            end
            BringAllConfig.ActiveTasks[activeTask] = nil
        end)
        BringAllConfig.ActiveTasks[activeTask] = true
        task.spawn(activeTask)
    end

    local function pullBringTargets(generation)
        if not BringAllConfig.Enabled or generation ~= BringAllConfig.Generation then return end
        local character = LocalPlayer.Character
        if not character then return end

        local targets = getBringTargets()
        if #targets == 0 then return end

        startBringAllTask(generation, function()
            sendBringAbility("1", targets, generation)
            task.wait(0.05)
            sendBringAbility("1", targets, generation)
        end)
    end

    local function stopBringAll()
        BringAllConfig.Enabled = false
        BringAllConfig.Generation = BringAllConfig.Generation + 1

        if BringAllConfig.PullLoopThread then
            pcall(task.cancel, BringAllConfig.PullLoopThread)
            BringAllConfig.PullLoopThread = nil
        end
        if BringAllConfig.AbilityLoopThread then
            pcall(task.cancel, BringAllConfig.AbilityLoopThread)
            BringAllConfig.AbilityLoopThread = nil
        end

        for activeTask in pairs(BringAllConfig.ActiveTasks) do
            pcall(task.cancel, activeTask)
        end
        table.clear(BringAllConfig.ActiveTasks)
    end

    local function startBringAll(targetMode)
        if BringAllConfig.Enabled then return end
        BringAllConfig.TargetMode = targetMode or "All"
        BringAllConfig.Enabled = true
        BringAllConfig.Generation = BringAllConfig.Generation + 1
        local generation = BringAllConfig.Generation

        BringAllConfig.PullLoopThread = task.spawn(function()
            while BringAllConfig.Enabled and generation == BringAllConfig.Generation do
                pullBringTargets(generation)
                task.wait(BringAllConfig.PullInterval)
            end
        end)

        BringAllConfig.AbilityLoopThread = task.spawn(function()
            while BringAllConfig.Enabled and generation == BringAllConfig.Generation do
                local targets = getBringTargets()
                for _ = 1, BringAllConfig.AbilityRepeatCount do
                    startBringAllTask(generation, function()
                        sendBringAbility("1", targets, generation)
                    end)
                    startBringAllTask(generation, function()
                        sendBringAbility("1", targets, generation)
                    end)
                end
                if BringAllConfig.Enabled and generation == BringAllConfig.Generation then
                    sendBringDash()
                end
                task.wait(0.5)
            end
        end)
    end

    local BringAllToggle
    local BringSelectedToggle

    local BringPlayersDropdown = Groups.RageCombat:AddDropdown("BringSelectedPlayers", {
        Text = "带来玩家",
        Values = getBringPlayerNames(),
        Multi = true,
        Default = {},
        Searchable = true,
        Callback = function(value)
            BringAllConfig.SelectedPlayers = {}
            if type(value) == "table" then
                for playerName, selected in pairs(value) do
                    if selected and playerName ~= "No players" then
                        BringAllConfig.SelectedPlayers[playerName] = true
                    end
                end
            end
        end,
    })

    BringAllToggle = Groups.RageCombat:AddToggle("BringAllToggle", {
        Text = "带来全部玩家",
        Default = false,
        Callback = function(value)
            if value then
                if BringSelectedToggle and BringSelectedToggle.Value then
                    BringSelectedToggle:SetValue(false)
                end
                startBringAll("All")
            elseif BringAllConfig.TargetMode == "All" then
                stopBringAll()
            end
        end,
    })

    BringSelectedToggle = Groups.RageCombat:AddToggle("BringSelectedToggle", {
        Text = "带来选择玩家",
        Default = false,
        Callback = function(value)
            if value then
                if BringAllToggle and BringAllToggle.Value then
                    BringAllToggle:SetValue(false)
                end
                startBringAll("Selected")
            elseif BringAllConfig.TargetMode == "Selected" then
                stopBringAll()
            end
        end,
    })

    Library:GiveSignal(Players.PlayerAdded:Connect(function()
        task.wait(0.5)
        BringPlayersDropdown:SetValues(getBringPlayerNames())
        BringPlayersDropdown:SetValue(BringAllConfig.SelectedPlayers)
    end))

    Library:GiveSignal(Players.PlayerRemoving:Connect(function(player)
        BringAllConfig.SelectedPlayers[player.Name] = nil
        task.defer(function()
            BringPlayersDropdown:SetValues(getBringPlayerNames())
            BringPlayersDropdown:SetValue(BringAllConfig.SelectedPlayers)
        end)
    end))

    Library:OnUnload(function()
        stopBringAll()
    end)
end



local LagServerConfig = {
    LagServer = false
}

local LagServerToggle = Groups.RageLagServer:AddToggle("LagServerToggle", {
    Text = "卡服 V1",
    Tooltip = "If you keep this enabled for too long, your ping might increase",
    Default = false,
    Callback = function(Value)
        LagServerConfig.LagServer = Value
        if LagServerConfig.LagServer then
            task.spawn(function()
                local charactersFolder = RemoteCache.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
                local gonFolder = charactersFolder and charactersFolder:FindFirstChild("Gon")
                local wallCombo = gonFolder and gonFolder:FindFirstChild("WallCombo")
                local abilityRemote = RemoteCache.AbilitiesRemote
                local combatRemote = RemoteCache.CombatRemote
                if not wallCombo or not abilityRemote or not combatRemote then
                    LagServerConfig.LagServer = false
                    return
                end

                local npcNames = { "Attacking Bum", "The Ultimate Bum" }
                local empty = {}
                local hitCharacters = { nil }
                local hitInfo = { IsFacing = true, IsInFront = true }
                local fromCFrame = CFrame.new(534.693, 5.532, 79.486)
                local abilityPos = Vector3.new(527.693, 4.532, 79.978)
                local combatPayload = {
                    HitboxCFrames = empty,
                    BestHitCharacter = nil,
                    HitCharacters = hitCharacters,
                    Ignore = empty,
                    DeathInfo = empty,
                    Actions = empty,
                    HitInfo = hitInfo,
                    BlockedCharacters = empty,
                    FromCFrame = fromCFrame,
                }

                while LagServerConfig.LagServer do
                    local wsCharacters = workspace:FindFirstChild("Characters")
                    local npcs = wsCharacters and wsCharacters:FindFirstChild("NPCs")
                    if npcs then
                        for _, npcName in ipairs(npcNames) do
                            local targetNPC = npcs:FindFirstChild(npcName)
                            if targetNPC then
                                hitCharacters[1] = targetNPC
                                combatPayload.BestHitCharacter = targetNPC
                                pcall(abilityRemote.FireServer, abilityRemote, wallCombo, 33036, nil, targetNPC, abilityPos)
                                pcall(combatRemote.FireServer, combatRemote, wallCombo, "Characters:Gon:WallCombo", 1, 33036, combatPayload, "Action651", 0)
                            end
                        end
                    end

                    task.wait()
                end
            end)
        end
    end 
})

local ServerLagV3Controller
do
    local ServerLagV3State = {
        Enabled = false,
        Thread = nil,
        SavedCFrame = nil,
        Generation = 0,
    }

    local function getServerLagV3Root()
        local character = LocalPlayer.Character
        return character and character:FindFirstChild("HumanoidRootPart")
    end

    local function moveServerLagV3Root(targetCFrame)
        local root = getServerLagV3Root()
        if not root then return nil end
        local moved = pcall(function()
            root.CollisionGroup = "None"
            root.CFrame = targetCFrame
        end)
        return moved and root or nil
    end

    local function stopServerLagV3()
        ServerLagV3State.Enabled = false
        ServerLagV3State.Generation = ServerLagV3State.Generation + 1
        if ServerLagV3State.Thread then
            pcall(task.cancel, ServerLagV3State.Thread)
            ServerLagV3State.Thread = nil
        end
        local generation = ServerLagV3State.Generation
        local savedCFrame = ServerLagV3State.SavedCFrame
        ServerLagV3State.SavedCFrame = nil

        task.spawn(function()
            local root = getServerLagV3Root()
            if root then
                root.CFrame = CFrame.new(0, -120, 0)
                root.CollisionGroup = "None"
            end
            task.wait(0.2)
            if ServerLagV3State.Enabled or ServerLagV3State.Generation ~= generation then return end

            root = getServerLagV3Root()
            if not root then return end
            if savedCFrame then
                root.CFrame = savedCFrame
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
            root.CollisionGroup = "Characters"
        end)
    end

    local function startServerLagV3()
        if ServerLagV3State.Enabled then return end
        ServerLagV3State.Enabled = true
        ServerLagV3State.Generation = ServerLagV3State.Generation + 1
        local generation = ServerLagV3State.Generation

        ServerLagV3State.Thread = task.spawn(function()
            local remotes = ReplicatedStorage:WaitForChild("Remotes")
            local characterRemotes = remotes:WaitForChild("Character")
            local dashRemote = characterRemotes:WaitForChild("Dash")
            local dashArguments = {
                [1] = CFrame.new(0, 0, 0),
                [2] = "R",
                [3] = nil,
                [5] = nil,
            }

            while ServerLagV3State.Enabled
                and ServerLagV3State.Generation == generation do
                local currentRoot = getServerLagV3Root()
                if currentRoot then
                    if not ServerLagV3State.SavedCFrame then
                        ServerLagV3State.SavedCFrame = currentRoot.CFrame
                    end
                    currentRoot.CollisionGroup = "None"
                    pcall(function()
                        dashRemote:FireServer(table.unpack(dashArguments))
                    end)
                    task.wait()
                    if not ServerLagV3State.Enabled
                        or ServerLagV3State.Generation ~= generation then
                        break
                    end
                    moveServerLagV3Root(CFrame.new(870, 4.6, 460))
                    task.wait()
                    if not ServerLagV3State.Enabled
                        or ServerLagV3State.Generation ~= generation then
                        break
                    end
                    moveServerLagV3Root(CFrame.new(9e9, 4.6, 9e9))
                else
                    task.wait()
                end
            end
            if ServerLagV3State.Generation == generation then
                ServerLagV3State.Thread = nil
            end
        end)
    end

    ServerLagV3Controller = {
        Start = startServerLagV3,
        Stop = stopServerLagV3,
    }
end

local FakeLagController
do
    local environment = getgenv and getgenv() or _G
    local fakeLagState = environment.__FakeLagRuntime
    if type(fakeLagState) ~= "table" then
        fakeLagState = {}
        environment.__FakeLagRuntime = fakeLagState
    end

    if fakeLagState.Installed and fakeLagState.HookVersion ~= 2
        and type(hookfunction) == "function"
        and type(fakeLagState.HookTarget) == "function"
        and type(fakeLagState.OriginalSend) == "function" then
        pcall(hookfunction, fakeLagState.HookTarget, fakeLagState.OriginalSend)
        fakeLagState.Installed = false
        fakeLagState.OriginalSend = nil
        fakeLagState.HookTarget = nil
    end

    fakeLagState.Enabled = false
    fakeLagState.Interval = tonumber(fakeLagState.Interval) or 0.2
    fakeLagState.Generation = tonumber(fakeLagState.Generation) or 0
    fakeLagState.Pending = nil
    fakeLagState.PendingCFrame = nil
    fakeLagState.ExtraUpdates = fakeLagState.ExtraUpdates or {}
    fakeLagState.GhostEnabled = false
    if fakeLagState.GhostConnection then
        pcall(fakeLagState.GhostConnection.Disconnect, fakeLagState.GhostConnection)
        fakeLagState.GhostConnection = nil
    end
    if fakeLagState.GhostModel then
        pcall(fakeLagState.GhostModel.Destroy, fakeLagState.GhostModel)
    end
    fakeLagState.GhostModel = nil
    fakeLagState.GhostSource = nil
    fakeLagState.GhostSourceRoot = nil
    fakeLagState.GhostUpdateAccumulator = 0
    fakeLagState.GhostUpdateInterval = 1 / 30
    fakeLagState.GhostLastTargetCFrame = nil
    fakeLagState.LastSentCFrame = nil
    fakeLagState.LastSentCharacter = nil
    fakeLagState.LastRealCFrame = nil
    fakeLagState.InvisibleEnabled = false
    fakeLagState.InvisibleDepth = 100
    fakeLagState.VoidDefenseEnabled = false
    fakeLagState.VoidDefenseDepth = 350
    fakeLagState.VoidDefenseJitter = true
    fakeLagState.VoidDefensePaused = false

    local function clearPending()
        fakeLagState.Pending = nil
        fakeLagState.PendingCFrame = nil
        table.clear(fakeLagState.ExtraUpdates)
    end

    local function canBufferReplication(character)
        if not character or character ~= LocalPlayer.Character or not character.Parent then
            return false
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        local health = humanoid and (humanoid:GetAttribute("Health") or humanoid.Health) or 0
        return root ~= nil and health > 0
            and character:GetAttribute("Cutscene") == nil
            and character:GetAttribute("Grabbed") == nil
            and character:GetAttribute("Victim") == nil
    end

    local function getInvisibleCFrame(realCFrame)
        if typeof(realCFrame) ~= "CFrame" then return realCFrame end
        return realCFrame + Vector3.new(0, -fakeLagState.InvisibleDepth, 0)
    end

    local function getVoidDefenseCFrame(realCFrame)
        if typeof(realCFrame) ~= "CFrame" then return realCFrame end
        local depth = math.clamp(tonumber(fakeLagState.VoidDefenseDepth) or 350, 50, 480)
        local voidFloor = (workspace.FallenPartsDestroyHeight or -500) + 25
        local targetY = math.max(realCFrame.Position.Y - depth, voidFloor)
        local offsetX, offsetZ = 0, 0
        if fakeLagState.VoidDefenseJitter then
            offsetX = (math.random() * 2 - 1) * 10
            offsetZ = (math.random() * 2 - 1) * 10
            targetY = math.max(targetY + (math.random() * 2 - 1) * 6, voidFloor)
        end
        local pos = Vector3.new(realCFrame.Position.X + offsetX, targetY, realCFrame.Position.Z + offsetZ)
        return CFrame.new(pos) * (realCFrame - realCFrame.Position)
    end

    local function isDashActive(character)
        return _G.Dash ~= nil and _G.Dash ~= false
            or character ~= nil and character:GetAttribute("Dash") ~= nil
    end

    local function buildExtraUpdates()
        if next(fakeLagState.ExtraUpdates) == nil then return nil end
        local result = {}
        for key, value in pairs(fakeLagState.ExtraUpdates) do
            result[#result + 1] = { key, value }
        end
        return result
    end

    local function flushPending()
        local pending = fakeLagState.Pending
        local original = fakeLagState.OriginalSend
        if not pending or type(original) ~= "function" then
            clearPending()
            return false
        end

        pending[2] = workspace:GetServerTimeNow()
        pending[3] = fakeLagState.PendingCFrame or pending[3]
        pending[5] = buildExtraUpdates()
        local sentCFrame = pending[3]
        local sentCharacter = pending[6]
        clearPending()
        local success, result = pcall(original, table.unpack(pending, 1, pending.n or 6))
        if success and typeof(sentCFrame) == "CFrame" then
            fakeLagState.LastSentCFrame = sentCFrame
            fakeLagState.LastSentCharacter = sentCharacter
        end
        return success, result
    end

    local function destroyServerPositionGhost()
        local ghost = fakeLagState.GhostModel
        fakeLagState.GhostModel = nil
        fakeLagState.GhostSource = nil
        fakeLagState.GhostSourceRoot = nil
        fakeLagState.GhostPivotOffset = nil
        fakeLagState.GhostMotorPairs = nil
        fakeLagState.GhostUpdateAccumulator = 0
        fakeLagState.GhostLastTargetCFrame = nil
        if ghost then
            pcall(ghost.Destroy, ghost)
        end
    end

    local function createServerPositionGhost(character)
        destroyServerPositionGhost()
        if not character or not character.Parent then return nil end

        local previousArchivable = character.Archivable
        character.Archivable = true
        local success, ghost = pcall(character.Clone, character)
        character.Archivable = previousArchivable
        if not success or not ghost then return nil end

        ghost.Name = "ServerPositionPreview"
        local availableMotors = {}
        for _, descendant in ipairs(ghost:GetDescendants()) do
            if descendant:IsA("Script") or descendant:IsA("LocalScript")
                or descendant:IsA("ModuleScript") or descendant:IsA("Tool") then
                descendant:Destroy()
            elseif descendant:IsA("Humanoid") or descendant:IsA("Animator") then
                descendant:Destroy()
            elseif descendant:IsA("BasePart") then
                descendant.Anchored = descendant.Name == "HumanoidRootPart"
                descendant.CanCollide = false
                descendant.CanTouch = false
                descendant.CanQuery = false
                descendant.Massless = true
                descendant.CastShadow = false
                descendant.Material = Enum.Material.ForceField
                descendant.Color = Color3.fromRGB(60, 190, 255)
                descendant.Transparency = math.max(descendant.Transparency, 0.55)
            elseif descendant:IsA("Motor6D") then
                local part0 = descendant.Part0 and descendant.Part0.Name or ""
                local part1 = descendant.Part1 and descendant.Part1.Name or ""
                local key = descendant.Name .. "\0" .. part0 .. "\0" .. part1
                availableMotors[key] = availableMotors[key] or {}
                availableMotors[key][#availableMotors[key] + 1] = descendant
            elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
                descendant.Transparency = math.max(descendant.Transparency, 0.55)
            elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail")
                or descendant:IsA("Beam") then
                descendant.Enabled = false
            end
        end

        local motorPairs = {}
        for _, descendant in ipairs(character:GetDescendants()) do
            if descendant:IsA("Motor6D") then
                local part0 = descendant.Part0 and descendant.Part0.Name or ""
                local part1 = descendant.Part1 and descendant.Part1.Name or ""
                local key = descendant.Name .. "\0" .. part0 .. "\0" .. part1
                local matches = availableMotors[key]
                local mirror = matches and table.remove(matches, 1)
                if mirror then
                    motorPairs[#motorPairs + 1] = { descendant, mirror }
                end
            end
        end

        local highlight = Instance.new("Highlight")
        highlight.Name = "ServerPositionHighlight"
        highlight.Adornee = ghost
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillColor = Color3.fromRGB(40, 170, 255)
        highlight.FillTransparency = 0.72
        highlight.OutlineColor = Color3.fromRGB(160, 225, 255)
        highlight.OutlineTransparency = 0.15
        highlight.Parent = ghost

        local sourceRoot = character:FindFirstChild("HumanoidRootPart")
        if not sourceRoot then
            ghost:Destroy()
            return nil
        end

        ghost.Parent = workspace
        fakeLagState.GhostModel = ghost
        fakeLagState.GhostSource = character
        fakeLagState.GhostSourceRoot = sourceRoot
        fakeLagState.GhostMotorPairs = motorPairs
        fakeLagState.GhostUpdateAccumulator = 0
        fakeLagState.GhostLastTargetCFrame = nil
        fakeLagState.GhostPivotOffset = sourceRoot
            and sourceRoot.CFrame:ToObjectSpace(character:GetPivot())
            or CFrame.identity
        return ghost
    end

    local updateServerPositionGhost = function(deltaTime)
        if not fakeLagState.GhostEnabled then return end
        local character = LocalPlayer.Character
        local root = fakeLagState.GhostSource == character
            and fakeLagState.GhostSourceRoot
            or character and character:FindFirstChild("HumanoidRootPart")
        if not character or not root then
            destroyServerPositionGhost()
            return
        end

        local ghost = fakeLagState.GhostModel
        if not ghost or not ghost.Parent or fakeLagState.GhostSource ~= character then
            ghost = createServerPositionGhost(character)
        end
        if not ghost then return end

        fakeLagState.GhostUpdateAccumulator =
            fakeLagState.GhostUpdateAccumulator + (tonumber(deltaTime) or 0)
        local updateInterval = fakeLagState.GhostUpdateInterval or (1 / 30)
        if fakeLagState.GhostUpdateAccumulator < updateInterval then
            return
        end
        fakeLagState.GhostUpdateAccumulator = 0

        local motorPairs = fakeLagState.GhostMotorPairs
        if motorPairs then
            for index = #motorPairs, 1, -1 do
                local pair = motorPairs[index]
                local sourceMotor = pair[1]
                local ghostMotor = pair[2]
                if sourceMotor.Parent and ghostMotor.Parent then
                    ghostMotor.Transform = sourceMotor.Transform
                else
                    table.remove(motorPairs, index)
                end
            end
        end

        local targetCFrame = fakeLagState.LastSentCharacter == character
            and fakeLagState.LastSentCFrame
            or root.CFrame
        if typeof(targetCFrame) == "CFrame"
            and targetCFrame ~= fakeLagState.GhostLastTargetCFrame then
            fakeLagState.GhostLastTargetCFrame = targetCFrame
            ghost:PivotTo(
                targetCFrame * (fakeLagState.GhostPivotOffset or CFrame.identity)
            )
        end
    end

    local function installFakeLagHook()
        if fakeLagState.Installed and type(fakeLagState.OriginalSend) == "function" then
            return true
        end
        if type(hookfunction) ~= "function" then return false, "hookfunction unavailable" end

        local remoteLibrary = RemoteCache.RemoteLibrary
        if not remoteLibrary then
            local core = RemoteCache.Core
            if not core then
                local success, result = RunWithIdentity(8, function()
                    return require(ReplicatedStorage:WaitForChild("Core"))
                end)
                core = success and result or nil
                if type(core) == "table" then
                    RemoteCache.Core = core
                end
            end
            if type(core) == "table" then
                local success, result = pcall(core.Library, "Remote")
                if success and type(result) == "table" then
                    remoteLibrary = result
                    RemoteCache.RemoteLibrary = result
                end
            end
        end

        local target = remoteLibrary and remoteLibrary.Send
        if type(target) ~= "function" then return false, "Remote.Send unavailable" end

        local original
        local protectedWrapper = function(remoteName, ...)
            if remoteName ~= "FullCustomReplicationUnreliable" then
                return original(remoteName, ...)
            end

            local arguments = table.pack(remoteName, ...)
            if typeof(arguments[3]) == "CFrame" then
                fakeLagState.LastRealCFrame = arguments[3]
            end
            local character = arguments[6]
            if fakeLagState.VoidDefenseEnabled and not fakeLagState.VoidDefensePaused
                and canBufferReplication(character)
                and typeof(arguments[3]) == "CFrame" then
                arguments[3] = getVoidDefenseCFrame(arguments[3])
            elseif fakeLagState.InvisibleEnabled and canBufferReplication(character)
                and typeof(arguments[3]) == "CFrame" then
                arguments[3] = getInvisibleCFrame(arguments[3])
            end

            if fakeLagState.Enabled and isDashActive(character) then
                flushPending()
                local success, result = pcall(
                    original,
                    table.unpack(arguments, 1, arguments.n)
                )
                if success and typeof(arguments[3]) == "CFrame" then
                    fakeLagState.LastSentCFrame = arguments[3]
                    fakeLagState.LastSentCharacter = character
                end
                return result
            end

            if not fakeLagState.Enabled then
                if typeof(arguments[3]) == "CFrame" then
                    fakeLagState.LastSentCFrame = arguments[3]
                    fakeLagState.LastSentCharacter = arguments[6]
                end
                return original(table.unpack(arguments, 1, arguments.n))
            end

            if not canBufferReplication(character) then
                clearPending()
                return original(table.unpack(arguments, 1, arguments.n))
            end

            fakeLagState.Pending = arguments
            if typeof(arguments[3]) == "CFrame" then
                fakeLagState.PendingCFrame = arguments[3]
            end
            local extras = arguments[5]
            if type(extras) == "table" then
                for index = 1, #extras do
                    local update = extras[index]
                    if type(update) == "table" and update[1] ~= nil then
                        fakeLagState.ExtraUpdates[update[1]] = update[2]
                    end
                end
            end
            return nil
        end
        local wrapper = function(remoteName, ...)
            return protectedWrapper(remoteName, ...)
        end

        local replacement = type(newcclosure) == "function" and newcclosure(wrapper) or wrapper
        local success, previous = pcall(hookfunction, target, replacement)
        if not success or type(previous) ~= "function" then
            return false, tostring(previous)
        end
        original = previous
        fakeLagState.OriginalSend = previous
        fakeLagState.HookTarget = target
        fakeLagState.Installed = true
        fakeLagState.HookVersion = 2
        return true
    end

    local function stopFakeLag()
        fakeLagState.Enabled = false
        fakeLagState.Generation = fakeLagState.Generation + 1
        flushPending()
    end

    local function setGhostEnabled(enabled)
        fakeLagState.GhostEnabled = enabled == true
        if not fakeLagState.GhostEnabled then
            if fakeLagState.GhostConnection then
                fakeLagState.GhostConnection:Disconnect()
                fakeLagState.GhostConnection = nil
            end
            destroyServerPositionGhost()
            return true
        end

        local installed, reason = installFakeLagHook()
        if not installed then
            fakeLagState.GhostEnabled = false
            destroyServerPositionGhost()
            Library:Notify("Server Position unavailable: " .. tostring(reason), 4)
            return false
        end
        if not fakeLagState.GhostConnection then
            fakeLagState.GhostConnection = RunService.Heartbeat:Connect(updateServerPositionGhost)
        end
        updateServerPositionGhost(fakeLagState.GhostUpdateInterval)
        return true
    end

    local function sendRealReplication()
        local original = fakeLagState.OriginalSend
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local realCFrame = fakeLagState.LastRealCFrame or (root and root.CFrame)
        if type(original) ~= "function" or not character or typeof(realCFrame) ~= "CFrame" then
            return false
        end

        clearPending()
        local success = pcall(
            original,
            "FullCustomReplicationUnreliable",
            workspace:GetServerTimeNow(),
            realCFrame,
            false,
            nil,
            character
        )
        if success then
            fakeLagState.LastSentCFrame = realCFrame
            fakeLagState.LastSentCharacter = character
        end
        return success
    end

    local function setInvisibleEnabled(enabled)
        enabled = enabled == true
        if enabled then
            local installed, reason = installFakeLagHook()
            if not installed then
                Library:Notify("Replication Invisible unavailable: " .. tostring(reason), 4)
                return false
            end
            fakeLagState.InvisibleEnabled = true
            local character = LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local realCFrame = fakeLagState.LastRealCFrame or (root and root.CFrame)
            if character and typeof(realCFrame) == "CFrame"
                and type(fakeLagState.OriginalSend) == "function" then
                local invisibleCFrame = getInvisibleCFrame(realCFrame)
                pcall(
                    fakeLagState.OriginalSend,
                    "FullCustomReplicationUnreliable",
                    workspace:GetServerTimeNow(),
                    invisibleCFrame,
                    false,
                    nil,
                    character
                )
                fakeLagState.LastSentCFrame = invisibleCFrame
                fakeLagState.LastSentCharacter = character
            end
            return true
        end

        fakeLagState.InvisibleEnabled = false
        sendRealReplication()
        return true
    end

    local function startFakeLag()
        if fakeLagState.Enabled then return true end
        local installed, reason = installFakeLagHook()
        if not installed then
            Library:Notify("Fake Lag unavailable: " .. tostring(reason), 4)
            return false
        end

        fakeLagState.Enabled = true
        fakeLagState.Generation = fakeLagState.Generation + 1
        local generation = fakeLagState.Generation
        task.spawn(function()
            while fakeLagState.Enabled and fakeLagState.Generation == generation do
                task.wait(math.max(fakeLagState.Interval, 0.05))
                if not fakeLagState.Enabled or fakeLagState.Generation ~= generation then break end
                local pending = fakeLagState.Pending
                if pending and canBufferReplication(pending[6]) then
                    flushPending()
                else
                    clearPending()
                end
            end
        end)
        return true
    end

    SharedRuntime.SetInvisible = setInvisibleEnabled

    FakeLagController = {
        Start = startFakeLag,
        Stop = stopFakeLag,
        SetInterval = function(value)
            fakeLagState.Interval = math.clamp(tonumber(value) or 0.2, 0.05, 1)
        end,
        SetGhostEnabled = setGhostEnabled,
        SetInvisibleEnabled = setInvisibleEnabled,
        DestroyGhost = function()
            fakeLagState.GhostEnabled = false
            if fakeLagState.GhostConnection then
                fakeLagState.GhostConnection:Disconnect()
                fakeLagState.GhostConnection = nil
            end
            destroyServerPositionGhost()
        end,
        DisableInvisible = function()
            fakeLagState.InvisibleEnabled = false
            sendRealReplication()
        end,
        SetVoidDefense = function(enabled, depth, jitter, paused)
            enabled = enabled == true
            if depth ~= nil then
                fakeLagState.VoidDefenseDepth = math.clamp(tonumber(depth) or 350, 50, 480)
            end
            if jitter ~= nil then
                fakeLagState.VoidDefenseJitter = jitter == true
            end
            fakeLagState.VoidDefensePaused = paused == true

            if enabled then
                local installed, reason = installFakeLagHook()
                if not installed then
                    return false, reason
                end
                local wasEnabled = fakeLagState.VoidDefenseEnabled
                fakeLagState.VoidDefenseEnabled = true
                if not wasEnabled and not fakeLagState.VoidDefensePaused then
                    local character = LocalPlayer.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local realCFrame = fakeLagState.LastRealCFrame or (root and root.CFrame)
                    if character and typeof(realCFrame) == "CFrame"
                        and type(fakeLagState.OriginalSend) == "function" then
                        local voidCF = getVoidDefenseCFrame(realCFrame)
                        pcall(
                            fakeLagState.OriginalSend,
                            "FullCustomReplicationUnreliable",
                            workspace:GetServerTimeNow(),
                            voidCF,
                            false,
                            nil,
                            character
                        )
                        fakeLagState.LastSentCFrame = voidCF
                        fakeLagState.LastSentCharacter = character
                    end
                end
                return true
            else
                local wasEnabled = fakeLagState.VoidDefenseEnabled
                fakeLagState.VoidDefenseEnabled = false
                fakeLagState.VoidDefensePaused = false
                if wasEnabled and not fakeLagState.InvisibleEnabled then
                    sendRealReplication()
                end
                return true
            end
        end,
    }
end

do
local antiLagEnvironment = getgenv and getgenv() or _G
local antiLagState = antiLagEnvironment.__ServerLagGuardState

if type(antiLagState) ~= "table" then
    antiLagState = {
        Installed = false,
        ActionHookInstalled = false,
        DashHookInstalled = false,
        ReplicationHookInstalled = false,
        Sources = setmetatable({}, {__mode = "k"}),
        DashSources = setmetatable({}, {__mode = "k"}),
        ReplicationSources = setmetatable({}, {__mode = "k"}),
        BlacklistedSources = setmetatable({}, {__mode = "k"}),
        QuarantineStrikes = setmetatable({}, {__mode = "k"}),
        ProtectedModuleCache = setmetatable({}, {__mode = "k"}),
        SuppressedPackets = {},
        SuppressedActionIds = {},
        SuppressedPacketOrder = {},
        SuppressedActionOrder = {},
    }
    antiLagEnvironment.__ServerLagGuardState = antiLagState
end

if antiLagState.Version ~= 13 then
    if antiLagState.DescendantConnection then
        pcall(antiLagState.DescendantConnection.Disconnect, antiLagState.DescendantConnection)
        antiLagState.DescendantConnection = nil
    end
    if antiLagState.CharactersDescendantConnection then
        pcall(antiLagState.CharactersDescendantConnection.Disconnect, antiLagState.CharactersDescendantConnection)
        antiLagState.CharactersDescendantConnection = nil
    end
    antiLagState.Sources = setmetatable({}, {__mode = "k"})
    antiLagState.DashSources = setmetatable({}, {__mode = "k"})
    antiLagState.ReplicationSources = setmetatable({}, {__mode = "k"})
    antiLagState.BlacklistedSources = setmetatable({}, {__mode = "k"})
    antiLagState.QuarantineStrikes = setmetatable({}, {__mode = "k"})
    antiLagState.ProtectedModuleCache = setmetatable({}, {__mode = "k"})
    antiLagState.SuppressedPackets = {}
    antiLagState.SuppressedActionIds = {}
    antiLagState.SuppressedPacketOrder = {}
    antiLagState.SuppressedActionOrder = {}
    antiLagState.SuppressedPacketHead = 1
    antiLagState.SuppressedPacketTail = 0
    antiLagState.SuppressedActionHead = 1
    antiLagState.SuppressedActionTail = 0
end

antiLagState.Version = 13
antiLagState.Enabled = false
antiLagState.StrictEnabled = false
antiLagState.SafeModeEnabled = false
antiLagState.DescendantBurstClock = 0
antiLagState.DescendantBurstCount = 0
antiLagState.MaximumDescendantsPerFrame = 120
antiLagState.MinimumAbilityInterval = 2.5
antiLagState.MinimumDashInterval = 0.75
antiLagState.DashBurstWindow = 0.5
antiLagState.DashBurstLimit = 6
antiLagState.DashQuarantineDuration = 3
antiLagState.MaximumCoordinate = 25000
antiLagState.ReplicationSpikeDistance = 800
antiLagState.ReplicationSpikeWindow = 0.15
antiLagState.PacketLifetime = 3
antiLagState.MaximumSuppressedEntries = 512
antiLagState.GenericWindowDuration = 0.75
antiLagState.GenericWindowLimit = 8
antiLagState.GenericRapidInterval = 0.06
antiLagState.GenericRapidLimit = 3
antiLagState.GenericQuarantineDuration = 2.5
antiLagState.BlacklistStrikeWindow = 15
antiLagState.BlacklistStrikeLimit = 3
antiLagState.BlacklistDuration = 30
antiLagState.FallbackWindowDuration = 0.25
antiLagState.FallbackBurstLimit = 10
antiLagState.FallbackQuarantineDuration = 1.5
antiLagState.FallbackWindowStarted = 0
antiLagState.FallbackWindowCount = 0
antiLagState.FallbackQuarantinedUntil = 0
antiLagState.AutoPanicEnabled = true
antiLagState.AutoPanicDuration = 5
antiLagState.AutoPanicUntil = 0
antiLagState.AutoPanicLastBlocked = 0
antiLagState.Sources = antiLagState.Sources or setmetatable({}, {__mode = "k"})
antiLagState.DashSources = antiLagState.DashSources or setmetatable({}, {__mode = "k"})
antiLagState.ReplicationSources = antiLagState.ReplicationSources or setmetatable({}, {__mode = "k"})
antiLagState.BlacklistedSources = antiLagState.BlacklistedSources or setmetatable({}, {__mode = "k"})
antiLagState.QuarantineStrikes = antiLagState.QuarantineStrikes or setmetatable({}, {__mode = "k"})
antiLagState.ProtectedModuleCache = antiLagState.ProtectedModuleCache or setmetatable({}, {__mode = "k"})
antiLagState.SuppressedPackets = antiLagState.SuppressedPackets or antiLagState.SuppressedIDs or {}
antiLagState.SuppressedActionIds = antiLagState.SuppressedActionIds or antiLagState.SuppressedActionIDs or {}
antiLagState.SuppressedPacketOrder = antiLagState.SuppressedPacketOrder or {}
antiLagState.SuppressedActionOrder = antiLagState.SuppressedActionOrder or {}
antiLagState.SuppressedPacketHead = antiLagState.SuppressedPacketHead or 1
antiLagState.SuppressedPacketTail = antiLagState.SuppressedPacketTail or 0
antiLagState.SuppressedActionHead = antiLagState.SuppressedActionHead or 1
antiLagState.SuppressedActionTail = antiLagState.SuppressedActionTail or 0
antiLagState.TransientFolders = {}

local strictFolderNames = {
    Effects = true,
    Rocks = true,
    Local = true,
    Physics = true,
    Simulation = true,
}

local strictEffectClasses = {
    ParticleEmitter = true,
    Trail = true,
    Beam = true,
    Smoke = true,
    Fire = true,
    Sparkles = true,
    Explosion = true,
    Sound = true,
    Highlight = true,
    PointLight = true,
    SpotLight = true,
    SurfaceLight = true,
}

local strictLightingClasses = {
    BlurEffect = true,
    ColorCorrectionEffect = true,
    BloomEffect = true,
    SunRaysEffect = true,
    DepthOfFieldEffect = true,
}

local function isEffectiveStrictMode(now)
    if antiLagState.StrictEnabled or antiLagState.SafeModeEnabled then
        return true
    end
    if antiLagState.Enabled and antiLagState.AutoPanicEnabled then
        return (now or os.clock()) < (antiLagState.AutoPanicUntil or 0)
    end
    return false
end

local function isLocalPlayerDescendant(instance)
    local localChar = LocalPlayer.Character
    return localChar ~= nil and (instance == localChar or instance:IsDescendantOf(localChar))
end

local queuedDestroyInstances = setmetatable({}, { __mode = "k" })

local function hasQueuedDestroyAncestor(instance)
    local current = instance and instance.Parent
    while current and current ~= workspace and current ~= game do
        if queuedDestroyInstances[current] then
            return true
        end
        current = current.Parent
    end
    return false
end

local function neutralizeTransientInstance(instance)
    if not instance or not instance.Parent then return end
    if isLocalPlayerDescendant(instance) then return end

    local className = instance.ClassName
    if className == "ParticleEmitter" or className == "Trail" or className == "Beam"
        or className == "Smoke" or className == "Fire" or className == "Sparkles"
        or className == "Highlight" or className == "PointLight"
        or className == "SpotLight" or className == "SurfaceLight" then
        pcall(function() instance.Enabled = false end)
    elseif className == "Sound" then
        pcall(function()
            instance.Volume = 0
            instance.Playing = false
            instance:Stop()
        end)
    elseif instance:IsA("BasePart") then
        pcall(function()
            instance.CastShadow = false
            instance.LocalTransparencyModifier = 1
        end)
    end

    if not queuedDestroyInstances[instance] and not hasQueuedDestroyAncestor(instance) then
        queuedDestroyInstances[instance] = true
        task.defer(function()
            queuedDestroyInstances[instance] = nil
            if instance and instance.Parent then
                pcall(instance.Destroy, instance)
            end
        end)
    end
end

local function isFiniteNumber(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isSourceBlacklisted(sourceCharacter, now)
    if not sourceCharacter then return false end
    local expiresAt = antiLagState.BlacklistedSources[sourceCharacter]
    if expiresAt then
        if now < expiresAt then
            return true
        end
        antiLagState.BlacklistedSources[sourceCharacter] = nil
    end
    return false
end

local function recordQuarantineStrike(sourceCharacter, now)
    if not sourceCharacter then return end
    local strike = antiLagState.QuarantineStrikes[sourceCharacter]
    if not strike or now - strike.WindowStart >= antiLagState.BlacklistStrikeWindow then
        strike = { WindowStart = now, Count = 0 }
        antiLagState.QuarantineStrikes[sourceCharacter] = strike
    end
    strike.Count = strike.Count + 1
    if strike.Count >= antiLagState.BlacklistStrikeLimit then
        antiLagState.BlacklistedSources[sourceCharacter] = now + antiLagState.BlacklistDuration
        strike.Count = 0
    end
end

local function antiLagPacketKey(owner, actionId)
    return tostring(owner or "") .. "\0" .. tostring(actionId or "")
end

local function refreshStrictFolders()
    table.clear(antiLagState.TransientFolders)

    local misc = workspace:FindFirstChild("Misc")
    if not misc then return end

    for folderName in pairs(strictFolderNames) do
        local folder = misc:FindFirstChild(folderName)
        if folder then
            antiLagState.TransientFolders[#antiLagState.TransientFolders + 1] = folder
        end
    end
    antiLagState.EffectsFolder = misc:FindFirstChild("Effects")
end

local function isStrictTransientInstance(instance)
    if not instance or not instance.Parent then return false end
    if isLocalPlayerDescendant(instance) then return false end

    for _, folder in ipairs(antiLagState.TransientFolders) do
        if folder.Parent and instance ~= folder and instance:IsDescendantOf(folder) then
            if folder.Name == "Simulation"
                and instance.Parent == folder
                and instance:IsA("Folder") then
                return false
            end
            return true
        end
    end

    return strictEffectClasses[instance.ClassName] == true
        and instance:IsDescendantOf(workspace)
end

local function clearStrictTransientFolders()
    refreshStrictFolders()
    for _, folder in ipairs(antiLagState.TransientFolders) do
        if folder.Name == "Simulation" then
            for _, bucket in ipairs(folder:GetChildren()) do
                if bucket:IsA("Folder") then
                    for _, instance in ipairs(bucket:GetChildren()) do
                        neutralizeTransientInstance(instance)
                    end
                else
                    neutralizeTransientInstance(bucket)
                end
            end
        else
            for _, instance in ipairs(folder:GetChildren()) do
                neutralizeTransientInstance(instance)
            end
        end
    end
end

local function shouldDestroyFallbackTransient(instance)
    local now = os.clock()
    if not antiLagState.Enabled or isEffectiveStrictMode(now)
        or not instance or not instance.Parent then
        return false
    end
    if #antiLagState.TransientFolders == 0 then
        refreshStrictFolders()
    end
    if not isStrictTransientInstance(instance) then
        return false
    end

    if now - antiLagState.FallbackWindowStarted >= antiLagState.FallbackWindowDuration then
        antiLagState.FallbackWindowStarted = now
        antiLagState.FallbackWindowCount = 0
    end
    antiLagState.FallbackWindowCount = antiLagState.FallbackWindowCount + 1

    if antiLagState.FallbackWindowCount >= antiLagState.FallbackBurstLimit then
        antiLagState.FallbackQuarantinedUntil = now + antiLagState.FallbackQuarantineDuration
    end
    return now < antiLagState.FallbackQuarantinedUntil
end

local function cleanAntiLagCache(now)
    for key, expiresAt in pairs(antiLagState.SuppressedPackets) do
        if expiresAt <= now then
            antiLagState.SuppressedPackets[key] = nil
        end
    end
    for actionId, expiresAt in pairs(antiLagState.SuppressedActionIds) do
        if expiresAt <= now then
            antiLagState.SuppressedActionIds[actionId] = nil
        end
    end
    for source, expiresAt in pairs(antiLagState.BlacklistedSources) do
        if expiresAt <= now then
            antiLagState.BlacklistedSources[source] = nil
        end
    end
end

local function classifyLagAbility(abilityModule)
    if typeof(abilityModule) ~= "Instance" then
        return false
    end

    local cached = antiLagState.ProtectedModuleCache[abilityModule]
    if cached ~= nil then
        return cached
    end

    local characters = antiLagState.CharactersFolder
    local isCharacterModule = abilityModule:IsA("ModuleScript")
        and characters ~= nil
        and abilityModule:IsDescendantOf(characters)
    local isWallCombo = isCharacterModule and abilityModule.Name == "WallCombo"
    local isLagServerV2 = abilityModule == antiLagState.LagServerV2Module
    local classification

    if isLagServerV2 then
        classification = "AlwaysBlock"
    elseif isWallCombo then
        classification = "KnownLagger"
    elseif isCharacterModule then
        classification = "Ability"
    else
        classification = false
    end

    antiLagState.ProtectedModuleCache[abilityModule] = classification
    return classification
end

local function storeBoundedSuppression(map, order, headField, tailField, key, expiresAt)
    if map[key] == nil then
        local tail = antiLagState[tailField] + 1
        antiLagState[tailField] = tail
        order[tail] = key
    end
    map[key] = expiresAt

    local head = antiLagState[headField]
    local tail = antiLagState[tailField]
    local maximum = antiLagState.MaximumSuppressedEntries

    while tail - head + 1 > maximum do
        local oldestKey = order[head]
        order[head] = nil
        head = head + 1
        if oldestKey ~= nil then
            map[oldestKey] = nil
        end
    end

    if head > 1024 then
        local remaining = tail - head + 1
        if remaining > 0 then
            table.move(order, head, tail, 1, order)
        end
        for index = math.max(remaining + 1, 1), tail do
            order[index] = nil
        end
        head = 1
        tail = math.max(remaining, 0)
    end

    antiLagState[headField] = head
    antiLagState[tailField] = tail
end

local function suppressLagPacket(sourceCharacter, actionId, now)
    local expiresAt = now + antiLagState.PacketLifetime
    local packetKey = antiLagPacketKey(sourceCharacter and sourceCharacter.Name or "", actionId)

    storeBoundedSuppression(
        antiLagState.SuppressedPackets,
        antiLagState.SuppressedPacketOrder,
        "SuppressedPacketHead",
        "SuppressedPacketTail",
        packetKey,
        expiresAt
    )

    if actionId ~= nil then
        storeBoundedSuppression(
            antiLagState.SuppressedActionIds,
            antiLagState.SuppressedActionOrder,
            "SuppressedActionHead",
            "SuppressedActionTail",
            tostring(actionId),
            expiresAt
        )
    end

    antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
end

local function shouldBlockLagAbility(sourceCharacter, abilityModule, actionId)
    if sourceCharacter == LocalPlayer.Character
        or (not antiLagState.Enabled and not antiLagState.StrictEnabled) then
        return false
    end

    local now = os.clock()
    if isEffectiveStrictMode(now) then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    local classification = classifyLagAbility(abilityModule)
    if not classification then
        return false
    end

    if classification == "AlwaysBlock" then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    if isSourceBlacklisted(sourceCharacter, now) then
        suppressLagPacket(sourceCharacter, actionId, now)
        return true
    end

    local sourceState = sourceCharacter and antiLagState.Sources[sourceCharacter]
    if not sourceState then
        sourceState = {
            LastAccepted = 0,
            SeenIds = {},
            WindowStarted = now,
            WindowCount = 0,
            LastModule = nil,
            LastModuleTime = 0,
            RapidCount = 0,
            QuarantinedUntil = 0,
        }
        if sourceCharacter then
            antiLagState.Sources[sourceCharacter] = sourceState
        end
    end

    local actionKey = actionId ~= nil and tostring(actionId) or nil
    local duplicate = actionKey ~= nil and (sourceState.SeenIds[actionKey] or 0) > now
    local knownLagger = classification == "KnownLagger"

    if not sourceCharacter
        or duplicate
        or now < (sourceState.QuarantinedUntil or 0) then
        suppressLagPacket(sourceCharacter, actionId, now)
        return true
    end

    if knownLagger then
        if now - sourceState.LastAccepted < antiLagState.MinimumAbilityInterval then
            recordQuarantineStrike(sourceCharacter, now)
            suppressLagPacket(sourceCharacter, actionId, now)
            return true
        end
    else
        if not Players:GetPlayerFromCharacter(sourceCharacter) then
            return false
        end

        if now - (sourceState.WindowStarted or 0) >= antiLagState.GenericWindowDuration then
            sourceState.WindowStarted = now
            sourceState.WindowCount = 0
        end
        sourceState.WindowCount = (sourceState.WindowCount or 0) + 1

        if sourceState.LastModule == abilityModule
            and now - (sourceState.LastModuleTime or 0) < antiLagState.GenericRapidInterval then
            sourceState.RapidCount = (sourceState.RapidCount or 0) + 1
        else
            sourceState.RapidCount = 1
        end
        sourceState.LastModule = abilityModule
        sourceState.LastModuleTime = now

        local exceededWindow = sourceState.WindowCount >= antiLagState.GenericWindowLimit
        local exceededRapid = sourceState.RapidCount >= antiLagState.GenericRapidLimit
        if exceededWindow or exceededRapid then
            sourceState.QuarantinedUntil = now + antiLagState.GenericQuarantineDuration
            recordQuarantineStrike(sourceCharacter, now)
            suppressLagPacket(sourceCharacter, actionId, now)
            return true
        end
    end

    sourceState.LastAccepted = now
    if actionKey then
        sourceState.SeenIds[actionKey] = now + antiLagState.PacketLifetime
    end
    if now - (antiLagState.LastCleanup or 0) >= 5 then
        antiLagState.LastCleanup = now
        cleanAntiLagCache(now)
        for seenId, expiresAt in pairs(sourceState.SeenIds) do
            if expiresAt <= now then
                sourceState.SeenIds[seenId] = nil
            end
        end
    end
    return false
end

local function shouldBlockIndexedAction(abilityModule, actionId)
    if not antiLagState.Enabled and not antiLagState.StrictEnabled then
        return false
    end
    local classification = classifyLagAbility(abilityModule)
    if isEffectiveStrictMode() and classification then
        return true
    end
    if classification == "AlwaysBlock" then
        return true
    end
    if not classification then
        return false
    end
    return (antiLagState.SuppressedActionIds[tostring(actionId)] or 0) > os.clock()
end

local function shouldBlockDash(sourceCharacter)
    if (not antiLagState.Enabled and not antiLagState.StrictEnabled)
        or not sourceCharacter
        or sourceCharacter == LocalPlayer.Character
        or not Players:GetPlayerFromCharacter(sourceCharacter) then
        return false
    end

    local now = os.clock()
    if isEffectiveStrictMode(now) or isSourceBlacklisted(sourceCharacter, now) then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    local dashState = antiLagState.DashSources[sourceCharacter]
    if type(dashState) ~= "table" then
        dashState = {
            LastAccepted = 0,
            WindowStart = now,
            Count = 0,
            QuarantinedUntil = 0,
        }
        antiLagState.DashSources[sourceCharacter] = dashState
    end

    if now < dashState.QuarantinedUntil then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    if now - dashState.WindowStart >= antiLagState.DashBurstWindow then
        dashState.WindowStart = now
        dashState.Count = 0
    end
    dashState.Count = dashState.Count + 1

    if dashState.Count >= antiLagState.DashBurstLimit then
        dashState.QuarantinedUntil = now + antiLagState.DashQuarantineDuration
        recordQuarantineStrike(sourceCharacter, now)
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    if now - dashState.LastAccepted < antiLagState.MinimumDashInterval then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    dashState.LastAccepted = now
    return false
end

local function shouldBlockReplication(sourceCharacter, replicatedCFrame)
    if (not antiLagState.Enabled and not antiLagState.StrictEnabled)
        or sourceCharacter == LocalPlayer.Character
        or not sourceCharacter
        or not Players:GetPlayerFromCharacter(sourceCharacter) then
        return false
    end

    local now = os.clock()
    if isSourceBlacklisted(sourceCharacter, now) then
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    if typeof(replicatedCFrame) ~= "CFrame" then
        return false
    end

    local components = { replicatedCFrame:GetComponents() }
    for index = 1, 12 do
        if not isFiniteNumber(components[index]) then
            recordQuarantineStrike(sourceCharacter, now)
            antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
            return true
        end
    end

    local limit = antiLagState.MaximumCoordinate
    if math.abs(components[1]) > limit
        or math.abs(components[2]) > limit
        or math.abs(components[3]) > limit then
        recordQuarantineStrike(sourceCharacter, now)
        antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
        return true
    end

    local position = replicatedCFrame.Position
    local repState = antiLagState.ReplicationSources[sourceCharacter]
    if not repState then
        antiLagState.ReplicationSources[sourceCharacter] = {
            LastPosition = position,
            LastTime = now,
            Spikes = 0,
        }
        return false
    end

    local elapsed = now - repState.LastTime
    local distance = (position - repState.LastPosition).Magnitude
    repState.LastPosition = position
    repState.LastTime = now

    if elapsed < antiLagState.ReplicationSpikeWindow
        and distance > antiLagState.ReplicationSpikeDistance then
        repState.Spikes = repState.Spikes + 1
        if repState.Spikes >= 2 then
            recordQuarantineStrike(sourceCharacter, now)
            antiLagState.BlockedCalls = (antiLagState.BlockedCalls or 0) + 1
            return true
        end
    else
        repState.Spikes = math.max(0, repState.Spikes - 1)
    end

    return false
end

local function destroySuppressedInstance(instance)
    if (not antiLagState.Enabled and not antiLagState.StrictEnabled)
        or not instance
        or not instance.Parent then
        return
    end
    if isLocalPlayerDescendant(instance) then
        return
    end

    if isEffectiveStrictMode() then
        if #antiLagState.TransientFolders == 0 then
            refreshStrictFolders()
        end
        if isStrictTransientInstance(instance) then
            neutralizeTransientInstance(instance)
            return
        end
    end

    local owner = instance:GetAttribute("Owner")
    local actionId = instance:GetAttribute("ID")
    if owner == nil or actionId == nil then
        return
    end

    if (antiLagState.SuppressedPackets[antiLagPacketKey(owner, actionId)] or 0) > os.clock() then
        neutralizeTransientInstance(instance)
    end
end

antiLagState.ShouldBlockAbility = shouldBlockLagAbility
antiLagState.ShouldBlockAction = shouldBlockIndexedAction
antiLagState.ShouldBlockDash = shouldBlockDash
antiLagState.ShouldBlockReplication = shouldBlockReplication
antiLagState.DestroySuppressedInstance = destroySuppressedInstance
antiLagState.ShouldBlock = shouldBlockLagAbility
antiLagState.ShouldBlockIndexedAction = shouldBlockIndexedAction
antiLagState.DestroyInstance = destroySuppressedInstance

local function installAntiLagServer()
    local characters = ReplicatedStorage:FindFirstChild("Characters")
    if not characters then
        return false
    end

    antiLagState.CharactersFolder = characters
    refreshStrictFolders()
    local mob = characters:FindFirstChild("Mob")
    local abilities = mob and mob:FindFirstChild("Abilities")
    antiLagState.LagServerV2Module = abilities and abilities:FindFirstChild("4")

    for _, characterFolder in ipairs(characters:GetChildren()) do
        local wallCombo = characterFolder:FindFirstChild("WallCombo")
        if wallCombo and wallCombo:IsA("ModuleScript") then
            antiLagState.ProtectedModuleCache[wallCombo] = "KnownLagger"
        end
    end
    if antiLagState.LagServerV2Module then
        antiLagState.ProtectedModuleCache[antiLagState.LagServerV2Module] = "AlwaysBlock"
    end

    local combatScripts = LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("Combat")
    if not combatScripts then
        return false
    end

    if not antiLagState.Installed and type(hookfunction) == "function" then
        local abilityScript = combatScripts:FindFirstChild("Ability")
        local ok, abilityRuntime = pcall(require, abilityScript)
        if ok and type(abilityRuntime) == "table" and type(abilityRuntime.Run) == "function" then
            local originalRun
            local protectedWrapper = function(sourceCharacter, abilityModule, actionId, ...)
                local blocker = antiLagState.ShouldBlockAbility
                if blocker and blocker(sourceCharacter, abilityModule, actionId) then
                    return nil
                end
                if type(originalRun) == "function" then
                    return originalRun(sourceCharacter, abilityModule, actionId, ...)
                end
                return nil
            end
            local wrapper = function(sourceCharacter, abilityModule, actionId, ...)
                return protectedWrapper(sourceCharacter, abilityModule, actionId, ...)
            end
            local hookOk, hookedOriginal = pcall(hookfunction, abilityRuntime.Run, newcclosure and newcclosure(wrapper) or wrapper)
            if hookOk and type(hookedOriginal) == "function" then
                originalRun = hookedOriginal
                antiLagState.OriginalRun = originalRun
                antiLagState.Installed = true
            end
        end
    end

    local getEnvironment = getsenv or (debug and debug.getsafeenv)
    if not antiLagState.ActionHookInstalled and type(hookfunction) == "function" and getEnvironment then
        pcall(function()
            local environment = getEnvironment(combatScripts:WaitForChild("Action"))
            local target = environment and environment.addToIndex
            if type(target) ~= "function" then return end
            local original
            local protectedWrapper = function(index, abilityModule, abilityPath, actionNumber, actionId, ...)
                local blocker = antiLagState.ShouldBlockAction
                if blocker and blocker(abilityModule, actionId) then return nil end
                return original(index, abilityModule, abilityPath, actionNumber, actionId, ...)
            end
            local wrapper = function(index, abilityModule, abilityPath, actionNumber, actionId, ...)
                return protectedWrapper(index, abilityModule, abilityPath, actionNumber, actionId, ...)
            end
            original = hookfunction(target, newcclosure and newcclosure(wrapper) or wrapper)
            antiLagState.OriginalAddToIndex = original
            antiLagState.ActionHookInstalled = true
        end)
    end

    if not antiLagState.DashHookInstalled and type(hookfunction) == "function" and getEnvironment then
        pcall(function()
            local environment = getEnvironment(combatScripts:WaitForChild("Dash"))
            local target = environment and environment.runAnimation
            if type(target) ~= "function" then return end
            local original
            local protectedWrapper = function(sourceCharacter, ...)
                local blocker = antiLagState.ShouldBlockDash
                if blocker and blocker(sourceCharacter) then return nil end
                return original(sourceCharacter, ...)
            end
            local wrapper = function(sourceCharacter, ...)
                return protectedWrapper(sourceCharacter, ...)
            end
            original = hookfunction(target, newcclosure and newcclosure(wrapper) or wrapper)
            antiLagState.OriginalRunAnimation = original
            antiLagState.DashHookInstalled = true
        end)
    end

    if not antiLagState.ReplicationHookInstalled and type(hookfunction) == "function" and getEnvironment then
        pcall(function()
            local characterScripts = LocalPlayer.PlayerScripts:FindFirstChild("Character")
            local scriptInstance = characterScripts and characterScripts:FindFirstChild("FullCustomReplication")
            local environment = scriptInstance and getEnvironment(scriptInstance)
            local target = environment and environment.addToIndex
            if type(target) ~= "function" then return end
            local original
            local protectedWrapper = function(sourceCharacter, timestamp, replicatedCFrame, ...)
                local blocker = antiLagState.ShouldBlockReplication
                if blocker and blocker(sourceCharacter, replicatedCFrame) then return nil end
                return original(sourceCharacter, timestamp, replicatedCFrame, ...)
            end
            local wrapper = function(sourceCharacter, timestamp, replicatedCFrame, ...)
                return protectedWrapper(sourceCharacter, timestamp, replicatedCFrame, ...)
            end
            original = hookfunction(target, newcclosure and newcclosure(wrapper) or wrapper)
            antiLagState.OriginalReplicationAddToIndex = original
            antiLagState.ReplicationHookInstalled = true
        end)
    end

    antiLagState.HasPrimaryHook = antiLagState.Installed == true
    antiLagState.MobileFallback = not antiLagState.HasPrimaryHook

    return true
end

local function handleAntiLagDescendant(instance)
    if not instance or not instance.Parent then
        return
    end
    if isLocalPlayerDescendant(instance) then
        return
    end

    local now = os.clock()
    if now - (antiLagState.DescendantBurstClock or 0) > 0.016 then
        antiLagState.DescendantBurstClock = now
        antiLagState.DescendantBurstCount = 1
    else
        antiLagState.DescendantBurstCount = (antiLagState.DescendantBurstCount or 0) + 1
    end

    if antiLagState.DescendantBurstCount > (antiLagState.MaximumDescendantsPerFrame or 120) then
        local cls = instance.ClassName
        if strictEffectClasses[cls] then
            pcall(function() instance.Enabled = false end)
        elseif instance:IsA("Sound") then
            pcall(function()
                instance.Playing = false
                instance.Volume = 0
            end)
        end
        return
    end

    if isEffectiveStrictMode() then
        if #antiLagState.TransientFolders == 0 then
            refreshStrictFolders()
        end
        if isStrictTransientInstance(instance) then
            neutralizeTransientInstance(instance)
            return
        end
    end

    if shouldDestroyFallbackTransient(instance) then
        neutralizeTransientInstance(instance)
        antiLagState.FallbackBlocked = (antiLagState.FallbackBlocked or 0) + 1
        return
    end

    local shouldInspect = antiLagState.Enabled and instance:GetAttribute("ID") ~= nil
    if shouldInspect then
        task.defer(function()
            local destroy = antiLagState.DestroySuppressedInstance
            if destroy then destroy(instance) end
        end)
    end
end

local function handleAntiLagLightingDescendant(instance)
    if not isEffectiveStrictMode() or not instance or not instance.Parent then
        return
    end
    if strictLightingClasses[instance.ClassName] then
        pcall(function() instance.Enabled = false end)
    end
end

local function isExtremePosition(pos)
    return not isFiniteNumber(pos.X)
        or not isFiniteNumber(pos.Y)
        or not isFiniteNumber(pos.Z)
        or math.abs(pos.X) > antiLagState.MaximumCoordinate
        or math.abs(pos.Y) > antiLagState.MaximumCoordinate
        or math.abs(pos.Z) > antiLagState.MaximumCoordinate
end

local function runAntiLagFreezeGuard()
    if not antiLagState.Enabled and not antiLagState.StrictEnabled and not antiLagState.SafeModeEnabled then return end
    local localChar = LocalPlayer.Character
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            if char and char ~= localChar then
                local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
                if root and root:IsA("BasePart") then
                    local ok, pos = pcall(function() return root.Position end)
                    if ok and isExtremePosition(pos) then
                        for _, desc in ipairs(char:GetDescendants()) do
                            if desc:IsA("BasePart") then
                                pcall(function()
                                    desc.LocalTransparencyModifier = 1
                                    desc.CastShadow = false
                                end)
                            elseif strictEffectClasses[desc.ClassName] then
                                pcall(function() desc.Enabled = false end)
                            end
                        end
                    end
                end
            end
        end
    end
end

local function updateAntiLagDescendantConnection()
    local shouldConnect = antiLagState.Enabled or antiLagState.StrictEnabled or antiLagState.SafeModeEnabled
    if shouldConnect then
        if not antiLagState.DescendantConnection then
            refreshStrictFolders()
            antiLagState.DescendantRoot = workspace
            antiLagState.DescendantConnection = workspace.DescendantAdded:Connect(handleAntiLagDescendant)
        end
        if not antiLagState.LightingDescendantConnection then
            local lighting = game:GetService("Lighting")
            antiLagState.LightingDescendantConnection = lighting.DescendantAdded:Connect(handleAntiLagLightingDescendant)
        end
        SharedRuntime:AddJob("AntiLagFreezeGuard", "Heartbeat", 0, runAntiLagFreezeGuard)
    else
        if antiLagState.DescendantConnection then
            antiLagState.DescendantConnection:Disconnect()
            antiLagState.DescendantConnection = nil
            antiLagState.DescendantRoot = nil
        end
        if antiLagState.CharactersDescendantConnection then
            antiLagState.CharactersDescendantConnection:Disconnect()
            antiLagState.CharactersDescendantConnection = nil
        end
        if antiLagState.LightingDescendantConnection then
            antiLagState.LightingDescendantConnection:Disconnect()
            antiLagState.LightingDescendantConnection = nil
        end
        SharedRuntime:RemoveJob("AntiLagFreezeGuard", "Heartbeat")
    end
end

local function updateAntiLagAutoPanicJob()
    if antiLagState.Enabled and antiLagState.AutoPanicEnabled and not antiLagState.StrictEnabled then
        antiLagState.AutoPanicLastBlocked = antiLagState.BlockedCalls or 0
        SharedRuntime:AddJob("AntiLagAutoPanic", "Heartbeat", 0.25, function(elapsed)
            if not antiLagState.Enabled or antiLagState.StrictEnabled then return end
            local currentBlocked = antiLagState.BlockedCalls or 0
            local deltaBlocked = currentBlocked - (antiLagState.AutoPanicLastBlocked or 0)
            antiLagState.AutoPanicLastBlocked = currentBlocked

            if (elapsed > 0.1 and deltaBlocked >= 15) or elapsed > 0.15 then
                local now = os.clock()
                if now >= (antiLagState.AutoPanicUntil or 0) then
                    antiLagState.AutoPanicUntil = now + antiLagState.AutoPanicDuration
                    task.spawn(clearStrictTransientFolders)
                else
                    antiLagState.AutoPanicUntil = now + antiLagState.AutoPanicDuration
                end
            end
        end)
    else
        SharedRuntime:RemoveJob("AntiLagAutoPanic", "Heartbeat")
    end
end

local function clearAntiLagRuntimeState()
    table.clear(antiLagState.SuppressedPackets)
    table.clear(antiLagState.SuppressedActionIds)
    table.clear(antiLagState.SuppressedPacketOrder)
    table.clear(antiLagState.SuppressedActionOrder)
    antiLagState.SuppressedPacketHead = 1
    antiLagState.SuppressedPacketTail = 0
    antiLagState.SuppressedActionHead = 1
    antiLagState.SuppressedActionTail = 0
    antiLagState.Sources = setmetatable({}, {__mode = "k"})
    antiLagState.DashSources = setmetatable({}, {__mode = "k"})
    antiLagState.ReplicationSources = setmetatable({}, {__mode = "k"})
    antiLagState.BlacklistedSources = setmetatable({}, {__mode = "k"})
    antiLagState.QuarantineStrikes = setmetatable({}, {__mode = "k"})
    antiLagState.FallbackWindowStarted = 0
    antiLagState.FallbackWindowCount = 0
    antiLagState.FallbackQuarantinedUntil = 0
    antiLagState.AutoPanicUntil = 0
    antiLagState.AutoPanicLastBlocked = 0
end

local function notifyAntiLagHookStatus()
    if antiLagState.HookStatusNotified then return end
    antiLagState.HookStatusNotified = true
    local missing = {}
    if not antiLagState.Installed then table.insert(missing, "Ability") end
    if not antiLagState.ActionHookInstalled then table.insert(missing, "Action") end
    if not antiLagState.ReplicationHookInstalled then table.insert(missing, "Replication") end
    if #missing > 0 and Library and Library.Notify then
        pcall(Library.Notify, Library, "防卡提示: 以下钩子未生效，已启用渲染兜底 -> " .. table.concat(missing, ", "), 5)
    end
end

local function setAntiLagServerEnabled(enabled)
    antiLagState.Enabled = enabled == true
    if antiLagState.Enabled then
        task.spawn(function()
            pcall(installAntiLagServer)
            updateAntiLagDescendantConnection()
            updateAntiLagAutoPanicJob()
            notifyAntiLagHookStatus()
        end)
    else
        updateAntiLagAutoPanicJob()
        updateAntiLagDescendantConnection()
        if not antiLagState.StrictEnabled then
            clearAntiLagRuntimeState()
        end
    end
end

local function setAntiLagServerV2Enabled(enabled)
    antiLagState.StrictEnabled = enabled == true
    if antiLagState.StrictEnabled then
        if antiLagState.SavedGlobalShadows == nil then
            pcall(function()
                antiLagState.SavedGlobalShadows = Lighting.GlobalShadows
            end)
        end
        pcall(function()
            Lighting.GlobalShadows = false
        end)
        task.spawn(function()
            pcall(installAntiLagServer)
            updateAntiLagAutoPanicJob()
            updateAntiLagDescendantConnection()
            clearStrictTransientFolders()
            notifyAntiLagHookStatus()
        end)
    else
        if not antiLagState.SafeModeEnabled and antiLagState.SavedGlobalShadows ~= nil then
            local savedShadows = antiLagState.SavedGlobalShadows
            antiLagState.SavedGlobalShadows = nil
            pcall(function()
                Lighting.GlobalShadows = savedShadows
            end)
        end
        updateAntiLagAutoPanicJob()
        updateAntiLagDescendantConnection()
        if not antiLagState.Enabled and not antiLagState.SafeModeEnabled then
            clearAntiLagRuntimeState()
        end
    end
end

local function setAntiLagSafeModeEnabled(enabled)
    antiLagState.SafeModeEnabled = enabled == true
    if antiLagState.SafeModeEnabled then
        if antiLagState.SavedGlobalShadows == nil then
            pcall(function()
                antiLagState.SavedGlobalShadows = Lighting.GlobalShadows
            end)
        end
        pcall(function()
            Lighting.GlobalShadows = false
        end)
        updateAntiLagDescendantConnection()
        task.spawn(clearStrictTransientFolders)
    else
        if not antiLagState.StrictEnabled and antiLagState.SavedGlobalShadows ~= nil then
            local savedShadows = antiLagState.SavedGlobalShadows
            antiLagState.SavedGlobalShadows = nil
            pcall(function()
                Lighting.GlobalShadows = savedShadows
            end)
        end
        updateAntiLagDescendantConnection()
        if not antiLagState.Enabled and not antiLagState.StrictEnabled then
            clearAntiLagRuntimeState()
        end
    end
end

antiLagState.SetEnabled = setAntiLagServerEnabled
antiLagState.SetStrictEnabled = setAntiLagServerV2Enabled
antiLagState.SetSafeModeEnabled = setAntiLagSafeModeEnabled

Library:OnUnload(function()
    antiLagState.Enabled = false
    antiLagState.StrictEnabled = false
    antiLagState.SafeModeEnabled = false
    if antiLagState.SavedGlobalShadows ~= nil then
        local savedShadows = antiLagState.SavedGlobalShadows
        antiLagState.SavedGlobalShadows = nil
        pcall(function()
            Lighting.GlobalShadows = savedShadows
        end)
    end
    updateAntiLagAutoPanicJob()
    updateAntiLagDescendantConnection()
    clearAntiLagRuntimeState()
end)
end

Groups.RageAntiLag:AddToggle("AntiLagServerToggle", {
    Text = "防滞后",
    Default = false,
    Callback = function(Value)
        local environment = getgenv and getgenv() or _G
        local state = environment.__ServerLagGuardState
        if state and state.SetEnabled then
            state.SetEnabled(Value)
        end
    end,
})

Groups.RageAntiLag:AddToggle("AntiLagServerV2Toggle", {
    Text = "防卡 V2",
    Default = false,
    Callback = function(Value)
        local environment = getgenv and getgenv() or _G
        local state = environment.__ServerLagGuardState
        if state and state.SetStrictEnabled then
            state.SetStrictEnabled(Value)
        end
    end,
})

Groups.RageAntiLag:AddToggle("AntiLagSafeModeToggle", {
    Text = "安全防卡 (无钩子防掉线)",
    Default = false,
    Callback = function(Value)
        local environment = getgenv and getgenv() or _G
        local state = environment.__ServerLagGuardState
        if state and state.SetSafeModeEnabled then
            state.SetSafeModeEnabled(Value)
        end
    end,
})


Groups.RageLagServer:AddToggle("ServerLagV3Toggle", {
    Text = "卡服 V2",
    Default = false,
    Callback = function(Value)
        if Value then
            ServerLagV3Controller.Start()
        else
            ServerLagV3Controller.Stop()
        end
    end,
})

do
local FakeLagToggle
FakeLagToggle = Groups.RageFakeLag:AddToggle("FakeLagToggle", {
    Text = "假延迟",
    Default = false,
    Callback = function(value)
        if value then
            if not FakeLagController.Start() then
                task.defer(function()
                    if FakeLagToggle and FakeLagToggle.Value == true then
                        FakeLagToggle:SetValue(false)
                    end
                end)
            end
        else
            FakeLagController.Stop()
        end
    end,
})

Groups.RageFakeLag:AddSlider("FakeLagIntervalMs", {
    Text = "假延迟区间",
    Default = 200,
    Min = 50,
    Max = 1000,
    Rounding = 0,
    Suffix = " ms",
    Callback = function(value)
        FakeLagController.SetInterval(value / 1000)
    end,
})

local ServerPositionGhostToggle
ServerPositionGhostToggle = Groups.RageFakeLag:AddToggle("ServerPositionGhostToggle", {
    Text = "显示服务器位置",
    Default = false,
    Callback = function(value)
        if not FakeLagController.SetGhostEnabled(value) and value then
            task.defer(function()
                if ServerPositionGhostToggle
                    and ServerPositionGhostToggle.Value == true then
                    ServerPositionGhostToggle:SetValue(false)
                end
            end)
        end
    end,
})

end

Library:OnUnload(function()
    ServerLagV3Controller.Stop()
    FakeLagController.Stop()
    FakeLagController.DisableInvisible()
    FakeLagController.DestroyGhost()
end)

-- ============================================================================
-- VOID DEFENSE // 卡虚空防御 (防攻击 / 防锁定 / 遇险自动躲避)
-- ============================================================================
do
    local VoidDefenseState = {
        Enabled = false,
        AutoDanger = false,
        Mode = "双层虚空 (同步+物理)",
        Depth = 350,
        Jitter = true,
        ReturnOnAttack = true,
        DangerRadius = 18,
        DangerHoldTime = 1.5,
        DangerUntil = 0,
        AttackPauseUntil = 0,
        LastHealth = nil,
        ActiveInVoid = false,
        SavedRealCFrame = nil,
        SavedVelocity = Vector3.zero,
        RenderConn = nil,
        HeartbeatConn = nil,
        InputConn = nil,
        RespawnConn = nil,
        Unloaded = false,
    }

    local function getLocalCharParts()
        local char = LocalPlayer.Character
        if not char or not char.Parent then return nil, nil, nil, 0 end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        local health = hum and (hum:GetAttribute("Health") or hum.Health) or 0
        return char, root, hum, tonumber(health) or 0
    end

    local function restoreFromVoid()
        if not VoidDefenseState.ActiveInVoid then return end
        VoidDefenseState.ActiveInVoid = false
        local _, root = getLocalCharParts()
        if root and typeof(VoidDefenseState.SavedRealCFrame) == "CFrame" then
            root.CFrame = VoidDefenseState.SavedRealCFrame
            root.AssemblyLinearVelocity = VoidDefenseState.SavedVelocity or Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end

    local function isLocallyAttacking(char)
        if not VoidDefenseState.ReturnOnAttack then return false end
        if os.clock() < VoidDefenseState.AttackPauseUntil then
            return true
        end
        if _G.Attacking == true then
            return true
        end
        if char then
            if char:GetAttribute("Attacking") ~= nil
                or char:GetAttribute("UsingMove") ~= nil
                or char:GetAttribute("SkillActive") ~= nil then
                return true
            end
        end
        return false
    end

    local function detectDanger(char, root, health)
        local now = os.clock()
        if VoidDefenseState.LastHealth ~= nil and health > 0 and health < (VoidDefenseState.LastHealth - 0.5) then
            VoidDefenseState.DangerUntil = math.max(VoidDefenseState.DangerUntil, now + VoidDefenseState.DangerHoldTime)
        end
        VoidDefenseState.LastHealth = health

        if char:GetAttribute("Grabbed") ~= nil
            or char:GetAttribute("Victim") ~= nil
            or char:GetAttribute("Ragdoll") ~= nil
            or char:GetAttribute("Stunned") ~= nil then
            VoidDefenseState.DangerUntil = math.max(VoidDefenseState.DangerUntil, now + VoidDefenseState.DangerHoldTime)
            return true
        end

        local myPos = root.Position
        local radius = VoidDefenseState.DangerRadius
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local enemyChar = player.Character
                local enemyRoot = enemyChar and enemyChar:FindFirstChild("HumanoidRootPart")
                local enemyHum = enemyChar and enemyChar:FindFirstChildOfClass("Humanoid")
                local enemyHealth = enemyHum and (enemyHum:GetAttribute("Health") or enemyHum.Health) or 0
                if enemyRoot and (tonumber(enemyHealth) or 0) > 0 then
                    local dist = (enemyRoot.Position - myPos).Magnitude
                    if dist <= radius then
                        local attacking = enemyChar:GetAttribute("Attacking") ~= nil
                            or enemyChar:GetAttribute("UsingMove") ~= nil
                            or enemyChar:GetAttribute("Dash") ~= nil
                            or (dist <= 10 and enemyRoot.AssemblyLinearVelocity.Magnitude > 35)
                        if attacking then
                            VoidDefenseState.DangerUntil = math.max(VoidDefenseState.DangerUntil, now + VoidDefenseState.DangerHoldTime)
                            return true
                        end
                    end
                end
            end
        end
        return now < VoidDefenseState.DangerUntil
    end

    local function computePhysicalVoidCFrame(realCFrame)
        local depth = math.clamp(tonumber(VoidDefenseState.Depth) or 350, 50, 480)
        local voidFloor = (workspace.FallenPartsDestroyHeight or -500) + 25
        local targetY = math.max(realCFrame.Position.Y - depth, voidFloor)
        local offsetX, offsetZ = 0, 0
        if VoidDefenseState.Jitter then
            offsetX = (math.random() * 2 - 1) * 10
            offsetZ = (math.random() * 2 - 1) * 10
            targetY = math.max(targetY + (math.random() * 2 - 1) * 6, voidFloor)
        end
        local pos = Vector3.new(realCFrame.Position.X + offsetX, targetY, realCFrame.Position.Z + offsetZ)
        local rot = VoidDefenseState.Jitter and CFrame.Angles(0, math.random() * math.pi * 2, 0) or (realCFrame - realCFrame.Position)
        return CFrame.new(pos) * rot
    end

    local function useReplicationLayer()
        return VoidDefenseState.Mode == "双层虚空 (同步+物理)"
            or VoidDefenseState.Mode == "仅同步下沉 (Replication)"
    end

    local function usePhysicalLayer()
        return VoidDefenseState.Mode == "双层虚空 (同步+物理)"
            or VoidDefenseState.Mode == "物理帧脱同步 (CFrame)"
    end

    local function updateVoidDefenseLoops()
        local shouldRun = VoidDefenseState.Enabled or VoidDefenseState.AutoDanger
        if shouldRun and not VoidDefenseState.Unloaded then
            if not VoidDefenseState.RenderConn then
                VoidDefenseState.RenderConn = RunService.RenderStepped:Connect(function()
                    pcall(restoreFromVoid)
                end)
            end
            if not VoidDefenseState.HeartbeatConn then
                VoidDefenseState.HeartbeatConn = RunService.Heartbeat:Connect(function()
                    local ok, err = pcall(function()
                    local char, root, hum, health = getLocalCharParts()
                    if not char or not root or not hum or health <= 0 or char:GetAttribute("Cutscene") ~= nil then
                        restoreFromVoid()
                        FakeLagController.SetVoidDefense(false)
                        return
                    end

                    local dangerActive = false
                    if VoidDefenseState.AutoDanger then
                        dangerActive = detectDanger(char, root, health)
                    else
                        VoidDefenseState.LastHealth = health
                    end

                    local wantVoid = VoidDefenseState.Enabled or dangerActive
                    if not wantVoid then
                        restoreFromVoid()
                        FakeLagController.SetVoidDefense(false)
                        return
                    end

                    local pausedForAttack = isLocallyAttacking(char)
                    if pausedForAttack then
                        restoreFromVoid()
                        if useReplicationLayer() then
                            FakeLagController.SetVoidDefense(true, VoidDefenseState.Depth, VoidDefenseState.Jitter, true)
                        else
                            FakeLagController.SetVoidDefense(false)
                        end
                        return
                    end

                    if useReplicationLayer() then
                        FakeLagController.SetVoidDefense(true, VoidDefenseState.Depth, VoidDefenseState.Jitter, false)
                    else
                        FakeLagController.SetVoidDefense(false)
                    end

                    if usePhysicalLayer() then
                        VoidDefenseState.SavedRealCFrame = root.CFrame
                        VoidDefenseState.SavedVelocity = root.AssemblyLinearVelocity
                        root.CFrame = computePhysicalVoidCFrame(VoidDefenseState.SavedRealCFrame)
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                        VoidDefenseState.ActiveInVoid = true
                    else
                        restoreFromVoid()
                    end
                    end)
                end)
            end
            if not VoidDefenseState.InputConn then
                VoidDefenseState.InputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
                    if gameProcessed or not VoidDefenseState.ReturnOnAttack then return end
                    if input.UserInputType == Enum.UserInputType.MouseButton1 then
                        VoidDefenseState.AttackPauseUntil = os.clock() + 0.14
                        restoreFromVoid()
                    end
                end)
            end
        else
            if VoidDefenseState.RenderConn then
                VoidDefenseState.RenderConn:Disconnect()
                VoidDefenseState.RenderConn = nil
            end
            if VoidDefenseState.HeartbeatConn then
                VoidDefenseState.HeartbeatConn:Disconnect()
                VoidDefenseState.HeartbeatConn = nil
            end
            if VoidDefenseState.InputConn then
                VoidDefenseState.InputConn:Disconnect()
                VoidDefenseState.InputConn = nil
            end
            restoreFromVoid()
            FakeLagController.SetVoidDefense(false)
        end
    end

    VoidDefenseState.RespawnConn = LocalPlayer.CharacterAdded:Connect(function()
        VoidDefenseState.ActiveInVoid = false
        VoidDefenseState.SavedRealCFrame = nil
        VoidDefenseState.SavedVelocity = Vector3.zero
        VoidDefenseState.LastHealth = nil
        VoidDefenseState.DangerUntil = 0
    end)

    Groups.RageVoidDefense:AddToggle("VoidDefenseToggle", {
        Text = "卡虚空防御 (防攻击)",
        Default = false,
        Callback = function(value)
            VoidDefenseState.Enabled = value == true
            if not VoidDefenseState.Enabled then
                restoreFromVoid()
            end
            updateVoidDefenseLoops()
        end,
    }):AddKeyPicker("VoidDefenseKeybind", {
        Default = "None",
        SyncToggleState = true,
        Mode = "Toggle",
        Text = "卡虚空防御",
    })

    Groups.RageVoidDefense:AddDropdown("VoidDefenseMode", {
        Text = "虚空防御模式",
        Values = {
            "双层虚空 (同步+物理)",
            "物理帧脱同步 (CFrame)",
            "仅同步下沉 (Replication)",
        },
        Default = 1,
        Multi = false,
        Callback = function(value)
            VoidDefenseState.Mode = tostring(value or "双层虚空 (同步+物理)")
            if not usePhysicalLayer() then
                restoreFromVoid()
            end
            if not useReplicationLayer() then
                FakeLagController.SetVoidDefense(false)
            end
        end,
    })

    Groups.RageVoidDefense:AddSlider("VoidDefenseDepth", {
        Text = "虚空下沉深度",
        Default = 350,
        Min = 100,
        Max = 480,
        Rounding = 0,
        Suffix = " studs",
        Callback = function(value)
            VoidDefenseState.Depth = math.clamp(tonumber(value) or 350, 100, 480)
        end,
    })

    Groups.RageVoidDefense:AddToggle("VoidDefenseJitterToggle", {
        Text = "动态虚空抖动 (防预判)",
        Default = true,
        Callback = function(value)
            VoidDefenseState.Jitter = value == true
        end,
    })

    Groups.RageVoidDefense:AddToggle("VoidDefenseReturnOnAttackToggle", {
        Text = "攻击瞬间回正 (不影响出招)",
        Default = true,
        Callback = function(value)
            VoidDefenseState.ReturnOnAttack = value == true
        end,
    })

    Groups.RageVoidDefense:AddToggle("VoidDefenseAutoDangerToggle", {
        Text = "遇险/受击自动卡虚空",
        Default = false,
        Callback = function(value)
            VoidDefenseState.AutoDanger = value == true
            updateVoidDefenseLoops()
        end,
    })

    Groups.RageVoidDefense:AddSlider("VoidDefenseDangerRadius", {
        Text = "遇险检测半径",
        Default = 18,
        Min = 8,
        Max = 40,
        Rounding = 0,
        Suffix = " studs",
        Callback = function(value)
            VoidDefenseState.DangerRadius = math.clamp(tonumber(value) or 18, 8, 40)
        end,
    })

    Groups.RageVoidDefense:AddSlider("VoidDefenseDangerHold", {
        Text = "遇险持续防御时间",
        Default = 1.5,
        Min = 0.5,
        Max = 5.0,
        Rounding = 1,
        Suffix = " s",
        Callback = function(value)
            VoidDefenseState.DangerHoldTime = math.clamp(tonumber(value) or 1.5, 0.5, 5.0)
        end,
    })

    Library:OnUnload(function()
        VoidDefenseState.Unloaded = true
        VoidDefenseState.Enabled = false
        VoidDefenseState.AutoDanger = false
        updateVoidDefenseLoops()
        if VoidDefenseState.RespawnConn then
            VoidDefenseState.RespawnConn:Disconnect()
            VoidDefenseState.RespawnConn = nil
        end
    end)
end


local WallComboConfig = {
    WallComboEnabled = false,
    WallComboMethod = "Method 1",
    WallComboModule1 = nil,
    coreModule = nil,
    renderConnectionName = "WallComboV2",
    WallComboActionIDCounter = 0,
    WallComboIgnoreFriends = false,
    WallComboDelay = 0.016,
    LastWallComboExecution = 0,
    WallComboBurst = 5,
    WallComboRange = 67.5,
}

local function ensureWallComboModules()
    if not WallComboConfig.WallComboModule1 then
        local success, result = RunWithIdentity(8, function()
            return require(LocalPlayer.PlayerScripts.Combat.Melee)
        end)
        if success and type(result) == "table" and result.WallCombo then
            WallComboConfig.WallComboModule1 = result
        end
    end

    if not WallComboConfig.coreModule then
        local core = RemoteCache.Core
        if type(core) ~= "table" then
            local success, result = RunWithIdentity(8, function()
                return require(ReplicatedStorage.Core)
            end)
            if success and type(result) == "table" then
                core = result
                RemoteCache.Core = result
            end
        end
        WallComboConfig.coreModule = core
    end

    return WallComboConfig.WallComboModule1 ~= nil
        and WallComboConfig.coreModule ~= nil
end

local WallComboAbilityCache = {}

local function WC_GetCurrentCharacter()
    return SharedRuntime:GetLocalCharacterName() or "Unknown"
end

local function WC_GetAbilityObject(characterName)
    local cached = WallComboAbilityCache[characterName]
    if cached and cached.Parent then
        return cached
    end

    local charactersFolder = RemoteCache.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
    local characterFolder = charactersFolder and charactersFolder:FindFirstChild(characterName)
    local wallCombo = characterFolder and characterFolder:FindFirstChild("WallCombo")
    if wallCombo then
        WallComboAbilityCache[characterName] = wallCombo
    end
    return wallCombo
end

local function WC_GenerateActionID()
    WallComboConfig.WallComboActionIDCounter = WallComboConfig.WallComboActionIDCounter + 1
    return WallComboConfig.WallComboActionIDCounter + math.random(1000, 5000)
end

local function WC_FindNearestPlayer()
    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local localChar = localData and localData.Character
    local humanoidRootPart = localData and localData.Root
    if not localChar or not humanoidRootPart then return nil end

    local nearestPlayer = nil
    local shortestDistance = math.huge
    local maxDist = tonumber(WallComboConfig.WallComboRange) or 67.5

    SharedRuntime:ForEachAliveTarget(function(player, targetData, distance)
        if distance >= shortestDistance then return end
        if isRankedTeammate(player) then return end
        if WallComboConfig.WallComboIgnoreFriends and isCachedFriend(player) then return end
        if KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name] then return end

        local targetChar = targetData and targetData.Character
        if not targetChar then return end

        if KillAuraConfig.SkipBlocking and (
            targetChar:GetAttribute("Blocking") == true
            or targetChar:GetAttribute("Block") == true
        ) then
            return
        end

        if not KillAuraConfig.BypassStateChecks then
            local targetCutscene = targetChar:GetAttribute("Cutscene")
            local sameCutscene = targetCutscene == nil or targetCutscene == localChar:GetAttribute("Cutscene")
            local grabbedBy = targetChar:GetAttribute("Grabbed")
            local victimOf = targetChar:GetAttribute("Victim")
            if targetChar:GetAttribute("Ignore")
                or targetChar:GetAttribute("Invincible")
                or targetChar:GetAttribute("Grabbing")
                or not sameCutscene
                or (grabbedBy and grabbedBy ~= localChar.Name)
                or (victimOf and victimOf ~= localChar.Name) then
                return
            end
        end

        shortestDistance = distance
        nearestPlayer = player
    end, humanoidRootPart, maxDist)

    return nearestPlayer
end


local function WC_GetWallPosition()
    local character = LocalPlayer.Character
    if not character then return Vector3.new(0, 0, 0) end
    
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return Vector3.new(0, 0, 0) end
    
    local lookVector = humanoidRootPart.CFrame.LookVector
    local wallPosition = humanoidRootPart.Position + (lookVector * 5)
    
    return wallPosition
end

local function WC_GetFromCFrame()
    local character = LocalPlayer.Character
    if not character then return CFrame.new() end
    
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return CFrame.new() end
    
    return humanoidRootPart.CFrame
end

local function wallcomboMethod1()
    local currentCharacter = WC_GetCurrentCharacter()
    local abilityObject = WC_GetAbilityObject(currentCharacter)
    local abilityRemote = RemoteCache.AbilitiesRemote
    local combatRemote = RemoteCache.CombatRemote
    if not abilityObject or not abilityRemote or not combatRemote then
        return false
    end

    local targetPlayer = WC_FindNearestPlayer()
    local targetChar = targetPlayer and targetPlayer.Character
    local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
    if not targetChar or not targetRoot then
        return false
    end

    local localChar = LocalPlayer.Character
    if not localChar then return false end

    local success = pcall(function()
        
        local actionId = WC_GenerateActionID()
        local serverTime = tick()
        local wallPosition = WC_GetWallPosition()
        local fromCFrame = WC_GetFromCFrame()

        local abilityArgs = {
            abilityObject,
            actionId,
            [4] = targetPlayer.Character,
            [5] = wallPosition
        }
        abilityRemote:FireServer(unpack(abilityArgs))

        local combatArgs1 = {
            abilityObject,
            "Characters:" .. currentCharacter .. ":WallCombo",
            1,
            actionId,
            {
                HitboxCFrames = {},
                BestHitCharacter = targetPlayer.Character,
                HitCharacters = {targetPlayer.Character},
                Ignore = {},
                DeathInfo = {},
                BlockedCharacters = {},
                HitInfo = {
                    IsFacing = true,
                    GetUp = true,
                    IsInFront = true,
                    Blocked = false
                },
                ServerTime = serverTime,
                Actions = {},
                FromCFrame = fromCFrame
            },
            "Action" .. math.random(1000, 9999),
            0
        }
        combatRemote:FireServer(unpack(combatArgs1))

        local combatArgs2 = {
            abilityObject,
            "Characters:" .. currentCharacter .. ":WallCombo",
            2,
            actionId,
            {
                HitboxCFrames = {CFrame.new(wallPosition)},
                BestHitCharacter = targetPlayer.Character,
                HitCharacters = {targetPlayer.Character},
                Ignore = {ActionNumber1 = {targetPlayer.Character}},
                DeathInfo = {},
                BlockedCharacters = {},
                HitInfo = {IsFacing = true, IsInFront = true, Blocked = false},
                ServerTime = serverTime,
                Actions = {ActionNumber1 = {}},
                FromCFrame = fromCFrame
            },
            "Action" .. math.random(1000, 9999)
        }
        combatRemote:FireServer(unpack(combatArgs2))

        local combatArgs3 = {
            abilityObject,
            "Characters:" .. currentCharacter .. ":WallCombo",
            3,
            actionId,
            {
                HitboxCFrames = {CFrame.new(wallPosition)},
                BestHitCharacter = targetPlayer.Character,
                HitCharacters = {targetPlayer.Character},
                Ignore = {ActionNumber1 = {targetPlayer.Character}},
                DeathInfo = {},
                BlockedCharacters = {},
                HitInfo = {IsFacing = true, IsInFront = true, Blocked = false},
                ServerTime = serverTime,
                Actions = {ActionNumber1 = {}},
                FromCFrame = fromCFrame
            },
            "Action" .. math.random(1000, 9999)
        }
        combatRemote:FireServer(unpack(combatArgs3))

        local combatArgs4 = {
            abilityObject,
            "Characters:" .. currentCharacter .. ":WallCombo",
            4,
            actionId,
            {
                HitboxCFrames = {CFrame.new(wallPosition), CFrame.new(wallPosition)},
                BestHitCharacter = targetPlayer.Character,
                HitCharacters = {targetPlayer.Character},
                Ignore = {},
                DeathInfo = {},
                BlockedCharacters = {},
                HitInfo = {IsFacing = true, IsInFront = true, Blocked = false},
                ServerTime = serverTime,
                Actions = {
                    ActionNumber1 = {
                        [targetPlayer.Name] = {
                            StartCFrameStr = tostring(CFrame.new(targetRoot.Position)),
                            ImpulseVelocity = Vector3.new(-67499, 150000, 307),
                            AbilityName = "组合墙",
                            RotVelocityStr = "0.000000,0.000000,-0.000000",
                            VelocityStr = "0.000000,0.000000,0.000000",
                            Gravity = 200000,
                            RotImpulseVelocity = Vector3.new(8977, -5293, 6185),
                            Seed = math.random(100000000, 999999999),
                            LookVectorStr = tostring(fromCFrame.LookVector),
                            Duration = 2
                        }
                    }
                },
                FromCFrame = fromCFrame
            },
            "Action" .. math.random(1000, 9999),
            0.1
        }
        combatRemote:FireServer(unpack(combatArgs4))
    end)
    
    return success
end

local function wallcomboMethod2()
    if not WallComboConfig.coreModule then return end

    local character = LocalPlayer.Character
    if not character then return end

    local head = character:FindFirstChild("Head")
    if not head then return end

    local char = LocalPlayer.Data.Character
    local chars = ReplicatedStorage.Characters

    local r = tonumber(WallComboConfig.WallComboRange) or 50
    local res = WallComboConfig.coreModule.Get("Combat","Hit").Box(nil, character, {Size = Vector3.new(r, r, r)})
    if res then
        if WallComboConfig.WallComboIgnoreFriends then
            local targetPlayer = Players:GetPlayerFromCharacter(res)
            if targetPlayer and isCachedFriend(targetPlayer) then
                return
            end
        end
        
        pcall(WallComboConfig.coreModule.Get("Combat","Ability").Activate,
            chars[char.Value].WallCombo,
            res,
            head.Position + Vector3.new(0,0,2.5)
        )
    end
end

local executeWallCombo = function()
    if not WallComboConfig.WallComboEnabled then return end

    local now = os.clock()
    if WallComboConfig.WallComboDelay > 0 and (now - WallComboConfig.LastWallComboExecution < WallComboConfig.WallComboDelay) then
        return
    end
    WallComboConfig.LastWallComboExecution = now

    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local localChar = localData and localData.Character
    if not localChar or SharedRuntime:GetCharacterHealth(localData) <= 0 then return end
    if KillAuraConfig.PauseWhenControlled and (
        localChar:GetAttribute("Ragdoll") ~= nil
        or localChar:GetAttribute("Grabbed") ~= nil
        or localChar:GetAttribute("Cutscene") ~= nil
    ) then
        return
    end

    pcall(function()
        CallWithIdentity(5, function()
            local burst = math.max(1, math.floor(WallComboConfig.WallComboBurst or 1))
            if WallComboConfig.WallComboMethod == "Method 1" then
                for _ = 1, burst do
                    wallcomboMethod1()
                end
            else
                for _ = 1, burst do
                    wallcomboMethod2()
                end
            end
        end)
    end)
end

local WallComboDropdown = Groups.RageWallCombo:AddDropdown("WallComboMethod", {
    Text = "组合墙方法",
    Values = {"Method 1", "Method 2"},
    Multi = false,
    Default = 1,
})

WallComboDropdown:OnChanged(function(Value)
    WallComboConfig.WallComboMethod = Value
    
    if WallComboConfig.WallComboEnabled then
        if Value == "Method 1" then
            KillAuraConfig.KillAuraRangeEnabled = true
            startKillAuraRange()
        else
            KillAuraConfig.KillAuraRangeEnabled = false
            stopKillAuraRange()
        end
    end
end)

Groups.RageWallCombo:AddSlider("WallComboSpeed", {
    Text = "组合墙速度(ms)",
    Default = 16,
    Min = 0,
    Max = 1000,
    Rounding = 0,
    Suffix = " ms",
    Callback = function(Value)
        WallComboConfig.WallComboDelay = Value / 1000
    end,
})

Groups.RageWallCombo:AddSlider("WallComboBurst", {
    Text = "组合墙单帧倍率",
    Default = 5,
    Min = 1,
    Max = 50,
    Rounding = 0,
    Suffix = " 次/帧",
    Callback = function(Value)
        WallComboConfig.WallComboBurst = Value
    end,
})

Groups.RageWallCombo:AddSlider("WallComboRange", {
    Text = "组合墙范围",
    Default = 67.5,
    Min = 10,
    Max = 200,
    Rounding = 1,
    Suffix = " studs",
    Callback = function(Value)
        WallComboConfig.WallComboRange = tonumber(Value) or 67.5
    end,
})

local wallcomboTogg
wallcomboTogg = Groups.RageWallCombo:AddToggle("WallcomboToggle", {
    Text = "组合墙",
    Default = false,
    Callback = function(Value)
        if Value and not ensureWallComboModules() then
            WallComboConfig.WallComboEnabled = false
            Library:Notify("WallCombo unavailable: combat modules could not be loaded.", 3)
            task.defer(function()
                if wallcomboTogg and wallcomboTogg.Value == true then
                    wallcomboTogg:SetValue(false)
                end
            end)
            return
        end
        WallComboConfig.WallComboEnabled = Value

        if Value then
            WallComboConfig.LastWallComboExecution = 0
            if WallComboConfig.WallComboMethod == "Method 1" then
                KillAuraConfig.KillAuraRangeEnabled = true
                startKillAuraRange()
            end
            RunService:BindToRenderStep(WallComboConfig.renderConnectionName,Enum.RenderPriority.Input.Value,executeWallCombo)
        else
            KillAuraConfig.KillAuraRangeEnabled = false
            stopKillAuraRange()
            RunService:UnbindFromRenderStep(WallComboConfig.renderConnectionName)
        end
    end
})

wallcomboTogg:AddKeyPicker("Wallcombobind", {
    Text = "组合墙按键绑定",
    NoUI = true,
    Mode = "Toggle",
    Default = "None",
    SyncToggleState = true,
})

Groups.RageWallCombo:AddButton("重置键位绑定", function()
    Options.Wallcombobind:SetValue({ "None", "Toggle", {} })
end)

Groups.RageWallCombo:AddToggle("WallComboIgnoreFriendsToggle", {
    Text = "忽略好友",
    Default = false,
    Callback = function(Value)
        WallComboConfig.WallComboIgnoreFriends = Value
    end
})



local AbilitySpamModule = {
    enabled = false,
    selectedAbility = "All",
    spamSpeed = 0.1,
    maxRange = 100,
    burstCount = 1,
    includeNPCs = false,
    loopConnection = nil,
    isTransformed = false,
    TransformConnection = nil,
    CharacterValue = nil,
    CharactersFolder = nil,
    AbilityRemote = nil,
    AbilityCanceledRemote = nil,
    ActionRemote = nil,
    ProjectileRemote = nil,
    DashAbilityRemote = nil,
    AbilityCache = {},
    WallComboCache = {},
    EmptyTable = {},
    Noop = function() end,
}
local AbilityIgnoreFriends = false
local Core = RemoteCache.Core or require(ReplicatedStorage:WaitForChild("Core"))
RemoteCache.Core = RemoteCache.Core or Core

function AbilitySpamModule:InitTransformTracking()
    if self.TransformConnection then
        self.TransformConnection:Disconnect()
        self.TransformConnection = nil
    end
    pcall(function()
        local info = LocalPlayer:FindFirstChild("Info")
        local transform = info and info:FindFirstChild("Transform")
        if transform then
            self.isTransformed = transform.Value or false
            self.TransformConnection = transform:GetPropertyChangedSignal("Value"):Connect(function()
                self.isTransformed = transform.Value
            end)
        end
    end)
end

function AbilitySpamModule:EnsureRemotes()
    if not self.CharactersFolder or not self.CharactersFolder.Parent then
        self.CharactersFolder = RemoteCache.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
    end
    if not self.AbilityRemote or not self.AbilityRemote.Parent then
        local remotes = RemoteCache.RemotesFolder or ReplicatedStorage:FindFirstChild("Remotes")
        local abilities = remotes and remotes:FindFirstChild("Abilities")
        local combat = remotes and remotes:FindFirstChild("Combat")
        local character = remotes and remotes:FindFirstChild("Character")
        self.AbilityRemote = RemoteCache.AbilitiesRemote or (abilities and abilities:FindFirstChild("Ability"))
        self.AbilityCanceledRemote = abilities and abilities:FindFirstChild("AbilityCanceled")
        self.ActionRemote = RemoteCache.CombatRemote or (combat and combat:FindFirstChild("Action"))
        self.ProjectileRemote = combat and combat:FindFirstChild("Projectile")
        self.DashAbilityRemote = character and character:FindFirstChild("DashAbility")
    end
    return self.CharactersFolder ~= nil
        and self.AbilityRemote ~= nil
        and self.ActionRemote ~= nil
end

function AbilitySpamModule:GetCurrentCharacter()
    local charVal = self.CharacterValue
    if not charVal or not charVal.Parent then
        local data = LocalPlayer:FindFirstChild("Data")
        charVal = data and data:FindFirstChild("Character")
        self.CharacterValue = charVal
    end
    local value = charVal and charVal.Value
    return value and value ~= "" and value or "Unknown"
end

function AbilitySpamModule:GetAbilityEntry(characterName, abilityNumber)
    if not characterName or characterName == "Unknown" then return nil, nil end
    local folderName = self.isTransformed and "Ultimates" or "Abilities"
    local numKey = tostring(abilityNumber)

    local charCache = self.AbilityCache[characterName]
    if not charCache then
        charCache = {}
        self.AbilityCache[characterName] = charCache
    end
    local folderCache = charCache[folderName]
    if not folderCache then
        folderCache = {}
        charCache[folderName] = folderCache
    end

    local cached = folderCache[numKey]
    if cached and cached.Instance and cached.Instance.Parent then
        return cached.Instance, cached.String
    end

    local charactersFolder = self.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
    local characterFolder = charactersFolder and charactersFolder:FindFirstChild(characterName)
    local abilitiesFolder = characterFolder and characterFolder:FindFirstChild(folderName)
    local abilityInstance = abilitiesFolder and abilitiesFolder:FindFirstChild(numKey)
    if not abilityInstance then
        return nil, nil
    end

    local abilityString = characterName .. ":" .. folderName .. ":" .. numKey
    folderCache[numKey] = {
        Instance = abilityInstance,
        String = abilityString,
    }
    return abilityInstance, abilityString
end

function AbilitySpamModule:GetAbilityPath(characterName, abilityNumber)
    local abilityInstance = self:GetAbilityEntry(characterName, abilityNumber)
    return abilityInstance
end

function AbilitySpamModule:ReplaceAbilityString(str)
    if self.isTransformed then
        return string.gsub(str, "Abilities", "Ultimates")
    end
    return str
end

function AbilitySpamModule:HasAbilities(characterName, abilityNumber)
    if abilityNumber == "All" then
        return self:GetAbilityEntry(characterName, 1) ~= nil
            and self:GetAbilityEntry(characterName, 2) ~= nil
            and self:GetAbilityEntry(characterName, 3) ~= nil
            and self:GetAbilityEntry(characterName, 4) ~= nil
    end
    return self:GetAbilityEntry(characterName, abilityNumber) ~= nil
end

function AbilitySpamModule:GetWallCombo(characterName)
    local cached = self.WallComboCache[characterName]
    if cached and cached.Parent then
        return cached
    end
    local charactersFolder = self.CharactersFolder or ReplicatedStorage:FindFirstChild("Characters")
    local characterFolder = charactersFolder and charactersFolder:FindFirstChild(characterName)
    local wallCombo = characterFolder and characterFolder:FindFirstChild("WallCombo")
    if wallCombo then
        self.WallComboCache[characterName] = wallCombo
    end
    return wallCombo
end

function AbilitySpamModule:FindNearestTarget()
    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local localChar = localData and localData.Character
    local humanoidRootPart = localData and localData.Root
    if not localChar or not humanoidRootPart then return nil end

    local origin = humanoidRootPart.Position
    local nearestTarget = nil
    local maxRange = tonumber(self.maxRange) or 100
    local shortestDistanceSq = maxRange * maxRange

    for index = 1, #SharedRuntime.PlayerOrder do
        local player = SharedRuntime.PlayerOrder[index]
        if player and player ~= LocalPlayer and player.Parent then
            if not isRankedTeammate(player)
                and not (AbilityIgnoreFriends and isCachedFriend(player))
                and not (KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name]) then
                local data = SharedRuntime:GetCharacterData(player)
                local targetChar = data and data.Character
                local root = data and data.Root
                if targetChar and root and SharedRuntime:GetCharacterHealth(data) > 0 then
                    local stateOk = true
                    if KillAuraConfig.SkipBlocking and (
                        targetChar:GetAttribute("Blocking") == true
                        or targetChar:GetAttribute("Block") == true
                    ) then
                        stateOk = false
                    elseif not KillAuraConfig.BypassStateChecks then
                        local targetCutscene = targetChar:GetAttribute("Cutscene")
                        local sameCutscene = targetCutscene == nil or targetCutscene == localChar:GetAttribute("Cutscene")
                        local grabbedBy = targetChar:GetAttribute("Grabbed")
                        local victimOf = targetChar:GetAttribute("Victim")
                        if targetChar:GetAttribute("Ignore")
                            or targetChar:GetAttribute("Invincible")
                            or targetChar:GetAttribute("Grabbing")
                            or not sameCutscene
                            or (grabbedBy and grabbedBy ~= localChar.Name)
                            or (victimOf and victimOf ~= localChar.Name) then
                            stateOk = false
                        end
                    end

                    if stateOk then
                        local offset = root.Position - origin
                        local distSq = offset:Dot(offset)
                        if distSq < shortestDistanceSq then
                            shortestDistanceSq = distSq
                            nearestTarget = {
                                Player = player,
                                Character = targetChar,
                                HRP = root,
                                Name = player.Name,
                            }
                        end
                    end
                end
            end
        end
    end

    if self.includeNPCs then
        local charactersFolder = workspace:FindFirstChild("Characters")
        local npcsFolder = charactersFolder and charactersFolder:FindFirstChild("NPCs")
        if npcsFolder then
            for _, npc in ipairs(npcsFolder:GetChildren()) do
                if npc:IsA("Model") then
                    local npcRoot = npc:FindFirstChild("HumanoidRootPart")
                    local npcHumanoid = npc:FindFirstChildOfClass("Humanoid")
                    if npcRoot and npcHumanoid then
                        local health = npcHumanoid:GetAttribute("Health")
                        if typeof(health) ~= "number" then
                            health = npcHumanoid.Health
                        end
                        if health > 0 then
                            local offset = npcRoot.Position - origin
                            local distSq = offset:Dot(offset)
                            if distSq < shortestDistanceSq then
                                shortestDistanceSq = distSq
                                nearestTarget = {
                                    Player = nil,
                                    Character = npc,
                                    HRP = npcRoot,
                                    Name = npc.Name,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    return nearestTarget
end

function AbilitySpamModule:GetNearestCFrame()
    local target = self:FindNearestTarget()
    if target and target.HRP then
        return target.HRP.CFrame
    end
    return CFrame.new(0, 0, 0)
end

function AbilitySpamModule:UseAbility1(target, currentCharacter)
    if not self:EnsureRemotes() then return false end
    currentCharacter = currentCharacter or self:GetCurrentCharacter()
    local abilityPath, abilityString = self:GetAbilityEntry(currentCharacter, 1)
    if not abilityPath then return false end

    target = target or self:FindNearestTarget()
    if not target or not target.HRP or not target.HRP.Parent then return false end

    local targetCharacter = target.Character
    local targetCFrame = target.HRP.CFrame
    local targetCFrameStr = tostring(targetCFrame)
    local targetName = target.Name or (target.Player and target.Player.Name) or targetCharacter.Name
    local empty = self.EmptyTable
    local serverTime = tick()

    CallWithIdentity(5, function()
        self.AbilityRemote:FireServer(abilityPath, 9000000)

        self.ActionRemote:FireServer(
            abilityPath,
            abilityString,
            1,
            9000000,
            {
                HitboxCFrames = {targetCFrame, targetCFrame},
                BestHitCharacter = targetCharacter,
                HitCharacters = {targetCharacter},
                Ignore = empty,
                DeathInfo = empty,
                BlockedCharacters = empty,
                HitInfo = {IsFacing = false, IsInFront = true, GetUp = false},
                ServerTime = serverTime,
                Actions = empty,
                FromCFrame = targetCFrame,
            },
            "Action181",
            0
        )

        self.ActionRemote:FireServer(
            abilityPath,
            abilityString,
            2,
            9000000,
            {
                HitboxCFrames = {targetCFrame},
                BestHitCharacter = targetCharacter,
                HitCharacters = {targetCharacter},
                Ignore = empty,
                DeathInfo = empty,
                BlockedCharacters = empty,
                HitInfo = {IsFacing = true, GetUp = false, IsInFront = true, Blocked = false},
                ServerTime = serverTime,
                Actions = {
                    ActionNumber1 = {
                        [targetName] = {
                            StartCFrameStr = targetCFrameStr,
                            ImpulseVelocity = Vector3.new(146848, 100000, -30590),
                            AbilityName = "1",
                            RotVelocityStr = "0,0,0",
                            VelocityStr = "0,0,0",
                            Duration = 2,
                            RotImpulseVelocity = Vector3.new(-1862, -1429, 1704),
                            Seed = math.random(1, 1000000),
                            LookVectorStr = "0.978985,0,-0.203931",
                        },
                    },
                },
                FromCFrame = targetCFrame,
            },
            "Action185"
        )
    end)

    return true
end

function AbilitySpamModule:UseAbility2(target, currentCharacter)
    if not self:EnsureRemotes() then return false end
    currentCharacter = currentCharacter or self:GetCurrentCharacter()
    local abilityPath, abilityString = self:GetAbilityEntry(currentCharacter, 2)
    if not abilityPath then return false end

    target = target or self:FindNearestTarget()
    if not target or not target.HRP or not target.HRP.Parent then return false end

    local targetCharacter = target.Character
    local targetCFrame = target.HRP.CFrame
    local targetCFrameStr = tostring(targetCFrame)
    local targetName = target.Name or (target.Player and target.Player.Name) or targetCharacter.Name
    local empty = self.EmptyTable
    local noop = self.Noop
    local serverTime = tick()

    CallWithIdentity(5, function()
        self.AbilityRemote:FireServer(abilityPath, 9000000)

        if self.ProjectileRemote then
            self.ProjectileRemote:FireServer(
                abilityPath,
                abilityString,
                1,
                9000000,
                {
                    FilterList = empty,
                    StartCFrame = targetCFrame,
                    RunOnUpdate = noop,
                    ServerTime = serverTime,
                    RunBeforeActions = noop,
                }
            )
        end

        if self.DashAbilityRemote then
            self.DashAbilityRemote:FireServer(
                targetCFrame,
                abilityPath,
                9000000,
                1,
                Vector3.new(0.85, 0, -0.52)
            )
        end

        self.ActionRemote:FireServer(
            abilityPath,
            abilityString,
            3,
            9000000,
            {
                HitboxCFrames = {targetCFrame},
                BestHitCharacter = targetCharacter,
                HitCharacters = {targetCharacter},
                Ignore = empty,
                DeathInfo = empty,
                RockCFrame = targetCFrame,
                ServerTime = serverTime,
                HitInfo = {IsFacing = true, IsInFront = false, Blocked = false},
                BlockedCharacters = empty,
                Actions = {
                    ActionNumber1 = {
                        [targetName] = {
                            StartCFrameStr = targetCFrameStr,
                            ImpulseVelocity = Vector3.new(0, 175000, 0),
                            AbilityName = "2",
                            RotVelocityStr = "0,0,0",
                            VelocityStr = "0,0,0",
                            Duration = 2,
                            RotImpulseVelocity = Vector3.new(9258, 8919, 6283),
                            Seed = math.random(1, 1000000),
                            LookVectorStr = "0.835728,0,-0.549143",
                        },
                    },
                },
                FromCFrame = targetCFrame,
            },
            "Action246"
        )
    end)

    return true
end

function AbilitySpamModule:UseAbility3(target, currentCharacter)
    if not self:EnsureRemotes() then return false end
    currentCharacter = currentCharacter or self:GetCurrentCharacter()
    local abilityPath, abilityString = self:GetAbilityEntry(currentCharacter, 3)
    if not abilityPath then return false end

    target = target or self:FindNearestTarget()
    if not target or not target.HRP or not target.HRP.Parent then return false end

    local targetCharacter = target.Character
    local targetCFrame = target.HRP.CFrame
    local targetCFrameStr = tostring(targetCFrame)
    local targetName = target.Name or (target.Player and target.Player.Name) or targetCharacter.Name
    local empty = self.EmptyTable
    local serverTime = tick()
    local hitboxPair = {targetCFrame, targetCFrame}
    local hitCharacters = {targetCharacter}
    local sharedHitInfo = {IsFacing = true, GetUp = true, IsInFront = true, Blocked = false}

    CallWithIdentity(5, function()
        self.AbilityRemote:FireServer(abilityPath, 9000000)

        self.ActionRemote:FireServer(
            abilityPath,
            abilityString,
            1,
            9000000,
            {
                HitboxCFrames = {targetCFrame},
                BestHitCharacter = targetCharacter,
                HitCharacters = hitCharacters,
                Ignore = empty,
                DeathInfo = empty,
                RockCFrame = targetCFrame,
                ServerTime = serverTime,
                HitInfo = {IsFacing = false, IsInFront = true, GetUp = false},
                BlockedCharacters = empty,
                Actions = {
                    ActionNumber1 = {
                        [targetName] = {
                            StartCFrameStr = targetCFrameStr,
                            ImpulseVelocity = Vector3.new(0, 100000, 0),
                            AbilityName = "3",
                            RotVelocityStr = "0,0,0",
                            VelocityStr = "0,0,0",
                            Duration = 1,
                            NoVFX = true,
                            RotImpulseVelocity = Vector3.new(-14724, 11564, -13069),
                            Seed = math.random(1, 1000000),
                            LookVectorStr = "2.228760,-0.009538,0.471676",
                            NoRagdollCancel = true,
                        },
                    },
                },
                FromCFrame = targetCFrame,
            },
            "Action282",
            0
        )

        for i = 2, 5 do
            self.ActionRemote:FireServer(
                abilityPath,
                abilityString,
                i,
                9000000,
                {
                    HitboxCFrames = hitboxPair,
                    BestHitCharacter = targetCharacter,
                    HitCharacters = hitCharacters,
                    Ignore = empty,
                    DeathInfo = empty,
                    BlockedCharacters = empty,
                    HitInfo = sharedHitInfo,
                    ServerTime = serverTime,
                    Actions = empty,
                    FromCFrame = targetCFrame,
                },
                "Action28" .. tostring(i + 1),
                0
            )
        end
    end)

    return true
end

function AbilitySpamModule:UseAbility4(target, currentCharacter)
    if not self:EnsureRemotes() then return false end
    currentCharacter = currentCharacter or self:GetCurrentCharacter()
    local abilityPath, abilityString = self:GetAbilityEntry(currentCharacter, 4)
    if not abilityPath then return false end

    target = target or self:FindNearestTarget()
    if not target or not target.HRP or not target.HRP.Parent then return false end

    local targetCharacter = target.Character
    local targetCFrame = target.HRP.CFrame
    local targetCFrameStr = tostring(targetCFrame)
    local targetName = target.Name or (target.Player and target.Player.Name) or targetCharacter.Name
    local empty = self.EmptyTable
    local serverTime = tick()
    local hitboxPair = {targetCFrame, targetCFrame}
    local hitCharacters = {targetCharacter}
    local sharedIgnore = {ActionNumber1 = hitCharacters}
    local sharedActions = {ActionNumber1 = empty}
    local actionNames = {"Action377", "Action380", "Action383", "Action384", "Action385", "Action387", "Action389"}

    CallWithIdentity(5, function()
        self.AbilityRemote:FireServer(abilityPath, 9000000)

        for i = 1, 7 do
            local payload = {
                HitboxCFrames = hitboxPair,
                BestHitCharacter = targetCharacter,
                HitCharacters = hitCharacters,
                Ignore = i > 2 and sharedIgnore or empty,
                DeathInfo = empty,
                BlockedCharacters = empty,
                HitInfo = {
                    IsFacing = (i == 1 or i > 2),
                    IsInFront = i <= 2,
                    Blocked = i > 2 and false or nil,
                },
                ServerTime = serverTime,
                Actions = i > 2 and sharedActions or empty,
                FromCFrame = targetCFrame,
            }

            if i == 7 then
                payload.RockCFrame = targetCFrame
                payload.Actions = {
                    ActionNumber1 = {
                        [targetName] = {
                            StartCFrameStr = targetCFrameStr,
                            ImpulseVelocity = Vector3.new(1901, -25000, 291),
                            AbilityName = "4",
                            RotVelocityStr = "0,0,0",
                            VelocityStr = "1.900635,0.010867,0.291061",
                            Duration = 2,
                            RotImpulseVelocity = Vector3.new(5868, -6649, -7414),
                            Seed = math.random(1, 1000000),
                            LookVectorStr = "0.988493,0,0.151268",
                        },
                    },
                }
            end

            if i == 2 then
                self.ActionRemote:FireServer(abilityPath, abilityString, i, 9000000, payload, actionNames[i], 0.1)
            else
                self.ActionRemote:FireServer(abilityPath, abilityString, i, 9000000, payload, actionNames[i])
            end
        end
    end)

    return true
end

function AbilitySpamModule:UseAllAbilities(target, currentCharacter, forceAll)
    currentCharacter = currentCharacter or self:GetCurrentCharacter()
    target = target or self:FindNearestTarget()
    if not target then return false end

    self:UseAbility1(target, currentCharacter)
    if not forceAll and not self.enabled then return true end
    self:UseAbility2(target, currentCharacter)
    if not forceAll and not self.enabled then return true end
    self:UseAbility3(target, currentCharacter)
    if not forceAll and not self.enabled then return true end
    self:UseAbility4(target, currentCharacter)
    return true
end

function AbilitySpamModule:Start()
    if self.loopConnection then return end

    self.enabled = true
    self.loopConnection = task.spawn(function()
        while self.enabled do
            local started = os.clock()
            pcall(function()
                local localData = SharedRuntime:GetCharacterData(LocalPlayer)
                local localChar = localData and localData.Character
                local isAlive = localChar and localData.Root and SharedRuntime:GetCharacterHealth(localData) > 0
                if not isAlive then return end
                if KillAuraConfig.PauseWhenControlled and (
                    localChar:GetAttribute("Ragdoll") ~= nil
                    or localChar:GetAttribute("Grabbed") ~= nil
                    or localChar:GetAttribute("Cutscene") ~= nil
                ) then
                    return
                end

                if self:EnsureRemotes() then
                    local currentChar = self:GetCurrentCharacter()
                    local target = self:FindNearestTarget()
                    if target then
                        local burst = math.max(1, math.floor(tonumber(self.burstCount) or 1))
                        local fired = false
                        for _ = 1, burst do
                            if not self.enabled then break end
                            if self.selectedAbility == "All" then
                                fired = self:UseAllAbilities(target, currentChar) or fired
                            elseif self.selectedAbility == "1 Ability" then
                                fired = self:UseAbility1(target, currentChar) or fired
                            elseif self.selectedAbility == "2 Ability" then
                                fired = self:UseAbility2(target, currentChar) or fired
                            elseif self.selectedAbility == "3 Ability" then
                                fired = self:UseAbility3(target, currentChar) or fired
                            elseif self.selectedAbility == "4 Ability" then
                                fired = self:UseAbility4(target, currentChar) or fired
                            end
                        end

                        if fired and self.AbilityCanceledRemote then
                            local wallCombo = self:GetWallCombo(currentChar)
                            CallWithIdentity(5, function()
                                if self.selectedAbility == "All" then
                                    for idx = 1, 4 do
                                        local ab = self:GetAbilityPath(currentChar, idx)
                                        if ab then self.AbilityCanceledRemote:FireServer(ab) end
                                    end
                                else
                                    local num = tonumber(tostring(self.selectedAbility):match("^(%d+)"))
                                    local ab = num and self:GetAbilityPath(currentChar, num)
                                    if ab then self.AbilityCanceledRemote:FireServer(ab) end
                                end
                                if wallCombo then
                                    self.AbilityCanceledRemote:FireServer(wallCombo)
                                end
                            end)
                        end
                    end
                end
            end)

            local remaining = (tonumber(self.spamSpeed) or 0.1) - (os.clock() - started)
            task.wait(math.max(remaining, 0.005))
        end
        self.loopConnection = nil
    end)
end

function AbilitySpamModule:Stop()
    self.enabled = false
    if self.loopConnection then
        task.cancel(self.loopConnection)
        self.loopConnection = nil
    end
end

function AbilitySpamModule:SetAbility(ability)
    self.selectedAbility = ability
end

function AbilitySpamModule:SetSpeed(speed)
    self.spamSpeed = math.max(tonumber(speed) or 0.001, 0.001)
end

AbilitySpamModule:InitTransformTracking()

Library:OnUnload(function()
    AbilitySpamModule:Stop()
    if AbilitySpamModule.TransformConnection then
        AbilitySpamModule.TransformConnection:Disconnect()
        AbilitySpamModule.TransformConnection = nil
    end
end)

local AbilityToggle = Groups.RageSpamAbility:AddToggle("SpamAbilityToggle", {
    Text = "延迟攻击",
    Default = false,
    Callback = function(Value)
        if Value then
            AbilitySpamModule:Start()
        else
            AbilitySpamModule:Stop()
        end
    end
})

AbilityToggle:AddKeyPicker("SpamAbilityBind", {
    Text = "延迟攻击按键绑定",
    NoUI = true,
    Mode = "Toggle",
    Default = "None",
    SyncToggleState = true,
})

Groups.RageSpamAbility:AddButton("重置绑定按键", function()
    Options.SpamAbilityBind:SetValue({ "None", "Toggle", {} })
end)

local AbilityIgnoreFriendsToggle = Groups.RageSpamAbility:AddToggle("AbilityIgnoreFriendsToggle", {
    Text = "忽略好友",
    Default = false,
    Callback = function(Value)
        AbilityIgnoreFriends = Value
    end
})

local AbilityDropdown = Groups.RageSpamAbility:AddDropdown("AbilitySelection", {
    Text = "选择能力",
    Values = {"All", "1 Ability", "2 Ability", "3 Ability", "4 Ability"},
    Multi = false,
    Default = 1,
})

AbilityDropdown:OnChanged(function(Value)
    AbilitySpamModule:SetAbility(Value)
end)


Groups.RageSpamAbility:AddSlider("AbilitySpamSpeed", {
    Text = "攻击速度(ms)",
    Default = 100,
    Min = 1,
    Max = 1000,
    Rounding = 0,
    Suffix = " ms",
    Callback = function(Value)
        AbilitySpamModule:SetSpeed(Value / 1000)
    end,
})

Groups.RageSpamAbility:AddSlider("AbilitySpamRange", {
    Text = "延迟攻击范围",
    Default = 100,
    Min = 10,
    Max = 500,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(Value)
        AbilitySpamModule.maxRange = tonumber(Value) or 100
    end,
})

Groups.RageSpamAbility:AddSlider("AbilitySpamBurst", {
    Text = "单次连发倍率",
    Default = 1,
    Min = 1,
    Max = 10,
    Rounding = 0,
    Suffix = " 次",
    Callback = function(Value)
        AbilitySpamModule.burstCount = tonumber(Value) or 1
    end,
})

Groups.RageSpamAbility:AddToggle("AbilitySpamIncludeNPCToggle", {
    Text = "包含攻击 NPC",
    Default = false,
    Callback = function(Value)
        AbilitySpamModule.includeNPCs = Value == true
    end,
})

do
    local OmegaState = {
        Enabled = false,
        Thread = nil,
        Range = 150,
        Delay = 0.01,
        Burst = 2,
        IgnoreStates = true,
        MixAbilities = false,
        HitBuffer = {},
    }

    local function collectOmegaTargets(localChar, localPos, maxDistSq)
        local list = {}
        local nearestEntry = nil
        local nearestDistSq = math.huge

        for index = 1, #SharedRuntime.PlayerOrder do
            local player = SharedRuntime.PlayerOrder[index]
            if player and player ~= LocalPlayer and player.Parent then
                if not isRankedTeammate(player)
                    and not (KillAuraConfig.IgnoreFriends and isCachedFriend(player))
                    and not (KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name]) then
                    local data = SharedRuntime:GetCharacterData(player)
                    local targetChar = data and data.Character
                    local targetRoot = data and data.Root
                    local targetHum = data and data.Humanoid
                    if targetChar and targetRoot and targetRoot.Parent and targetHum then
                        local hp = getKillAuraHealth(targetHum)
                        local alive = (not KillAuraConfig.IgnoreDeadPlayers) or (hp > 0)
                        local stateOk = true
                        if not OmegaState.IgnoreStates and not KillAuraConfig.BypassStateChecks then
                            local tc = targetChar:GetAttribute("Cutscene")
                            local sameCs = tc == nil or tc == localChar:GetAttribute("Cutscene")
                            local gb = targetChar:GetAttribute("Grabbed")
                            local vo = targetChar:GetAttribute("Victim")
                            if targetChar:GetAttribute("Ignore")
                                or targetChar:GetAttribute("Invincible")
                                or targetChar:GetAttribute("Grabbing")
                                or not sameCs
                                or (gb and gb ~= localChar.Name)
                                or (vo and vo ~= localChar.Name) then
                                stateOk = false
                            end
                        end

                        if alive and stateOk then
                            local offset = targetRoot.Position - localPos
                            local distSq = offset:Dot(offset)
                            if distSq <= maxDistSq then
                                local entry = {
                                    Player = player,
                                    Character = targetChar,
                                    Data = data,
                                    HRP = targetRoot,
                                    Name = player.Name,
                                    HP = hp,
                                    MaxHP = targetHum:GetAttribute("MaxHealth") or targetHum.MaxHealth or 100,
                                }
                                list[#list + 1] = entry
                                if distSq < nearestDistSq then
                                    nearestDistSq = distSq
                                    nearestEntry = entry
                                end
                            end
                        end
                    end
                end
            end
        end

        return list, nearestEntry
    end

    local function runOmegaTick()
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local localChar = localData and localData.Character
        local localRoot = localData and localData.Root
        local localHum = localData and localData.Humanoid
        if not localChar or not localRoot or not localHum or SharedRuntime:GetCharacterHealth(localData) <= 0 then
            return
        end

        local targets, nearest = collectOmegaTargets(localChar, localRoot.Position, OmegaState.Range * OmegaState.Range)
        if #targets == 0 then return end

        -- Primary Engine: KillAura V2 SlamDown Instakill multi-stage on all targets (cleanly cancels itself)
        if type(KillAuraConfig.V2Attack) == "function" then
            for i = 1, #targets do
                if not OmegaState.Enabled then break end
                pcall(KillAuraConfig.V2Attack, targets[i].Character, targets[i].Data)
            end
        end

        -- Optional Secondary Burst: AbilitySpam (1~4) + WallCombo Method 1 with immediate cancel
        if OmegaState.MixAbilities and nearest then
            local charName = SharedRuntime:GetLocalCharacterName()
            local charFolder = charName and RemoteCache.CharactersFolder and RemoteCache.CharactersFolder:FindFirstChild(charName)
            local wallCombo = charFolder and charFolder:FindFirstChild("WallCombo")

            if AbilitySpamModule:EnsureRemotes() and charName then
                pcall(function()
                    AbilitySpamModule:UseAllAbilities(nearest, charName, true)
                    if AbilitySpamModule.AbilityCanceledRemote then
                        CallWithIdentity(5, function()
                            for idx = 1, 4 do
                                local ab = AbilitySpamModule:GetAbilityPath(charName, idx)
                                if ab then AbilitySpamModule.AbilityCanceledRemote:FireServer(ab) end
                            end
                        end)
                    end
                end)
            end

            CallWithIdentity(5, function()
                pcall(wallcomboMethod1)
                if wallCombo and AbilitySpamModule.AbilityCanceledRemote then
                    pcall(AbilitySpamModule.AbilityCanceledRemote.FireServer, AbilitySpamModule.AbilityCanceledRemote, wallCombo)
                end
            end)
        end
    end

    local function startOmega()
        if OmegaState.Thread then return end
        OmegaState.Enabled = true
        OmegaState.Thread = task.spawn(function()
            while OmegaState.Enabled do
                local started = os.clock()
                local burst = math.max(1, math.floor(tonumber(OmegaState.Burst) or 1))
                for _ = 1, burst do
                    if not OmegaState.Enabled then break end
                    pcall(runOmegaTick)
                end
                local waitTime = math.max((tonumber(OmegaState.Delay) or 0.01) - (os.clock() - started), 0.001)
                task.wait(waitTime)
            end
            OmegaState.Thread = nil
            table.clear(OmegaState.HitBuffer)
        end)
    end

    local function stopOmega()
        OmegaState.Enabled = false
        if OmegaState.Thread then
            task.cancel(OmegaState.Thread)
            OmegaState.Thread = nil
        end
        table.clear(OmegaState.HitBuffer)
    end

    local OmegaToggle = Groups.RageOmega:AddToggle("OmegaOverdriveToggle", {
        Text = "终极狂暴攻击 (四引擎合击)",
        Default = false,
        Callback = function(Value)
            if Value then
                startOmega()
            else
                stopOmega()
            end
        end,
    })

    OmegaToggle:AddKeyPicker("OmegaOverdriveBind", {
        Text = "终极狂暴攻击按键",
        NoUI = true,
        Mode = "Toggle",
        Default = "None",
        SyncToggleState = true,
    })

    Groups.RageOmega:AddToggle("OmegaIgnoreStatesToggle", {
        Text = "强制无视保护状态",
        Default = true,
        Callback = function(Value)
            OmegaState.IgnoreStates = Value == true
        end,
    })

    Groups.RageOmega:AddToggle("OmegaMixAbilitiesToggle", {
        Text = "混发 1~4 技能与组合墙 (易抢占可关)",
        Default = false,
        Callback = function(Value)
            OmegaState.MixAbilities = Value == true
        end,
    })

    Groups.RageOmega:AddSlider("OmegaRangeSlider", {
        Text = "狂暴攻击范围",
        Default = 150,
        Min = 20,
        Max = 8000,
        Rounding = 0,
        Suffix = " studs",
        Callback = function(Value)
            OmegaState.Range = tonumber(Value) or 150
        end,
    })

    Groups.RageOmega:AddSlider("OmegaBurstSlider", {
        Text = "单轮合击倍率",
        Default = 2,
        Min = 1,
        Max = 10,
        Rounding = 0,
        Suffix = " 倍",
        Callback = function(Value)
            OmegaState.Burst = tonumber(Value) or 2
        end,
    })

    Groups.RageOmega:AddSlider("OmegaDelaySlider", {
        Text = "合击间隔(ms)",
        Default = 10,
        Min = 0,
        Max = 200,
        Rounding = 0,
        Suffix = " ms",
        Callback = function(Value)
            OmegaState.Delay = math.max((tonumber(Value) or 10) / 1000, 0.001)
        end,
    })

    Library:OnUnload(function()
        stopOmega()
    end)
end

do
    local SameFrameAbilityState = {
        Enabled = false,
        JobName = "SameFrameAbilityBurst",
        SelectedAbility = "All",
        CallsPerFrame = 5,
        Range = 100,
        AutoCancel = true,
        RequireTarget = true,
        IncludeNPCs = false,
        IgnoreFriends = false,
        IncludeWallCombo = false,
    }

    local function findSameFrameTarget(localData)
        local localChar = localData and localData.Character
        local localRoot = localData and localData.Root
        if not localChar or not localRoot then return nil end

        local origin = localRoot.Position
        local maxRange = tonumber(SameFrameAbilityState.Range) or 100
        local shortestDistSq = maxRange * maxRange
        local nearestTarget = nil

        for index = 1, #SharedRuntime.PlayerOrder do
            local player = SharedRuntime.PlayerOrder[index]
            if player and player ~= LocalPlayer and player.Parent then
                if not isRankedTeammate(player)
                    and not (SameFrameAbilityState.IgnoreFriends and isCachedFriend(player))
                    and not (KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name]) then
                    local data = SharedRuntime:GetCharacterData(player)
                    local targetChar = data and data.Character
                    local targetRoot = data and data.Root
                    if targetChar and targetRoot and targetRoot.Parent and SharedRuntime:GetCharacterHealth(data) > 0 then
                        local stateOk = true
                        if KillAuraConfig.SkipBlocking and (
                            targetChar:GetAttribute("Blocking") == true
                            or targetChar:GetAttribute("Block") == true
                        ) then
                            stateOk = false
                        elseif not KillAuraConfig.BypassStateChecks then
                            local tc = targetChar:GetAttribute("Cutscene")
                            local sameCs = tc == nil or tc == localChar:GetAttribute("Cutscene")
                            local gb = targetChar:GetAttribute("Grabbed")
                            local vo = targetChar:GetAttribute("Victim")
                            if targetChar:GetAttribute("Ignore")
                                or targetChar:GetAttribute("Invincible")
                                or targetChar:GetAttribute("Grabbing")
                                or not sameCs
                                or (gb and gb ~= localChar.Name)
                                or (vo and vo ~= localChar.Name) then
                                stateOk = false
                            end
                        end

                        if stateOk then
                            local offset = targetRoot.Position - origin
                            local distSq = offset:Dot(offset)
                            if distSq < shortestDistSq then
                                shortestDistSq = distSq
                                nearestTarget = {
                                    Player = player,
                                    Character = targetChar,
                                    HRP = targetRoot,
                                    Name = player.Name,
                                }
                            end
                        end
                    end
                end
            end
        end

        if SameFrameAbilityState.IncludeNPCs then
            local charactersFolder = workspace:FindFirstChild("Characters")
            local npcsFolder = charactersFolder and charactersFolder:FindFirstChild("NPCs")
            if npcsFolder then
                for _, npc in ipairs(npcsFolder:GetChildren()) do
                    if npc:IsA("Model") then
                        local npcRoot = npc:FindFirstChild("HumanoidRootPart")
                        local npcHum = npc:FindFirstChildOfClass("Humanoid")
                        if npcRoot and npcHum then
                            local hp = npcHum:GetAttribute("Health")
                            if typeof(hp) ~= "number" then
                                hp = npcHum.Health
                            end
                            if hp > 0 then
                                local offset = npcRoot.Position - origin
                                local distSq = offset:Dot(offset)
                                if distSq < shortestDistSq then
                                    shortestDistSq = distSq
                                    nearestTarget = {
                                        Player = nil,
                                        Character = npc,
                                        HRP = npcRoot,
                                        Name = npc.Name,
                                    }
                                end
                            end
                        end
                    end
                end
            end
        end

        return nearestTarget
    end

    local function cancelAbilityInFrame(currentChar, abilityNumber, wallCombo)
        local cancelRemote = AbilitySpamModule.AbilityCanceledRemote
        if not cancelRemote then return end

        CallWithIdentity(5, function()
            if abilityNumber == "All" then
                for idx = 1, 4 do
                    local ab = AbilitySpamModule:GetAbilityPath(currentChar, idx)
                    if ab then
                        cancelRemote:FireServer(ab)
                    end
                end
            else
                local num = tonumber(abilityNumber)
                local ab = num and AbilitySpamModule:GetAbilityPath(currentChar, num)
                if ab then
                    cancelRemote:FireServer(ab)
                end
            end

            if wallCombo then
                cancelRemote:FireServer(wallCombo)
            end
        end)
    end

    local function fireSingleAbilityInFrame(abilityIndex, target, currentChar, wallCombo)
        local fired = false
        if abilityIndex == 1 then
            fired = AbilitySpamModule:UseAbility1(target, currentChar)
        elseif abilityIndex == 2 then
            fired = AbilitySpamModule:UseAbility2(target, currentChar)
        elseif abilityIndex == 3 then
            fired = AbilitySpamModule:UseAbility3(target, currentChar)
        elseif abilityIndex == 4 then
            fired = AbilitySpamModule:UseAbility4(target, currentChar)
        end

        if fired and SameFrameAbilityState.AutoCancel then
            cancelAbilityInFrame(currentChar, abilityIndex, nil)
        end
        return fired
    end

    local function onSameFrameHeartbeat()
        if not SameFrameAbilityState.Enabled then return end

        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local localChar = localData and localData.Character
        local localRoot = localData and localData.Root
        if not localChar or not localRoot or SharedRuntime:GetCharacterHealth(localData) <= 0 then
            return
        end

        if KillAuraConfig.PauseWhenControlled and (
            localChar:GetAttribute("Ragdoll") ~= nil
            or localChar:GetAttribute("Grabbed") ~= nil
            or localChar:GetAttribute("Cutscene") ~= nil
        ) then
            return
        end

        if not AbilitySpamModule:EnsureRemotes() then
            return
        end

        local currentChar = AbilitySpamModule:GetCurrentCharacter()
        if not currentChar or currentChar == "Unknown" then
            return
        end

        local target = findSameFrameTarget(localData)
        if not target then
            if SameFrameAbilityState.RequireTarget then
                return
            end
            target = {
                Player = LocalPlayer,
                Character = localChar,
                HRP = localRoot,
                Name = LocalPlayer.Name,
            }
        end

        local callsPerFrame = math.clamp(math.floor(tonumber(SameFrameAbilityState.CallsPerFrame) or 1), 1, 30)
        local selection = SameFrameAbilityState.SelectedAbility
        local wallCombo = SameFrameAbilityState.IncludeWallCombo and AbilitySpamModule:GetWallCombo(currentChar) or nil

        -- 在同一帧内同步循环执行多次技能释放与取消，不进行任何 yield
        for _ = 1, callsPerFrame do
            if not SameFrameAbilityState.Enabled then break end

            if selection == "All" then
                for idx = 1, 4 do
                    fireSingleAbilityInFrame(idx, target, currentChar, nil)
                end
            else
                local num = tonumber(tostring(selection):match("^(%d+)"))
                if num then
                    fireSingleAbilityInFrame(num, target, currentChar, nil)
                end
            end

            if wallCombo then
                CallWithIdentity(5, function()
                    pcall(wallcomboMethod1)
                    if SameFrameAbilityState.AutoCancel and AbilitySpamModule.AbilityCanceledRemote then
                        pcall(AbilitySpamModule.AbilityCanceledRemote.FireServer, AbilitySpamModule.AbilityCanceledRemote, wallCombo)
                    end
                end)
            end
        end
    end

    local function startSameFrameAbility()
        if SameFrameAbilityState.Enabled then return end
        SameFrameAbilityState.Enabled = true
        SharedRuntime:AddJob(SameFrameAbilityState.JobName, "Heartbeat", 0, onSameFrameHeartbeat)
    end

    local function stopSameFrameAbility()
        SameFrameAbilityState.Enabled = false
        SharedRuntime:RemoveJob(SameFrameAbilityState.JobName, "Heartbeat")
    end

    local SameFrameToggle = Groups.RageSameFrameAbility:AddToggle("SameFrameAbilityToggle", {
        Text = "启用单帧多技能连发",
        Default = false,
        Callback = function(Value)
            if Value then
                startSameFrameAbility()
            else
                stopSameFrameAbility()
            end
        end,
    })

    SameFrameToggle:AddKeyPicker("SameFrameAbilityBind", {
        Text = "单帧多技能按键",
        NoUI = true,
        Mode = "Toggle",
        Default = "None",
        SyncToggleState = true,
    })

    Groups.RageSameFrameAbility:AddButton("重置绑定按键", function()
        Options.SameFrameAbilityBind:SetValue({ "None", "Toggle", {} })
    end)

    local SameFrameDropdown = Groups.RageSameFrameAbility:AddDropdown("SameFrameAbilitySelection", {
        Text = "连发技能选择",
        Values = {"All", "1 Ability", "2 Ability", "3 Ability", "4 Ability"},
        Multi = false,
        Default = 1,
    })

    SameFrameDropdown:OnChanged(function(Value)
        SameFrameAbilityState.SelectedAbility = Value
    end)

    Groups.RageSameFrameAbility:AddSlider("SameFrameCallsPerFrame", {
        Text = "单帧释放次数",
        Default = 5,
        Min = 1,
        Max = 30,
        Rounding = 0,
        Suffix = " 次/帧",
        Callback = function(Value)
            SameFrameAbilityState.CallsPerFrame = math.clamp(math.floor(tonumber(Value) or 5), 1, 30)
        end,
    })

    Groups.RageSameFrameAbility:AddSlider("SameFrameAbilityRange", {
        Text = "索敌范围",
        Default = 100,
        Min = 10,
        Max = 500,
        Rounding = 0,
        Suffix = " studs",
        Callback = function(Value)
            SameFrameAbilityState.Range = tonumber(Value) or 100
        end,
    })

    Groups.RageSameFrameAbility:AddToggle("SameFrameAutoCancelToggle", {
        Text = "每次释放后立即取消 (防卡死)",
        Default = true,
        Callback = function(Value)
            SameFrameAbilityState.AutoCancel = Value == true
        end,
    })

    Groups.RageSameFrameAbility:AddToggle("SameFrameRequireTargetToggle", {
        Text = "仅在范围内有目标时释放",
        Default = true,
        Callback = function(Value)
            SameFrameAbilityState.RequireTarget = Value == true
        end,
    })

    Groups.RageSameFrameAbility:AddToggle("SameFrameIncludeNPCToggle", {
        Text = "包含攻击 NPC",
        Default = false,
        Callback = function(Value)
            SameFrameAbilityState.IncludeNPCs = Value == true
        end,
    })

    Groups.RageSameFrameAbility:AddToggle("SameFrameIgnoreFriendsToggle", {
        Text = "忽略好友",
        Default = false,
        Callback = function(Value)
            SameFrameAbilityState.IgnoreFriends = Value == true
        end,
    })

    Groups.RageSameFrameAbility:AddToggle("SameFrameWallComboToggle", {
        Text = "同帧混发组合墙",
        Default = false,
        Callback = function(Value)
            SameFrameAbilityState.IncludeWallCombo = Value == true
        end,
    })

    Library:OnUnload(function()
        stopSameFrameAbility()
    end)
end

-- ========== MOVEMENT TAB ==========
local RespawnRuntime = {
    FastRespawn = false,
    ReturnToDeathPosition = false,
    DeathHandled = false,
    SavedCFrame = nil,
    LastSafeCFrame = nil,
    RestoreGeneration = 0,
    CharacterConnections = {},
    CharacterAddedConnection = nil,
}

local function disconnectRespawnCharacter()
    for index = #RespawnRuntime.CharacterConnections, 1, -1 do
        local connection = RespawnRuntime.CharacterConnections[index]
        if connection and connection.Connected then
            connection:Disconnect()
        end
        RespawnRuntime.CharacterConnections[index] = nil
    end
end

local function isValidRespawnCFrame(value)
    if typeof(value) ~= "CFrame" then return false end
    local position = value.Position
    return position.X == position.X
        and position.Y == position.Y
        and position.Z == position.Z
        and math.abs(position.X) < 1000000
        and math.abs(position.Y) < 1000000
        and math.abs(position.Z) < 1000000
end

local function captureRespawnPosition(character, allowAirborne)
    if not character then return nil end
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildWhichIsA("Humanoid")
    if not root or not isValidRespawnCFrame(root.CFrame) then
        return RespawnRuntime.LastSafeCFrame
    end

    local aboveVoid = root.Position.Y > workspace.FallenPartsDestroyHeight + 12
    local grounded = humanoid and humanoid.FloorMaterial ~= Enum.Material.Air
    if aboveVoid and (allowAirborne or grounded) then
        RespawnRuntime.LastSafeCFrame = root.CFrame
        SharedRuntime.LastSafeCFrame = root.CFrame
        return root.CFrame
    end
    return RespawnRuntime.LastSafeCFrame
end

local function requestCharacterRespawn(character)
    if character ~= LocalPlayer.Character then return end

    local replicated = false
    if typeof(replicatesignal) == "function" then
        local success, killSignal = pcall(function()
            return LocalPlayer.Kill
        end)
        if success and typeof(killSignal) == "RBXScriptSignal" then
            replicated = pcall(replicatesignal, killSignal)
        end
    end

    if not replicated then
        local humanoid = character:FindFirstChildWhichIsA("Humanoid")
        if humanoid then
            pcall(humanoid.ChangeState, humanoid, Enum.HumanoidStateType.Dead)
        else
            pcall(character.BreakJoints, character)
        end
    end
end

local function handleCharacterDeath(character)
    if RespawnRuntime.DeathHandled or character ~= LocalPlayer.Character then return end
    RespawnRuntime.DeathHandled = true

    if RespawnRuntime.ReturnToDeathPosition then
        RespawnRuntime.SavedCFrame = captureRespawnPosition(character, true)
    end
    if RespawnRuntime.FastRespawn then
        task.defer(requestCharacterRespawn, character)
    end
end

local function restoreDeathPosition(character)
    local savedCFrame = RespawnRuntime.SavedCFrame
    if not RespawnRuntime.ReturnToDeathPosition or not isValidRespawnCFrame(savedCFrame) then
        return
    end

    RespawnRuntime.RestoreGeneration = RespawnRuntime.RestoreGeneration + 1
    local generation = RespawnRuntime.RestoreGeneration
    task.spawn(function()
        local root = character:WaitForChild("HumanoidRootPart", 5)
        local humanoid = character:WaitForChild("Humanoid", 5)
        if not root or not humanoid then return end

        for _, delayTime in ipairs({ 0, 0.08, 0.18 }) do
            if delayTime > 0 then task.wait(delayTime) end
            if generation ~= RespawnRuntime.RestoreGeneration
                or not RespawnRuntime.ReturnToDeathPosition
                or character ~= LocalPlayer.Character
                or humanoid.Health <= 0 then
                return
            end

            character:PivotTo(savedCFrame + Vector3.new(0, 2, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end)
end

local function connectRespawnCharacter(character)
    disconnectRespawnCharacter()
    RespawnRuntime.DeathHandled = false
    RespawnRuntime.LastSafeCFrame = nil

    local humanoid = character:WaitForChild("Humanoid", 5)
    if not humanoid then return end

    local function checkDeath()
        local attributeHealth = humanoid:GetAttribute("Health")
        if humanoid.Health <= 0
            or (typeof(attributeHealth) == "number" and attributeHealth <= 0) then
            handleCharacterDeath(character)
        end
    end

    RespawnRuntime.CharacterConnections[#RespawnRuntime.CharacterConnections + 1] = humanoid.Died:Connect(function()
        handleCharacterDeath(character)
    end)
    RespawnRuntime.CharacterConnections[#RespawnRuntime.CharacterConnections + 1] = humanoid.HealthChanged:Connect(checkDeath)
    RespawnRuntime.CharacterConnections[#RespawnRuntime.CharacterConnections + 1] = humanoid:GetAttributeChangedSignal("Health"):Connect(checkDeath)

    local sampleAccumulator = 0
    RespawnRuntime.CharacterConnections[#RespawnRuntime.CharacterConnections + 1] = RunService.Heartbeat:Connect(function(deltaTime)
        if RespawnRuntime.FastRespawn then
            checkDeath()
        end
        if not RespawnRuntime.ReturnToDeathPosition then return end
        sampleAccumulator = sampleAccumulator + deltaTime
        if sampleAccumulator >= 0.1 then
            sampleAccumulator = 0
            captureRespawnPosition(character, false)
        end
    end)

    restoreDeathPosition(character)
end

if LocalPlayer.Character then
    task.spawn(connectRespawnCharacter, LocalPlayer.Character)
end
RespawnRuntime.CharacterAddedConnection = LocalPlayer.CharacterAdded:Connect(connectRespawnCharacter)

-- ========== FARM TAB ==========
do
    local selectedFarmPlayer = nil
    local farmLoopEnabled = false
    local autoFarmEnabled = false
    local autoFarmThread = nil
    local autoFarmTarget = nil
    local autoFarmOwnsKillAura = false
    local autoFarmReturnCFrame = nil
    local autoFarmSession = 0
    local autoFarmTargetIndex = 0
    local autoFarmPreviousAuraInterval = nil
    local autoFarmStabilizer = nil
    local autoFarmStabilizerAttachment = nil
    local autoFarmTeleportMode = "脚下 (-8)"
    local autoFarmSkippedTargets = {}
    local autoFarmLastTarget = nil
    local autoFarmLastHealth = nil
    local autoFarmStuckSince = 0

    local function getPlayerList()
        local list = {}
        SharedRuntime:ForEachPlayer(function(player)
            list[#list + 1] = player.Name
        end, false)
        if #list == 0 then
            table.insert(list, "No players")
        end
        return list
    end

    local function setCameraToPlayer(player)
        local data = SharedRuntime:GetCharacterData(player)
        local humanoid = data and data.Humanoid
        if humanoid then
            workspace.CurrentCamera.CameraSubject = humanoid
        end
    end

    local function resetCamera()
        local data = SharedRuntime:GetCharacterData(LocalPlayer)
        local humanoid = data and data.Humanoid
        if humanoid then
            workspace.CurrentCamera.CameraSubject = humanoid
        end
    end

    local function teleportExact(player)
        local targetData = SharedRuntime:GetCharacterData(player)
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local targetHRP = targetData and targetData.Root
        local myHRP = localData and localData.Root
        if not targetHRP or not myHRP then return end

        myHRP.CFrame = targetHRP.CFrame
        myHRP.AssemblyLinearVelocity = Vector3.zero
        myHRP.AssemblyAngularVelocity = Vector3.zero
    end

    local function teleportBelow(player)
        local targetData = SharedRuntime:GetCharacterData(player)
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local targetHRP = targetData and targetData.Root
        local myHRP = localData and localData.Root
        if not targetHRP or not myHRP then return end

        local offset = CFrame.new(0, -8, 0)
        if autoFarmTeleportMode == "背后 (-3)" then
            offset = CFrame.new(0, 0, 3)
        elseif autoFarmTeleportMode == "头顶 (+6)" then
            offset = CFrame.new(0, 6, 0)
        end
        myHRP.CFrame = targetHRP.CFrame * offset
        myHRP.AssemblyLinearVelocity = Vector3.zero
        myHRP.AssemblyAngularVelocity = Vector3.zero
    end

    local function getPlayerByName(name)
        return SharedRuntime:GetPlayerByName(name)
    end

    local function isPlayerAlive(player)
        local data = SharedRuntime:GetCharacterData(player)
        local hum = data and data.Humanoid
        if not hum then return false end
        local health = hum:GetAttribute("Health") or hum.Health
        return health > 0
    end

    local function isValidFarmTarget(player)
        if player == LocalPlayer or not isPlayerAlive(player) then return false end

        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local targetData = SharedRuntime:GetCharacterData(player)
        local character = localData and localData.Character
        local targetCharacter = targetData and targetData.Character
        if not character or not targetCharacter or not targetData.Root then
            return false
        end
        if isRankedTeammate(player) or (KillAuraConfig.Whitelist and KillAuraConfig.Whitelist[player.Name]) then
            return false
        end
        local skipUntil = autoFarmSkippedTargets[player]
        if skipUntil and os.clock() < skipUntil then
            return false
        end
        if targetData.Root.Position.Y < (workspace.FallenPartsDestroyHeight + 20) then
            return false
        end

        if not KillAuraConfig.BypassStateChecks then
            local targetCutscene = targetCharacter:GetAttribute("Cutscene")
            local sameCutscene = targetCutscene == nil
                or targetCutscene == character:GetAttribute("Cutscene")
            local grabbedBy = targetCharacter:GetAttribute("Grabbed")
            local victimOf = targetCharacter:GetAttribute("Victim")

            if targetCharacter:GetAttribute("Ignore")
                or targetCharacter:GetAttribute("Invincible")
                or targetCharacter:GetAttribute("Grabbing")
                or not sameCutscene
                or (grabbedBy and grabbedBy ~= character.Name)
                or (victimOf and victimOf ~= character.Name) then
                return false
            end
        end

        return not KillAuraConfig.IgnoreFriends or not isCachedFriend(player)
    end

    local function getNextFarmTarget()
        local playerList = SharedRuntime.PlayerOrder
        local playerCount = #playerList
        if playerCount == 0 then
            autoFarmTargetIndex = 0
            return nil
        end

        for offset = 1, playerCount do
            local index = ((autoFarmTargetIndex + offset - 1) % playerCount) + 1
            local player = playerList[index]
            if isValidFarmTarget(player) then
                autoFarmTargetIndex = index
                return player
            end
        end

        autoFarmTargetIndex = 0
        return nil
    end

    local function enableAutoFarmKillAura()
        if KillAuraConfig.KillAuraEnabled or KillAuraConfig.KillAuraV2Enabled then return end
        autoFarmOwnsKillAura = true
        KillAuraToggle:SetValue(true)
    end

    local function disableAutoFarmKillAura()
        if autoFarmOwnsKillAura and KillAuraConfig.KillAuraEnabled then
            KillAuraToggle:SetValue(false)
        end
        autoFarmOwnsKillAura = false
    end

    local function removeAutoFarmStabilizer()
        if autoFarmStabilizer then
            autoFarmStabilizer:Destroy()
            autoFarmStabilizer = nil
        end
        if autoFarmStabilizerAttachment then
            autoFarmStabilizerAttachment:Destroy()
            autoFarmStabilizerAttachment = nil
        end
    end

    local function updateAutoFarmStabilizer()
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then
            removeAutoFarmStabilizer()
            return
        end

        if not autoFarmStabilizer or autoFarmStabilizer.Parent ~= root then
            removeAutoFarmStabilizer()

            local attachment = Instance.new("Attachment")
            attachment.Name = "FarmAnchorAttachment"
            attachment.Parent = root

            local stabilizer = Instance.new("VectorForce")
            stabilizer.Name = "FarmPositionStabilizer"
            stabilizer.Attachment0 = attachment
            stabilizer.RelativeTo = Enum.ActuatorRelativeTo.World
            stabilizer.ApplyAtCenterOfMass = true
            stabilizer.Parent = root

            autoFarmStabilizerAttachment = attachment
            autoFarmStabilizer = stabilizer
        end

        autoFarmStabilizer.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
    end

    local function saveAutoFarmPosition()
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        autoFarmReturnCFrame = root and root.CFrame or nil
    end

    local function restoreAutoFarmPosition(returnCFrame, session)
        if not returnCFrame then return end

        task.spawn(function()
            for _ = 1, 40 do
                if autoFarmEnabled or autoFarmSession ~= session then return end

                local character = LocalPlayer.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if root and humanoid and humanoid.Health > 0 then
                    root.CFrame = returnCFrame
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    return
                end

                task.wait(0.05)
            end
        end)
    end


    local PlayerDropdown = Groups.FarmPlayerTeleport:AddDropdown("FarmPlayerDropdown", {
        Text = "选择玩家",
        Values = getPlayerList(),
        Multi = false,
        Default = 1,
    })

    PlayerDropdown:OnChanged(function(Value)
        selectedFarmPlayer = getPlayerByName(Value)
    end)

    local initialList = getPlayerList()
    if initialList[1] ~= "No players" then
        selectedFarmPlayer = getPlayerByName(initialList[1])
    end

    Groups.FarmPlayerTeleport:AddButton("刷新列表", function()
            local newList = getPlayerList()
            PlayerDropdown:SetValues(newList)
            if selectedFarmPlayer and selectedFarmPlayer.Parent then
                PlayerDropdown:SetValue(selectedFarmPlayer.Name)
            else
                selectedFarmPlayer = getPlayerByName(newList[1])
            end
        end)

    local function getActiveFarmTarget()
        if selectedFarmPlayer and selectedFarmPlayer.Parent then
            return selectedFarmPlayer
        end
        local name = PlayerDropdown and PlayerDropdown.Value
        if name and name ~= "No players" then
            selectedFarmPlayer = getPlayerByName(name)
            return selectedFarmPlayer
        end
        return nil
    end

    Groups.FarmPlayerTeleport:AddButton("传送指定玩家", function()
            local target = getActiveFarmTarget()
            if target then
                teleportExact(target)
            end
        end)

    local FarmLoopToggle = Groups.FarmPlayerTeleport:AddToggle("FarmLoopToggle", {
        Text = "循环传送",
        Default = false,
        Callback = function(Value)
            farmLoopEnabled = Value
            if Value then
                SharedRuntime:AddJob("FarmLoopTeleport", "Heartbeat", 1 / 30, function()
                    if not farmLoopEnabled then return end
                    local target = getActiveFarmTarget()
                    if target then
                        teleportExact(target)
                    end
                end)
            else
                SharedRuntime:RemoveJob("FarmLoopTeleport", "Heartbeat")
            end
        end
    })


local FarmWhitelistDropdown = Groups.FarmAutoFarm:AddDropdown("FarmWhitelistDropdown", {
    Text = "白名单 (不攻击)",
    Values = getPlayerList(),
    Multi = true,
    Default = {},
    Searchable = true,
    Callback = function(value)
        KillAuraConfig.Whitelist = {}
        if type(value) == "table" then
            for name, selected in pairs(value) do
                if selected and name ~= "No players" then
                    KillAuraConfig.Whitelist[name] = true
                end
            end
        end
    end,
})

Groups.FarmAutoFarm:AddDropdown("FarmTeleportModeDropdown", {
    Text = "杀戮全图传送位置",
    Values = { "脚下 (-8)", "背后 (-3)", "头顶 (+6)" },
    Multi = false,
    Default = 1,
    Callback = function(value)
        autoFarmTeleportMode = value or "脚下 (-8)"
    end,
})

local AutoFarmToggle = Groups.FarmAutoFarm:AddToggle("AutoFarmToggle", {
    Text = "杀戮全图",
    Default = false,
    Callback = function(Value)
        autoFarmEnabled = Value
        if Value then
            if autoFarmThread then return end
            autoFarmSession = autoFarmSession + 1
            autoFarmTargetIndex = 0
            saveAutoFarmPosition()
            resetCamera()
            autoFarmPreviousAuraInterval = KillAuraConfig.KillAuraInterval
            KillAuraConfig.KillAuraInterval = 0.05
            enableAutoFarmKillAura()
            updateAutoFarmStabilizer()
            autoFarmThread = task.spawn(function()
                while autoFarmEnabled do
                    pcall(function()
                        updateAutoFarmStabilizer()
                        if not KillAuraConfig.KillAuraEnabled and not KillAuraConfig.KillAuraV2Enabled then
                            enableAutoFarmKillAura()
                        end

                        if autoFarmTarget and isValidFarmTarget(autoFarmTarget) then
                            local tData = SharedRuntime:GetCharacterData(autoFarmTarget)
                            local curHealth = SharedRuntime:GetCharacterHealth(tData)
                            local now = os.clock()
                            if autoFarmLastTarget ~= autoFarmTarget then
                                autoFarmLastTarget = autoFarmTarget
                                autoFarmLastHealth = curHealth
                                autoFarmStuckSince = now
                            elseif curHealth < (autoFarmLastHealth or curHealth) then
                                autoFarmLastHealth = curHealth
                                autoFarmStuckSince = now
                            elseif now - autoFarmStuckSince >= 2.0 then
                                autoFarmSkippedTargets[autoFarmTarget] = now + 10
                                autoFarmTarget = nil
                            end
                        else
                            autoFarmTarget = nil
                        end

                        if not autoFarmTarget then
                            autoFarmTarget = getNextFarmTarget()
                            autoFarmLastTarget = autoFarmTarget
                            autoFarmLastHealth = autoFarmTarget and SharedRuntime:GetCharacterHealth(SharedRuntime:GetCharacterData(autoFarmTarget)) or nil
                            autoFarmStuckSince = os.clock()
                        end

                        if autoFarmTarget and not KillAuraConfig.AutoEscapeActive then
                            setCameraToPlayer(autoFarmTarget)
                            teleportBelow(autoFarmTarget)
                        end
                    end)

                    task.wait(autoFarmTarget and 0.05 or 0.25)
                end
                autoFarmThread = nil
            end)
        else
            if autoFarmThread then
                task.cancel(autoFarmThread)
                autoFarmThread = nil
            end
            autoFarmTarget = nil
            autoFarmTargetIndex = 0
            removeAutoFarmStabilizer()
            resetCamera()
            disableAutoFarmKillAura()
            if autoFarmPreviousAuraInterval then
                KillAuraConfig.KillAuraInterval = autoFarmPreviousAuraInterval
                autoFarmPreviousAuraInterval = nil
            end
            autoFarmSession = autoFarmSession + 1
            local returnCFrame = autoFarmReturnCFrame
            autoFarmReturnCFrame = nil
            restoreAutoFarmPosition(returnCFrame, autoFarmSession)
        end
    end
})



local ServerHopConfig = {
    serverHopEnabled = false,
    serverHopDelay = 30,
    serverHopThread = nil

}

ServerHopConfig.historyPath = "EltonsHub/server_hop_history.json"
ServerHopConfig.visited = {}
pcall(function()
    if isfile(ServerHopConfig.historyPath) then
        local saved = HttpService:JSONDecode(readfile(ServerHopConfig.historyPath))
        if type(saved) == "table" then ServerHopConfig.visited = saved end
    end
end)

ServerHopConfig.remember = function(code)
    local now = os.time()
    for key, timestamp in pairs(ServerHopConfig.visited) do
        if type(timestamp) ~= "number" or now - timestamp > 7200 then
            ServerHopConfig.visited[key] = nil
        end
    end
    ServerHopConfig.visited[code] = now
    pcall(function()
        if not isfolder("EltonsHub") then makefolder("EltonsHub") end
        writefile(ServerHopConfig.historyPath, HttpService:JSONEncode(ServerHopConfig.visited))
    end)
end

ServerHopConfig.hop = function()
    if ServerHopConfig.busy then return end
    ServerHopConfig.busy = true
    local ok, err = pcall(function()
        local fetch = filtergc("function", { Name = "getServers", Constants = { "GetServers" } }, true)
        if type(fetch) ~= "function" then error("Native server browser is unavailable") end
        local context
        for _, value in pairs(debug.getupvalues(fetch)) do
            if type(value) == "table" and type(value.Library) == "function" then context = value; break end
        end
        if not context then error("Native server browser context is unavailable") end
        local remote = context.Library("Remote")
        fetch()
        task.wait(2)
        if not ServerHopConfig.serverHopEnabled then return end
        local gui = LocalPlayer.PlayerGui:FindFirstChild("Servers")
        local scale = gui and gui.Base.Servers.Clip.Scale.Bounds.Servers.Scroll.Scale
        if not scale then error("Native server list is unavailable") end
        local candidates, seen = {}, {}
        for _, row in ipairs(scale:GetChildren()) do
            if row.Name == "ServerTemplate" then
                local info = row:FindFirstChild("Info")
                local list = info and info:FindFirstChild("List")
                local codeLabel = list and list:FindFirstChild("3Label")
                local countLabel = list and list:FindFirstChild("1Label")
                local location = info and info:FindFirstChild("Location")
                local here = location and location:FindFirstChild("__Here")
                local code = codeLabel and codeLabel.Text
                local count, capacity
                if countLabel then count, capacity = countLabel.Text:match("^(%d+)/(%d+)$") end
                count, capacity = tonumber(count), tonumber(capacity)
                if code and code:match("^[A-Z][A-Z]%d%d%d%d$") then
                    if here and here.Visible then
                        ServerHopConfig.remember(code)
                    elseif not seen[code] and count and capacity and count >= 3 and count < capacity then
                        seen[code] = true
                        local visited = ServerHopConfig.visited[code]
                        if type(visited) ~= "number" or os.time() - visited > 7200 then
                            candidates[#candidates + 1] = { Code = code, Players = count }
                        end
                    end
                end
            end
        end
        table.sort(candidates, function(a, b) return a.Players > b.Players end)
        if #candidates == 0 then
            Library:Notify("No unvisited servers with 3+ players available. Retrying later.", 4)
            return
        end
        local target = candidates[math.random(1, math.min(5, #candidates))]
        ServerHopConfig.remember(target.Code)
        pcall(function()
            if SaveManager and type(SaveManager.Save) == "function" then
                SaveManager:Save("autosave")
            end
        end)
        Library:Notify("Joining " .. target.Code .. " (" .. target.Players .. " players)", 3)
        remote.Send("JoinServer", target.Code)
    end)
    ServerHopConfig.busy = false
    if not ok then warn("[自动切换服务器] " .. tostring(err)) end
end

local ServerHopInput
local LockHop = false

ServerHopInput = Groups.FarmServerHop:AddInput("ServerHopDelay", {
    Text = "切换服务器时间(每秒)",
    Default = "30",
    Numeric = true,
    Finished = false,
    Callback = function(Value)
        ServerHopConfig.serverHopDelay = tonumber(Value) or 30
    end
})

ServerHopInput:OnChanged(function()
    if LockHop then return end
    local v = tonumber(ServerHopInput.Value)
    if not v then return end
    if v < 1 then
        LockHop = true
        ServerHopInput:SetValue("1")
        ServerHopConfig.serverHopDelay = 1
        LockHop = false
    else
        ServerHopConfig.serverHopDelay = v
    end
end)

local ServerHopToggle = Groups.FarmServerHop:AddToggle("ServerHopToggle", {
    Text = "自动切换服务器",
    Tooltip = "Automatically hops to a new server every X seconds",
    Default = false,
    Callback = function(Value)
        ServerHopConfig.serverHopEnabled = Value
        if Value then
            ServerHopConfig.serverHopThread = task.spawn(function()
                while ServerHopConfig.serverHopEnabled do
                    task.wait(ServerHopConfig.serverHopDelay)
                    if not ServerHopConfig.serverHopEnabled then break end

                    ServerHopConfig.hop()
                end
            end)
        else
            if ServerHopConfig.serverHopThread then
                task.cancel(ServerHopConfig.serverHopThread)
                ServerHopConfig.serverHopThread = nil
            end
            ServerHopConfig.busy = false
        end
    end
})

    Library:GiveSignal(Players.PlayerAdded:Connect(function()
        task.wait(1)
        local list = getPlayerList()
        PlayerDropdown:SetValues(list)
        FarmWhitelistDropdown:SetValues(list)
        FarmWhitelistDropdown:SetValue(KillAuraConfig.Whitelist)
    end))

    Library:GiveSignal(Players.PlayerRemoving:Connect(function(player)
        if selectedFarmPlayer == player then
            selectedFarmPlayer = nil
        end
        KillAuraConfig.Whitelist[player.Name] = nil
        autoFarmSkippedTargets[player] = nil
        local list = getPlayerList()
        PlayerDropdown:SetValues(list)
        FarmWhitelistDropdown:SetValues(list)
        FarmWhitelistDropdown:SetValue(KillAuraConfig.Whitelist)
    end))

    Library:OnUnload(function()
        farmLoopEnabled = false
        SharedRuntime:RemoveJob("FarmLoopTeleport", "Heartbeat")
        autoFarmEnabled = false
        if autoFarmThread then
            pcall(task.cancel, autoFarmThread)
            autoFarmThread = nil
        end
        removeAutoFarmStabilizer()
        ServerHopConfig.serverHopEnabled = false
        if ServerHopConfig.serverHopThread then
            pcall(task.cancel, ServerHopConfig.serverHopThread)
            ServerHopConfig.serverHopThread = nil
        end
    end)
end
 -- ========== COSMETICS TAB ==========
-- ========== MISC TAB ==========
local InfiniteYieldPotatoApplied = false
local InfiniteYieldPotatoConnection = nil

local function applyInfiniteYieldPotatoMode()
    if InfiniteYieldPotatoApplied then return end
    InfiniteYieldPotatoApplied = true

    local terrain = workspace:FindFirstChildWhichIsA("Terrain")
    if terrain then
        terrain.WaterWaveSize = 0
        terrain.WaterWaveSpeed = 0
        terrain.WaterReflectance = 0
        terrain.WaterTransparency = 1
    end

    Lighting.GlobalShadows = false
    Lighting.FogEnd = 9e9
    Lighting.FogStart = 9e9
    pcall(function() settings().Rendering.QualityLevel = 1 end)

    task.spawn(function()
        for index, instance in ipairs(workspace:GetDescendants()) do
            if instance:IsA("BasePart") then
                instance.CastShadow = false
                instance.Material = Enum.Material.Plastic
                instance.Reflectance = 0
                instance.BackSurface = Enum.SurfaceType.SmoothNoOutlines
                instance.BottomSurface = Enum.SurfaceType.SmoothNoOutlines
                instance.FrontSurface = Enum.SurfaceType.SmoothNoOutlines
                instance.LeftSurface = Enum.SurfaceType.SmoothNoOutlines
                instance.RightSurface = Enum.SurfaceType.SmoothNoOutlines
                instance.TopSurface = Enum.SurfaceType.SmoothNoOutlines
            elseif instance:IsA("Decal") then
                instance.Transparency = 1
                instance.Texture = ""
            elseif instance:IsA("ParticleEmitter") then
                instance.Lifetime = NumberRange.new(0)
            elseif instance:IsA("Trail") then
                instance.Lifetime = 0
            end

            if index % 150 == 0 then
                task.wait()
            end
        end

        for _, instance in pairs(Lighting:GetDescendants()) do
            if instance:IsA("PostEffect") then
                instance.Enabled = false
            end
        end
    end)

    InfiniteYieldPotatoConnection = workspace.DescendantAdded:Connect(function(child)
        task.defer(function()
            if not child.Parent then return end

            if child:IsA("ForceField")
                or child:IsA("Sparkles")
                or child:IsA("Smoke")
                or child:IsA("Fire")
                or child:IsA("Beam") then
                pcall(child.Destroy, child)
            elseif child:IsA("BasePart") then
                child.CastShadow = false
            end
        end)
    end)
end

Library:OnUnload(function()
    if InfiniteYieldPotatoConnection then
        InfiniteYieldPotatoConnection:Disconnect()
        InfiniteYieldPotatoConnection = nil
    end
end)

Groups.MiscGeneral:AddButton("土豆模式", applyInfiniteYieldPotatoMode)

local RespawnAtDeathToggle = Groups.MiscGeneral:AddToggle("RespawnAtDeathToggle", {
    Text = "死亡位置重生",
    Default = false,
    Callback = function(Value)
        RespawnRuntime.ReturnToDeathPosition = Value
        if Value then
            captureRespawnPosition(LocalPlayer.Character, false)
        else
            RespawnRuntime.SavedCFrame = nil
            RespawnRuntime.RestoreGeneration = RespawnRuntime.RestoreGeneration + 1
        end
    end
})

local AntiVoidEnabled = false
local AutoEscapeEnabled = false
local AutoEscapeThreshold = 25
local AutoEscapeRecover = 70
local AutoEscapeSafeY = 180

local function updateSurvivalHelpers()
    local localData = SharedRuntime:GetCharacterData(LocalPlayer)
    local root = localData and localData.Root
    local humanoid = localData and localData.Humanoid
    if not root or not humanoid then
        KillAuraConfig.AutoEscapeActive = false
        return
    end

    local hp = SharedRuntime:GetCharacterHealth(localData)
    local maxHp = humanoid:GetAttribute("MaxHealth") or humanoid.MaxHealth or 100
    if hp <= 0 or maxHp <= 0 then
        KillAuraConfig.AutoEscapeActive = false
        return
    end

    if AntiVoidEnabled and root.Position.Y < (workspace.FallenPartsDestroyHeight + 25) then
        local safeCF = RespawnRuntime.LastSafeCFrame or CFrame.new(0, 50, 0)
        root.CFrame = safeCF + Vector3.new(0, 4, 0)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end

    if AutoEscapeEnabled then
        local pct = (hp / maxHp) * 100
        if not KillAuraConfig.AutoEscapeActive and pct <= AutoEscapeThreshold then
            KillAuraConfig.AutoEscapeActive = true
        elseif KillAuraConfig.AutoEscapeActive and pct >= AutoEscapeRecover then
            KillAuraConfig.AutoEscapeActive = false
            local safeCF = RespawnRuntime.LastSafeCFrame
            if safeCF then
                root.CFrame = safeCF + Vector3.new(0, 3, 0)
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end

        if KillAuraConfig.AutoEscapeActive then
            local pos = root.Position
            if pos.Y < AutoEscapeSafeY then
                root.CFrame = CFrame.new(pos.X, AutoEscapeSafeY, pos.Z)
            end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    else
        KillAuraConfig.AutoEscapeActive = false
    end
end

local function syncSurvivalJob()
    if AntiVoidEnabled or AutoEscapeEnabled then
        SharedRuntime:AddJob("SurvivalHelpers", "Heartbeat", 0.05, updateSurvivalHelpers)
    else
        SharedRuntime:RemoveJob("SurvivalHelpers", "Heartbeat")
        KillAuraConfig.AutoEscapeActive = false
    end
end

Groups.MiscGeneral:AddToggle("AntiVoidToggle", {
    Text = "自动防掉虚空",
    Default = false,
    Callback = function(Value)
        AntiVoidEnabled = Value == true
        syncSurvivalJob()
    end,
})

Groups.MiscGeneral:AddToggle("AutoEscapeToggle", {
    Text = "低血量自动撤离",
    Default = false,
    Callback = function(Value)
        AutoEscapeEnabled = Value == true
        syncSurvivalJob()
    end,
})

Groups.MiscGeneral:AddSlider("AutoEscapeThreshold", {
    Text = "撤离血量阈值",
    Default = 25,
    Min = 10,
    Max = 60,
    Rounding = 0,
    Suffix = "%",
    Callback = function(Value)
        AutoEscapeThreshold = tonumber(Value) or 25
    end,
})

Library:OnUnload(function()
    AntiVoidEnabled = false
    AutoEscapeEnabled = false
    KillAuraConfig.AutoEscapeActive = false
    SharedRuntime:RemoveJob("SurvivalHelpers", "Heartbeat")
end)

local AutoResetToggle = Groups.MiscGeneral:AddToggle("AutoResetToggle", {
    Text = "快速重生",
    Default = false,
    Callback = function(Value)
        RespawnRuntime.FastRespawn = Value
        if Value then
            local character = LocalPlayer.Character
            local humanoid = character
                and character:FindFirstChildWhichIsA("Humanoid")
            local attributeHealth = humanoid and humanoid:GetAttribute("Health")
            if character and humanoid
                and (humanoid.Health <= 0
                    or (typeof(attributeHealth) == "number"
                        and attributeHealth <= 0)) then
                RespawnRuntime.DeathHandled = false
                task.defer(handleCharacterDeath, character)
            end
        end
    end
})

local InvisibilityToggle
InvisibilityToggle = Groups.MiscGeneral:AddToggle("InvisibilityToggle", {
    Text = "隐身(防锁)",
    Default = false,
    Callback = function(value)
        if not FakeLagController.SetInvisibleEnabled(value) and value then
            task.defer(function()
                if InvisibilityToggle and InvisibilityToggle.Value == true then
                    InvisibilityToggle:SetValue(false)
                end
            end)
        end
    end,
})

do
    local reloadCharacterBusy = false
    local reloadToggleIds = {
        "FakeLagToggle",
        "ServerPositionGhostToggle",
        "InvisibilityToggle",
        "VoidDefenseToggle",
        "AutoFarmToggle",
    }

    local function waitForCharacterValue(characterValue, expectedValue, timeout)
        local deadline = os.clock() + timeout
        repeat
            if characterValue.Value == expectedValue then
                return true
            end
            task.wait()
        until os.clock() >= deadline
        return characterValue.Value == expectedValue
    end

    local function restoreReloadToggles(savedStates)
        task.defer(function()
            task.wait(0.5)
            for toggleId, wasEnabled in pairs(savedStates) do
                if wasEnabled then
                    local toggle = Library.Toggles and Library.Toggles[toggleId]
                    if toggle and toggle.Value ~= true then
                        pcall(toggle.SetValue, toggle, true)
                    end
                end
            end
        end)
    end

    Groups.MiscGeneral:AddButton("重新加载角色", function()
        if reloadCharacterBusy then
            Library:Notify("Character reload is already running.", 3)
            return
        end
        reloadCharacterBusy = true

        task.spawn(function()
            local savedStates = {}
            local originalCharacter
            local changeCharacterRemote
            local characterValueObject
            for _, toggleId in ipairs(reloadToggleIds) do
                local toggle = Library.Toggles and Library.Toggles[toggleId]
                local enabled = toggle and toggle.Value == true or false
                savedStates[toggleId] = enabled
                if enabled then
                    pcall(toggle.SetValue, toggle, false)
                end
            end

            local success, reason = pcall(function()
                local remotes = ReplicatedStorage:WaitForChild("Remotes", 8)
                local characterRemotes = remotes and remotes:WaitForChild("Character", 8)
                local changeCharacter = characterRemotes
                    and characterRemotes:WaitForChild("ChangeCharacter", 8)
                local data = LocalPlayer:WaitForChild("Data", 8)
                local characterValue = data and data:WaitForChild("Character", 8)
                if not changeCharacter or not characterValue then
                    error("required character objects are unavailable")
                end

                changeCharacterRemote = changeCharacter
                characterValueObject = characterValue
                originalCharacter = characterValue.Value
                local characters = ReplicatedStorage:FindFirstChild("Characters")
                local temporaryCharacter = originalCharacter == "Gon" and "Mob" or "Gon"
                if not characters or not characters:FindFirstChild(temporaryCharacter) then
                    temporaryCharacter = originalCharacter == "Mob" and "Gon" or "Mob"
                end
                if not characters or not characters:FindFirstChild(temporaryCharacter) then
                    error("temporary character is unavailable")
                end

                changeCharacter:FireServer(temporaryCharacter)
                if not waitForCharacterValue(characterValue, temporaryCharacter, 8) then
                    error("temporary character change timed out")
                end

                task.wait(0.5)
                changeCharacter:FireServer(originalCharacter)
                if not waitForCharacterValue(characterValue, originalCharacter, 8) then
                    error("original character restore timed out")
                end

                local character = LocalPlayer.Character
                if character then
                    character:WaitForChild("Humanoid", 8)
                    character:WaitForChild("HumanoidRootPart", 8)
                end
            end)

            if not success and changeCharacterRemote and characterValueObject
                and originalCharacter
                and characterValueObject.Value ~= originalCharacter then
                pcall(changeCharacterRemote.FireServer, changeCharacterRemote, originalCharacter)
                waitForCharacterValue(characterValueObject, originalCharacter, 5)
            end

            restoreReloadToggles(savedStates)
            reloadCharacterBusy = false
            if success then
                Library:Notify("Character reloaded successfully.", 3)
            else
                Library:Notify("Character reload failed: " .. tostring(reason), 5)
            end
        end)
    end)
end


do
    local runtime = {
        RagdollEnabled = false,
        EvasiveEnabled = false,
        StateEnabled = false,
        RagdollModule = nil,
        Players = {},
        PlayerAddedConnection = nil,
        PlayerRemovingConnection = nil,
        Running = false,
        DashConnection = nil,
        LastDashConnectAttempt = 0,
        LastRagdollLoadAttempt = 0,
        RenderAccumulator = 0,
        RenderInterval = 0,
        EvasiveBaseCooldown = 25,
        RagdollOffset = Vector3.new(0, 1.8, 0),
        EvasiveOffset = Vector3.new(0, 3.2, 0),
        StateOffset = Vector3.new(0, 4.6, 0),
        ScreenYAdjust = 0,
        UseGuiInset = true,
    }

    local function disconnect(connection)
        if connection and connection.Connected then
            connection:Disconnect()
        end
    end

    local function removeDrawing(drawing)
        if drawing then
            pcall(function() drawing.Visible = false end)
            pcall(drawing.Remove, drawing)
        end
    end

    local function createText(size)
        if not Drawing or type(Drawing.new) ~= "function" then
            return nil
        end
        local ok, text = pcall(Drawing.new, "Text")
        if not ok or not text then
            return nil
        end
        pcall(function()
            text.Center = true
            text.Size = size
            text.Font = 3
            text.Outline = true
            text.OutlineColor = Color3.new(0, 0, 0)
            text.Visible = false
        end)
        return text
    end

    local function getRagdollColor(progress)
        progress = math.clamp(progress, 0, 1)
        if progress > 0.5 then
            return Color3.fromRGB(255, 200, 0):Lerp(
                Color3.fromRGB(0, 255, 100),
                (progress - 0.5) * 2
            )
        end
        return Color3.fromRGB(255, 50, 50):Lerp(
            Color3.fromRGB(255, 200, 0),
            progress * 2
        )
    end

    function runtime:GetEvasiveDuration()
        local setting = (Folders.Cooldowns and Folders.Cooldowns:FindFirstChild("Evasive"))
        local percentage = setting and tonumber(setting.Value) or 100
        return self.EvasiveBaseCooldown * math.max(percentage, 0) / 100
    end

    function runtime:LoadRagdollModule()
        if self.RagdollModule then
            return true
        end

        local now = os.clock()
        if now - self.LastRagdollLoadAttempt < 1 then
            return false
        end
        self.LastRagdollLoadAttempt = now

        local core = RemoteCache.Core
        if core and type(core.Get) == "function" then
            local success, module = pcall(core.Get, "Combat", "Ragdoll")
            if success and type(module) == "table"
                and type(module.StartClocks) == "table"
                and type(module.EndClocks) == "table" then
                self.RagdollModule = module
                return true
            end
        end

        local combat = LocalPlayer:FindFirstChild("PlayerScripts")
        combat = combat and combat:FindFirstChild("Combat")
        local moduleScript = combat and combat:FindFirstChild("Ragdoll")
        if not moduleScript then
            return false
        end

        local success, module = RunWithIdentity(5, require, moduleScript)
        if success and type(module) == "table"
            and type(module.StartClocks) == "table"
            and type(module.EndClocks) == "table" then
            self.RagdollModule = module
            return true
        end
        return false
    end

    function runtime:StartEvasiveCooldown(player)
        local data = self.Players[player]
        if not data then
            return
        end

        local now = os.clock()
        if now - data.LastEvasiveAt < 0.75 then
            return
        end

        data.LastEvasiveAt = now
        data.EvasiveEndsAt = now + self:GetEvasiveDuration()
    end

    function runtime:DisconnectCharacter(data)
        disconnect(data.RagdollConnection)
        disconnect(data.DashConnection)
        data.RagdollConnection = nil
        data.DashConnection = nil
        data.Character = nil
        data.WasRagdolled = false
        data.WasDashing = false
        data.RagdollGraceUntil = 0
    end

    function runtime:BindCharacter(player, character)
        local data = self.Players[player]
        if not data then
            return
        end

        self:DisconnectCharacter(data)
        data.Character = character
        if not self.EvasiveEnabled then
            return
        end

        data.WasRagdolled = character:GetAttribute("Ragdoll") ~= nil
        data.WasDashing = character:GetAttribute("Dash") ~= nil

        data.RagdollConnection = character:GetAttributeChangedSignal("Ragdoll"):Connect(function()
            local current = character:GetAttribute("Ragdoll") ~= nil
            if data.WasRagdolled and not current then
                data.RagdollGraceUntil = os.clock() + 0.4
            end
            data.WasRagdolled = current
        end)

        data.DashConnection = character:GetAttributeChangedSignal("Dash"):Connect(function()
            local current = character:GetAttribute("Dash") ~= nil
            if current and not data.WasDashing
                and (data.WasRagdolled or os.clock() <= data.RagdollGraceUntil) then
                self:StartEvasiveCooldown(player)
            end
            data.WasDashing = current
        end)
    end

    function runtime:EnsureCharacterMonitor(player, data)
        if not data.CharacterAddedConnection then
            data.CharacterAddedConnection = player.CharacterAdded:Connect(function(character)
                self:BindCharacter(player, character)
            end)
        end
        local character = player.Character
        if character and character ~= data.Character then
            self:BindCharacter(player, character)
        elseif not character and data.Character then
            self:DisconnectCharacter(data)
        end
    end

    function runtime:AddPlayer(player)
        if self.Players[player] or (player == LocalPlayer and not self.EvasiveEnabled) then
            return
        end

        local data = {
            Character = nil,
            CharacterAddedConnection = nil,
            RagdollConnection = nil,
            DashConnection = nil,
            RagdollText = nil,
            EvasiveText = nil,
            EvasiveEndsAt = 0,
            LastEvasiveAt = -math.huge,
            RagdollGraceUntil = 0,
            WasRagdolled = false,
            WasDashing = false,
        }
        self.Players[player] = data

        if self.RagdollEnabled and player ~= LocalPlayer then
            data.RagdollText = createText(15)
        end
        if self.StateEnabled and player ~= LocalPlayer then
            data.StateText = createText(14)
        end
        if self.EvasiveEnabled then
            data.EvasiveText = createText(15)
            self:EnsureCharacterMonitor(player, data)
        end
    end

    function runtime:RemovePlayer(player)
        local data = self.Players[player]
        if not data then
            return
        end

        self:DisconnectCharacter(data)
        disconnect(data.CharacterAddedConnection)
        removeDrawing(data.RagdollText)
        removeDrawing(data.EvasiveText)
        removeDrawing(data.StateText)
        self.Players[player] = nil
    end

    function runtime:ConnectDashSignal()
        if self.DashConnection then
            return
        end

        local now = os.clock()
        if now - self.LastDashConnectAttempt < 1 then
            return
        end
        self.LastDashConnectAttempt = now

        local remoteLibrary = RemoteCache.RemoteLibrary
        if not remoteLibrary then
            local core = RemoteCache.Core
            if core then
                local success, result = pcall(core.Library, "Remote")
                if success and type(result) == "table" then
                    remoteLibrary = result
                    RemoteCache.RemoteLibrary = result
                end
            end
        end
        if not remoteLibrary or type(remoteLibrary.Get) ~= "function" then
            return
        end

        local success, signal = pcall(remoteLibrary.Get, "Dash")
        if not success or not signal then
            return
        end

        local connected, connection = pcall(function()
            return signal:Connect(function(character, _direction, _offset, isRagdollCancel)
                if not self.EvasiveEnabled or isRagdollCancel ~= true then
                    return
                end
                local player = typeof(character) == "Instance"
                    and Players:GetPlayerFromCharacter(character)
                if player then
                    self:StartEvasiveCooldown(player)
                end
            end)
        end)
        if connected then
            self.DashConnection = connection
        end
    end

    function runtime:UpdateRagdoll(data, character, root, camera, now)
        local text = data.RagdollText
        local module = self.RagdollModule
        if not text or not module then
            return
        end

        local startTime = module.StartClocks[character]
        local endTime = module.EndClocks[character]
        if type(startTime) ~= "number" or type(endTime) ~= "number" or endTime <= now then
            text.Visible = false
            return
        end

        local anchor = (character and character:FindFirstChild("Head")) or root
        local screenPosition, onScreen = camera:WorldToViewportPoint(anchor.Position + self.RagdollOffset)
        if not onScreen or screenPosition.Z <= 0 then
            text.Visible = false
            return
        end

        local insetY = 0
        if self.UseGuiInset then
            local okInset, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
            if okInset and inset then insetY = inset.Y end
        end

        local remaining = endTime - now
        local duration = math.max(endTime - startTime, 0.001)
        text.Text = string.format("Ragdoll: %.1fs", remaining)
        text.Color = getRagdollColor(remaining / duration)
        text.Position = Vector2.new(screenPosition.X, screenPosition.Y - insetY + self.ScreenYAdjust)
        text.Visible = true
    end

    function runtime:UpdateEvasive(player, data, root, camera, now)
        local text = data.EvasiveText
        if not text then
            return
        end

        local remaining = math.max(data.EvasiveEndsAt - now, 0)
        if player == LocalPlayer then
            if remaining > 0 then
                text.Text = string.format("Evasive: %.1fs", remaining)
                text.Color = Color3.fromRGB(255, 100, 255)
            else
                text.Text = "Evasive: READY"
                text.Color = Color3.fromRGB(100, 200, 255)
            end
            text.Position = Vector2.new(camera.ViewportSize.X * 0.5, 70)
            text.Visible = true
            return
        end

        local char = data.Character or player.Character
        local anchor = (char and char:FindFirstChild("Head")) or root
        local screenPosition, onScreen = camera:WorldToViewportPoint(anchor.Position + self.EvasiveOffset)
        if not onScreen or screenPosition.Z <= 0 then
            text.Visible = false
            return
        end

        local insetY = 0
        if self.UseGuiInset then
            local okInset, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
            if okInset and inset then insetY = inset.Y end
        end

        if remaining > 0 then
            text.Text = string.format("Evasive: %.1fs", remaining)
            text.Color = Color3.fromRGB(255, 100, 255)
        else
            text.Text = "Evasive: READY"
            text.Color = Color3.fromRGB(100, 200, 255)
        end
        text.Position = Vector2.new(screenPosition.X, screenPosition.Y - insetY + self.ScreenYAdjust)
        text.Visible = true
    end

    function runtime:Update(deltaTime)
        self.RenderAccumulator = self.RenderAccumulator + deltaTime
        if self.RenderAccumulator < self.RenderInterval then
            return
        end
        self.RenderAccumulator = 0

        if self.RagdollEnabled and not self.RagdollModule then
            self:LoadRagdollModule()
        end
        if self.EvasiveEnabled and not self.DashConnection then
            self:ConnectDashSignal()
        end

        local camera = workspace.CurrentCamera
        if not camera then
            return
        end

        local now = os.clock()
        for player, data in pairs(self.Players) do
            local characterData = SharedRuntime:GetCharacterData(player)
            local character = characterData and characterData.Character
            local root = characterData and characterData.Root
            if root then
                if self.RagdollEnabled then
                    self:UpdateRagdoll(data, character, root, camera, now)
                end
                if self.EvasiveEnabled then
                    self:UpdateEvasive(player, data, root, camera, now)
                end
                if self.StateEnabled and player ~= LocalPlayer then
                    self:UpdateState(player, data, character, root, camera)
                end
            else
                if data.RagdollText then
                    data.RagdollText.Visible = false
                end
                if data.EvasiveText then
                    data.EvasiveText.Visible = false
                end
                if data.StateText then
                    data.StateText.Visible = false
                end
            end
        end
    end

    function runtime:Start()
        if self.Running then return end
        self.Running = true

        for _, player in ipairs(Players:GetPlayers()) do
            self:AddPlayer(player)
        end
        self.PlayerAddedConnection = Players.PlayerAdded:Connect(function(player)
            self:AddPlayer(player)
        end)
        self.PlayerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
            self:RemovePlayer(player)
        end)
        SharedRuntime:AddJob("CombatStatusESP", "Render", self.RenderInterval, function(deltaTime)
            self:Update(deltaTime)
        end)
    end

    function runtime:Stop()
        disconnect(self.PlayerAddedConnection)
        disconnect(self.PlayerRemovingConnection)
        SharedRuntime:RemoveJob("CombatStatusESP", "Render")
        disconnect(self.DashConnection)
        self.PlayerAddedConnection = nil
        self.PlayerRemovingConnection = nil
        self.Running = false
        self.DashConnection = nil
        self.LastDashConnectAttempt = 0
        self.RenderAccumulator = 0

        local playersToRemove = {}
        for player in pairs(self.Players) do
            playersToRemove[#playersToRemove + 1] = player
        end
        for _, player in ipairs(playersToRemove) do
            self:RemovePlayer(player)
        end
    end

    function runtime:UpdateState(player, data, character, root, camera)
        local text = data.StateText
        if not text or not character then return end

        local anchor = (character and character:FindFirstChild("Head")) or root
        local screenPosition, onScreen = camera:WorldToViewportPoint(anchor.Position + self.StateOffset)
        if not onScreen or screenPosition.Z <= 0 then
            text.Visible = false
            return
        end

        local insetY = 0
        if self.UseGuiInset then
            local okInset, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
            if okInset and inset then insetY = inset.Y end
        end

        local tags = {}
        if isRankedTeammate(player) then tags[#tags + 1] = "队友" end
        if character:GetAttribute("Invincible") then tags[#tags + 1] = "无敌" end
        if character:GetAttribute("Ignore") then tags[#tags + 1] = "忽略" end
        if character:GetAttribute("Cutscene") ~= nil then tags[#tags + 1] = "过场" end
        if character:GetAttribute("Grabbing") then tags[#tags + 1] = "抓取中" end
        if character:GetAttribute("Grabbed") or character:GetAttribute("Victim") then tags[#tags + 1] = "被抓" end
        if root.Position.Y < (workspace.FallenPartsDestroyHeight + 20) then tags[#tags + 1] = "虚空" end

        local charData = SharedRuntime:GetCharacterData(player)
        local hp, maxHp = getKillAuraHealth(charData and charData.Humanoid)
        local pct = maxHp > 0 and math.floor((hp / maxHp) * 100 + 0.5) or 0
        local tagStr = #tags > 0 and (" [" .. table.concat(tags, "/") .. "]") or ""

        text.Text = string.format("%d%%%s", pct, tagStr)
        text.Color = #tags > 0 and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(160, 240, 180)
        text.Position = Vector2.new(screenPosition.X, screenPosition.Y - insetY + self.ScreenYAdjust)
        text.Visible = true
    end

    function runtime:SetStateEnabled(enabled)
        self.StateEnabled = enabled
        if enabled then
            self:Start()
            for player, data in pairs(self.Players) do
                if player ~= LocalPlayer and not data.StateText then
                    data.StateText = createText(14)
                end
            end
        else
            for _, data in pairs(self.Players) do
                removeDrawing(data.StateText)
                data.StateText = nil
            end
            if not self.RagdollEnabled and not self.EvasiveEnabled then
                self:Stop()
            end
        end
    end

    function runtime:SetRagdollEnabled(enabled)
        self.RagdollEnabled = enabled
        if enabled then
            self:LoadRagdollModule()
            self:Start()
            for player, data in pairs(self.Players) do
                if player ~= LocalPlayer and not data.RagdollText then
                    data.RagdollText = createText(15)
                end
            end
        else
            for _, data in pairs(self.Players) do
                removeDrawing(data.RagdollText)
                data.RagdollText = nil
            end
            if not self.EvasiveEnabled and not self.StateEnabled then
                self:Stop()
            end
        end
    end

    function runtime:SetEvasiveEnabled(enabled)
        self.EvasiveEnabled = enabled
        if enabled then
            self:Start()
            self:AddPlayer(LocalPlayer)
            self:ConnectDashSignal()
            for player, data in pairs(self.Players) do
                if not data.EvasiveText then
                    data.EvasiveText = createText(15)
                end
                self:EnsureCharacterMonitor(player, data)
            end
        else
            disconnect(self.DashConnection)
            self.DashConnection = nil
            for _, data in pairs(self.Players) do
                self:DisconnectCharacter(data)
                disconnect(data.CharacterAddedConnection)
                data.CharacterAddedConnection = nil
                data.EvasiveEndsAt = 0
                removeDrawing(data.EvasiveText)
                data.EvasiveText = nil
            end
            if self.RagdollEnabled or self.StateEnabled then
                self:RemovePlayer(LocalPlayer)
            end
            if not self.RagdollEnabled and not self.StateEnabled then
                self:Stop()
            end
        end
    end

    Groups.MiscESP:AddToggle("RagdollESPToggle", {
        Text = "布娃娃(替身)计时器 ESP",
        Default = false,
        Callback = function(value)
            runtime:SetRagdollEnabled(value)
        end,
    })

    Groups.MiscESP:AddToggle("EvasiveESPToggle", {
        Text = "规避冷却时间 ESP",
        Default = false,
        Callback = function(value)
            runtime:SetEvasiveEnabled(value)
        end,
    })

    Groups.MiscESP:AddToggle("StateESPToggle", {
        Text = "状态与血量标签 ESP",
        Default = false,
        Callback = function(value)
            runtime:SetStateEnabled(value)
        end,
    })

    Groups.MiscESP:AddToggle("ESPGuiInsetToggle", {
        Text = "自动修正顶部栏偏移 (GuiInset)",
        Default = true,
        Callback = function(value)
            runtime.UseGuiInset = value == true
        end,
    })

    Groups.MiscESP:AddSlider("ESPYAdjustSlider", {
        Text = "ESP 垂直微调 (像素)",
        Default = 0,
        Min = -80,
        Max = 80,
        Rounding = 0,
        Suffix = " px",
        Callback = function(value)
            runtime.ScreenYAdjust = tonumber(value) or 0
        end,
    })

    local TargetHUDEnabled = false
    local TargetHUDGui = nil
    local TargetHUDRefs = {}

    local function getTargetHUDParent()
        local ok, hui = pcall(function() return gethui and gethui() end)
        if ok and typeof(hui) == "Instance" then return hui end
        local coreOk = pcall(function() return CoreGui.Name end)
        if coreOk then return CoreGui end
        return LocalPlayer:WaitForChild("PlayerGui")
    end

    local function destroyTargetHUD()
        SharedRuntime:RemoveJob("TargetHUD", "Render")
        if TargetHUDGui then
            pcall(TargetHUDGui.Destroy, TargetHUDGui)
            TargetHUDGui = nil
        end
        table.clear(TargetHUDRefs)
    end

    local function ensureTargetHUD()
        if TargetHUDGui and TargetHUDGui.Parent then return TargetHUDGui end
        local gui = Instance.new("ScreenGui")
        gui.Name = "UBG_TargetHUD"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 100001
        gui.Parent = getTargetHUDParent()

        local card = Instance.new("Frame")
        card.Size = UDim2.fromOffset(250, 62)
        card.Position = UDim2.new(0.5, -125, 0, 18)
        card.BackgroundColor3 = Color3.fromRGB(13, 17, 26)
        card.BackgroundTransparency = 0.1
        card.Visible = false
        card.Parent = gui
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
        local stroke = Instance.new("UIStroke", card)
        stroke.Color = Color3.fromRGB(0, 224, 255)
        stroke.Transparency = 0.35
        stroke.Thickness = 1

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -90, 0, 20)
        nameLbl.Position = UDim2.fromOffset(10, 6)
        nameLbl.BackgroundTransparency = 1
        nameLbl.TextColor3 = Color3.fromRGB(235, 242, 255)
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 13
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.Parent = card

        local distLbl = Instance.new("TextLabel")
        distLbl.Size = UDim2.fromOffset(78, 20)
        distLbl.Position = UDim2.new(1, -86, 0, 6)
        distLbl.BackgroundTransparency = 1
        distLbl.TextColor3 = Color3.fromRGB(134, 150, 180)
        distLbl.Font = Enum.Font.Code
        distLbl.TextSize = 11
        distLbl.TextXAlignment = Enum.TextXAlignment.Right
        distLbl.Parent = card

        local barBg = Instance.new("Frame")
        barBg.Size = UDim2.new(1, -20, 0, 8)
        barBg.Position = UDim2.fromOffset(10, 30)
        barBg.BackgroundColor3 = Color3.fromRGB(22, 29, 44)
        barBg.BorderSizePixel = 0
        barBg.Parent = card
        Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

        local barFill = Instance.new("Frame")
        barFill.Size = UDim2.fromScale(1, 1)
        barFill.BackgroundColor3 = Color3.fromRGB(0, 224, 255)
        barFill.BorderSizePixel = 0
        barFill.Parent = barBg
        Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

        local infoLbl = Instance.new("TextLabel")
        infoLbl.Size = UDim2.new(1, -20, 0, 16)
        infoLbl.Position = UDim2.fromOffset(10, 42)
        infoLbl.BackgroundTransparency = 1
        infoLbl.TextColor3 = Color3.fromRGB(160, 240, 180)
        infoLbl.Font = Enum.Font.Code
        infoLbl.TextSize = 11
        infoLbl.TextXAlignment = Enum.TextXAlignment.Left
        infoLbl.Parent = card

        TargetHUDGui = gui
        TargetHUDRefs = {
            Card = card,
            Name = nameLbl,
            Dist = distLbl,
            Fill = barFill,
            Info = infoLbl,
        }
        return gui
    end

    local function findHUDTarget()
        local cached = KillAuraConfig.CachedTargets and KillAuraConfig.CachedTargets[1]
        if cached and cached.Player and cached.Player.Parent then
            return cached.Player
        end
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        local localRoot = localData and localData.Root
        if not localRoot then return nil end
        local bestPlayer, bestDist = nil, 150
        SharedRuntime:ForEachAliveTarget(function(player, _, dist)
            if not isRankedTeammate(player) and dist < bestDist then
                bestDist = dist
                bestPlayer = player
            end
        end, localRoot, 150)
        return bestPlayer
    end

    local function updateTargetHUD()
        if not TargetHUDEnabled then return end
        ensureTargetHUD()
        local card = TargetHUDRefs.Card
        local target = findHUDTarget()
        local tData = target and SharedRuntime:GetCharacterData(target)
        local localData = SharedRuntime:GetCharacterData(LocalPlayer)
        if not target or not tData or not tData.Character or not tData.Root or not tData.Humanoid then
            card.Visible = false
            return
        end

        local hp, maxHp = getKillAuraHealth(tData.Humanoid)
        local ratio = maxHp > 0 and math.clamp(hp / maxHp, 0, 1) or 0
        local dist = (localData and localData.Root)
            and (tData.Root.Position - localData.Root.Position).Magnitude
            or 0

        local c = tData.Character
        local states = {}
        if c:GetAttribute("Invincible") then states[#states + 1] = "无敌" end
        if c:GetAttribute("Cutscene") ~= nil then states[#states + 1] = "过场" end
        if c:GetAttribute("Grabbing") then states[#states + 1] = "抓取中" end
        if c:GetAttribute("Grabbed") or c:GetAttribute("Victim") then states[#states + 1] = "被抓" end
        if c:GetAttribute("Blocking") or c:GetAttribute("Block") then states[#states + 1] = "格挡" end
        if tData.Root.Position.Y < (workspace.FallenPartsDestroyHeight + 20) then states[#states + 1] = "虚空" end

        TargetHUDRefs.Name.Text = target.Name
        TargetHUDRefs.Dist.Text = string.format("%.1f m", dist)
        TargetHUDRefs.Fill.Size = UDim2.fromScale(ratio, 1)
        TargetHUDRefs.Fill.BackgroundColor3 = ratio > 0.5
            and Color3.fromRGB(0, 224, 255)
            or (ratio > 0.25 and Color3.fromRGB(255, 178, 46) or Color3.fromRGB(255, 78, 102))

        local stateLabel = #states > 0 and table.concat(states, "/") or "可攻击"
        TargetHUDRefs.Info.Text = string.format("HP: %d/%d (%d%%)  [%s]", math.floor(hp), math.floor(maxHp), math.floor(ratio * 100 + 0.5), stateLabel)
        TargetHUDRefs.Info.TextColor3 = #states > 0 and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(160, 240, 180)
        card.Visible = true
    end

    Groups.MiscESP:AddToggle("TargetHUDToggle", {
        Text = "目标信息悬浮面板 (HUD)",
        Default = false,
        Callback = function(value)
            TargetHUDEnabled = value == true
            if TargetHUDEnabled then
                ensureTargetHUD()
                SharedRuntime:AddJob("TargetHUD", "Render", 1 / 20, updateTargetHUD)
            else
                destroyTargetHUD()
            end
        end,
    })

    Library:OnUnload(function()
        TargetHUDEnabled = false
        destroyTargetHUD()
        runtime.RagdollEnabled = false
        runtime.EvasiveEnabled = false
        runtime.StateEnabled = false
        runtime:Stop()
    end)
end

local QueueRegistered = false
local AutoLoadFolder = "EltonsHub/Saves/Ultimate Battlegrounds1"
local AutoLoadStatePath = AutoLoadFolder .. "/auto_load_script.txt"

local function readAutoLoadState()
    local success, enabled = pcall(function()
        return isfile(AutoLoadStatePath)
            and string.lower((readfile(AutoLoadStatePath):match("^%s*(.-)%s*$") or "")) == "true"
    end)
    return success and enabled == true
end

local function saveAutoLoadState(enabled)
    pcall(function()
        if not isfolder("EltonsHub") then makefolder("EltonsHub") end
        if not isfolder("EltonsHub/Saves") then makefolder("EltonsHub/Saves") end
        if not isfolder(AutoLoadFolder) then makefolder(AutoLoadFolder) end
        writefile(AutoLoadStatePath, enabled and "true" or "false")
    end)
end

local function registerAutoLoadQueue()
    if QueueRegistered or type(queue_on_teleport) ~= "function" then return end
    queue_on_teleport([[
        local path = "EltonsHub/Saves/Ultimate Battlegrounds1/auto_load_script.txt"
        local enabled = false
        pcall(function()
            enabled = isfile(path)
                and string.lower((readfile(path):match("^%s*(.-)%s*$") or "")) == "true"
        end)
        if enabled then
            loadstring(game:HttpGet("https://raw.githubusercontent.com/Dorotho15/scripts/main/ubg.lua"))()

        end
    ]])
    QueueRegistered = true
end

local AutoLoadEnabled = readAutoLoadState()

Groups.FarmAutoFarm:AddToggle("AutoLoadScript", {
    Text = "自动加载脚本",
    Default = AutoLoadEnabled,
    Callback = function(enabled)
        AutoLoadEnabled = enabled
        saveAutoLoadState(enabled)
        if enabled then registerAutoLoadQueue() end
    end
})

if AutoLoadEnabled then registerAutoLoadQueue() end


local MenuGroup = TabPages.Settings:AddGroupbox({
    Side = "Right",
    Name = "菜单",
    PopOut = false,
})
MenuGroup:AddToggle("KeybindMenuOpen", {
    Text = "打开按键绑定菜单",
    Default = Library.KeybindFrame.Visible,
    Callback = function(value)
        Library.KeybindFrame.Visible = value
    end,
})
MenuGroup:AddDropdown("LibraryDPIScale", {
    Text = "界面缩放",
    Values = {
        "20%", "25%", "30%", "35%", "40%", "45%",
        "50%", "55%", "60%", "65%", "70%", "75%",
        "80%", "85%", "90%", "95%", "100%",
    },
    Default = IsMobileDevice and 10 or 17,
    Multi = false,
    Callback = function(value)
        Library:SetDPIScale(tonumber(tostring(value or ""):match("%d+")) or 100)
    end,
})
MenuGroup:AddLabel("菜单绑定"):AddKeyPicker("MenuKeybind", {
    Default = "LeftAlt",
    NoUI = true,
    Text = "菜单按键绑定",
})
Library.ToggleKeybind = Options.MenuKeybind

MenuGroup:AddButton("重置菜单按键绑定", function()
    Options.MenuKeybind:SetValue({ "LeftAlt", "Toggle", {} })
end)

MenuGroup:AddButton("卸载脚本", function()
    for _, toggle in pairs(Library.Toggles) do
        if toggle.Value then
            pcall(toggle.SetValue, toggle, false)
        end
    end
    Library:Unload()
end)

Library:OnUnload(function()
    LagServerConfig.LagServer = false
    WallComboConfig.WallComboEnabled = false
    pcall(function()
        RunService:UnbindFromRenderStep(WallComboConfig.renderConnectionName)
    end)
    KillAuraConfig.KillAuraEnabled = false
    stopKillAuraAttack()
    stopKillAuraRange()
    stopKillAuraRangeVisual()
    pcall(state.restore)
    RespawnRuntime.RestoreGeneration = RespawnRuntime.RestoreGeneration + 1
    disconnectRespawnCharacter()
    if RespawnRuntime.CharacterAddedConnection and RespawnRuntime.CharacterAddedConnection.Connected then
        RespawnRuntime.CharacterAddedConnection:Disconnect()
    end
    RespawnRuntime.CharacterAddedConnection = nil
    local controlGui = Library.ControlButtonGui
    if controlGui and controlGui.Parent then
        controlGui:Destroy()
    end
    Library.ControlButtonGui = nil
    local environment = getgenv and getgenv() or _G
    if environment._UBG == Library then
        environment._UBG = nil
    end
end)

pcall(function()
    local setId = setthreadidentity or setthreadcontext
    if type(setId) == "function" then setId(8) end
end)
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind", "AutoLoadScript" })
ThemeManager:SetFolder("EltonsHub/Ultimate Battlegrounds1")
SaveManager:SetFolder("EltonsHub/Saves/Ultimate Battlegrounds1")
ThemeManager:SetDefaultTheme("Material")
ThemeManager:ApplyToTab(TabPages.Settings)
SaveManager:BuildConfigSection(TabPages.Settings)
-- ============================================================================
-- COMPATIBILITY // 功能冲突协调与提示系统
-- ============================================================================
do
    local toggles = Library.Toggles
    local lastNotifyTime = {}

    local function notifyOnce(key, message, duration)
        if SharedRuntime._SuppressConflictNotify then return end
        local now = os.clock()
        if lastNotifyTime[key] and (now - lastNotifyTime[key] < 2.5) then
            return
        end
        lastNotifyTime[key] = now
        Library:Notify(message, duration or 4)
    end

    local function isOn(id)
        local t = toggles and toggles[id]
        return t ~= nil and t.Value == true
    end

    local function turnOff(id)
        local t = toggles and toggles[id]
        if t and t.Value == true then
            pcall(t.SetValue, t, false)
            return true
        end
        return false
    end

    local exclusiveGroups = {
        {
            Ids = { "SpamAbilityToggle", "OmegaOverdriveToggle", "SameFrameAbilityToggle" },
            Message = "兼容处理: 延迟攻击 / 终极狂暴 / 单帧连发共用技能通道，已自动关闭冲突模块",
        },
        {
            Ids = { "AutoFarmToggle", "FarmLoopToggle" },
            Message = "兼容处理: 杀戮全图与循环传送均会持续覆盖位置，已自动关闭冲突项",
        },
        {
            Ids = { "LagServerToggle", "ServerLagV3Toggle" },
            Message = "兼容处理: 卡服 V1 与卡服 V2 无需同时开启，已自动关闭另一项",
        },
    }

    local function anyOn(list)
        for _, id in ipairs(list) do
            if isOn(id) then return true end
        end
        return false
    end

    function SharedRuntime:ResolveConflicts(sourceId)
        if Library.Unloaded or self._ResolvingConflict then return end
        if not isOn(sourceId) then return end
        self._ResolvingConflict = true

        pcall(function()
            -- 1. 硬冲突自动互斥
            for _, group in ipairs(exclusiveGroups) do
                local inGroup = false
                for _, id in ipairs(group.Ids) do
                    if id == sourceId then
                        inGroup = true
                        break
                    end
                end
                if inGroup then
                    local closedAny = false
                    for _, id in ipairs(group.Ids) do
                        if id ~= sourceId and turnOff(id) then
                            closedAny = true
                        end
                    end
                    if closedAny then
                        notifyOnce("excl_" .. group.Ids[1], group.Message, 4)
                    end
                end
            end

            -- 2. 软冲突 / 无法完美兼容时给出使用提示
            if (sourceId == "KillAuraToggle" and isOn("KillAuraV2Toggle"))
                or (sourceId == "KillAuraV2Toggle" and isOn("KillAuraToggle")) then
                notifyOnce("ka_v1_v2", "兼容提示: 杀戮光环 V1 与 V2 同时开启会共用目标状态，建议仅保留一个", 4)
            end

            if (sourceId == "KillAuraToggle" and isOn("WallcomboToggle"))
                or (sourceId == "WallcomboToggle" and isOn("KillAuraToggle")) then
                notifyOnce("ka_wc", "兼容提示: 杀戮光环与组合墙同时开启可能互相覆盖 WallCombo 动作", 4)
            end

            if (sourceId == "AutoFarmToggle" and (isOn("VoidDefenseToggle") or isOn("ServerLagV3Toggle")))
                or ((sourceId == "VoidDefenseToggle" or sourceId == "ServerLagV3Toggle") and isOn("AutoFarmToggle")) then
                notifyOnce("farm_pos", "兼容提示: 杀戮全图与卡虚空/卡服V2同时开启会导致坐标拉扯，无法完美兼容", 4.5)
            end

            local antiLagIds = { "AntiLagServerToggle", "AntiLagServerV2Toggle", "AntiLagSafeModeToggle" }
            local lagIds = { "LagServerToggle", "ServerLagV3Toggle" }
            if (table.find(antiLagIds, sourceId) and anyOn(lagIds))
                or (table.find(lagIds, sourceId) and anyOn(antiLagIds)) then
                notifyOnce("lag_antilag", "兼容提示: 防卡与卡服模块同时开启时，防卡会抑制同步与特效，可能影响效果", 4.5)
            end

            if sourceId == "GodModeV3Toggle" and (isOn("GodModeToggle") or isOn("AutoTargetToggle")) then
                notifyOnce("gm_v3", "兼容提示: 上帝模式 V3 已包含双同步防护，无需同时开启上帝模式 1/2", 4)
            end

            if (sourceId == "AntiVoidToggle" and isOn("VoidDefenseToggle"))
                or (sourceId == "VoidDefenseToggle" and isOn("AntiVoidToggle")) then
                notifyOnce("void_antivoid", "兼容提示: 卡虚空防御与自动防掉虚空同时开启时，建议将虚空深度保持在 450 以内", 4)
            end
        end)

        self._ResolvingConflict = false
    end

    for id, toggle in pairs(toggles) do
        if type(toggle) == "table" and type(toggle.OnChanged) == "function" then
            toggle:OnChanged(function(val)
                if val == true then
                    SharedRuntime:ResolveConflicts(id)
                end
            end)
        end
    end
end

TabPages.Rage:Show()
SharedRuntime._SuppressConflictNotify = true
SaveManager:LoadAutoloadConfig()
SharedRuntime._SuppressConflictNotify = false
if Library.Toggles.AutoLoadScript then
    Library.Toggles.AutoLoadScript:SetValue(readAutoLoadState())
end
if IsMobileDevice and Options.LibraryDPIScale and not SaveManager._autoloadHadDPI then
    Options.LibraryDPIScale:SetValue("75%")
end