-- Mist UI v2 - MistHub-compatible build
-- Includes slider increments, Linoria-style control aliases, multiselect Value maps,
-- SetValue/SetValues aliases, OnChanged behavior, legacy notifications, and Window:Toggle.

----------------------------------------------------------------------
-- SINGLETON GUARD: destroy any previous MistHub instance on re-execute
----------------------------------------------------------------------
if not LPH_OBFUSCATED then
	LPH_NO_VIRTUALIZE = function(f)
		return f
	end
	LPH_JIT = function(f)
		return f
	end
	LPH_JIT_MAX = function(f)
		return f
	end
end

if getgenv and getgenv()._MistHubUnload then
	pcall(getgenv()._MistHubUnload)
	getgenv()._MistHubUnload = nil
end

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Lighting         = game:GetService("Lighting")
local CoreGui          = game:GetService("CoreGui")
local RunService       = game:GetService("RunService")
local LocalPlayer      = Players.LocalPlayer

-- Safe executor function wrappers
local isfolder = isfolder or function() return false end
local makefolder = makefolder or function() end
local isfile = isfile or function() return false end
local readfile = readfile or function() return nil end
local writefile = writefile or function() end
local listfiles = listfiles or function() return {} end
local delfile = delfile or function() end
local setclipboard = setclipboard or toclipboard or function() end

pcall(function()
	if not isfolder("mist") then makefolder("mist") end
	if not isfolder("mist/themes") then makefolder("mist/themes") end
	if not isfolder("mist/snapshots") then makefolder("mist/snapshots") end
end)

----------------------------------------------------------------------
-- FONTS SYSTEM (Inter Custom Font)
----------------------------------------------------------------------
local Fonts = {
	Bold = Font.new("rbxassetid://12187365364", Enum.FontWeight.Bold, Enum.FontStyle.Normal),
	Medium = Font.new("rbxassetid://12187365364", Enum.FontWeight.Medium, Enum.FontStyle.Normal),
	Regular = Font.new("rbxassetid://12187365364", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
}

----------------------------------------------------------------------
-- THEME CONFIGURATION
----------------------------------------------------------------------
local Theme = {
	Accent     = Color3.fromRGB(87, 169, 246),
	AccentDim  = Color3.fromRGB(74, 144, 209),
	Window     = Color3.fromRGB(25, 25, 25),
	Card       = Color3.fromRGB(20, 20, 19),
	CardHover  = Color3.fromRGB(28, 28, 26),
	Field      = Color3.fromRGB(34, 34, 32),
	Stroke     = Color3.fromRGB(50, 50, 45),
	Text       = Color3.fromRGB(245, 245, 245),
	SubText    = Color3.fromRGB(170, 170, 165),
	Muted      = Color3.fromRGB(215, 215, 210),
	ToggleOff  = Color3.fromRGB(48, 48, 45),
	Knob       = Color3.fromRGB(250, 250, 248),
	Black      = Color3.fromRGB(10, 10, 9),
	Hover      = Color3.fromRGB(32, 32, 30),  -- sidebar / row hover wash
}

----------------------------------------------------------------------
-- HELPER CREATORS & UTILITIES
----------------------------------------------------------------------
local new = LPH_JIT_MAX(function(class, props, children)
	local o = Instance.new(class)

	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			o[k] = v
		end
	end

	for _, c in ipairs(children or {}) do
		c.Parent = o
	end

	if props and props.Parent then
		o.Parent = props.Parent
	end

	return o
end)

local corner = LPH_JIT(function(p, r)
	return new("UICorner", {
		CornerRadius = UDim.new(0, r or 8),
		Parent = p
	})
end)

local formatRelativeTime = LPH_JIT(function(timestamp)
	if not timestamp then return "Snapshot File" end
	local diff = os.time() - timestamp
	if diff < 5 then
		return "Updated just now"
	elseif diff < 60 then
		return "Updated " .. tostring(diff) .. "s ago"
	elseif diff < 3600 then
		return "Updated " .. tostring(math.floor(diff / 60)) .. "m ago"
	elseif diff < 86400 then
		return "Updated " .. tostring(math.floor(diff / 3600)) .. "h ago"
	else
		return "Updated " .. os.date("%Y-%m-%d %H:%M", timestamp)
	end
end)

local stroke = LPH_JIT(function(p, c, t, tr)
	return new("UIStroke", {
		Color = c or Theme.Stroke,
		Thickness = t or 1,
		Transparency = tr or 0.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = p
	})
end)

-- Soft outer glow / drop-shadow (9-slice). Returns the ImageLabel so callers can
-- tween its ImageColor3 / ImageTransparency for live accent + hover glows.
local GLOW_ASSET = "rbxassetid://6014261993" -- soft rounded drop shadow
local glow = LPH_JIT(function(p, color, transparency, spread, zindex)
	spread = spread or 22
	local g = new("ImageLabel", {
		Name = "Glow",
		BackgroundTransparency = 1,
		Image = GLOW_ASSET,
		ImageColor3 = color or Theme.Accent,
		ImageTransparency = transparency == nil and 0.55 or transparency,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		Size = UDim2.new(1, spread * 2, 1, spread * 2),
		Position = UDim2.new(0, -spread, 0, -spread),
		AnchorPoint = Vector2.new(0, 0),
		ZIndex = zindex or 0,
		Parent = p
	})
	return g
end)

local pad = LPH_JIT(function(p, l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or 0),
		PaddingBottom = UDim.new(0, b or 0),
		Parent = p
	})
end)

local vlist = LPH_JIT(function(p, gap)
	return new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 0),
		Parent = p
	})
end)

local tween = LPH_JIT(function(o, t, props, style)
	local tw = TweenService:Create(
		o,
		TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end)

----------------------------------------------------------------------
-- VECTOR GRAPHICS ICONS
----------------------------------------------------------------------
local bar = LPH_JIT(function(parent, w, h, rot, color)
	local f = new("Frame", {
		Size = UDim2.fromOffset(w, h),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Rotation = rot or 0,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = parent
	})
	corner(f, math.floor(h / 2))
	return f
end)

local iconX = LPH_JIT(function(parent, color, size)
	size = size or 16
	local c = new("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Parent = parent
	})
	bar(c, size, 2, 45, color)
	bar(c, size, 2, -45, color)
	return c
end)

local iconMinus = LPH_JIT(function(parent, color, size)
	size = size or 16
	local c = new("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Parent = parent
	})
	bar(c, size - 2, 2, 0, color)
	return c
end)

-- chevron: two bars forming a "v"
local iconChevron = LPH_JIT(function(parent, color, rotation, size)
	local s = size or 14
	local c = new("Frame", {
		Size = UDim2.fromOffset(s, s),
		BackgroundTransparency = 1,
		Rotation = rotation or 0,
		Parent = parent
	})
	local len = math.floor(s * 0.62)
	local a = new("Frame", {
		Size = UDim2.fromOffset(len, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -len * 0.28, 0.5, 0),
		Rotation = 45,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = c
	})
	local b = new("Frame", {
		Size = UDim2.fromOffset(len, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, len * 0.28, 0.5, 0),
		Rotation = -45,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = c
	})
	corner(a, 1)
	corner(b, 1)
	return c
end)



----------------------------------------------------------------------
-- DRAG SYSTEM
----------------------------------------------------------------------
local makeDraggable = LPH_NO_VIRTUALIZE(function(handle, target, window)
	local dragging, dragStart, startPos
	local skeleton = nil
	local lastDragUpdate = 0

	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = i.Position
			startPos = target.Position

			if window and window.SettingsConfig and window.SettingsConfig.UseDragSkeleton then
				-- Create drag skeleton outline Frame
				skeleton = new("Frame", {
					Name = "DragSkeleton",
					Size = target.Size,
					Position = target.Position,
					AnchorPoint = target.AnchorPoint,
					BackgroundColor3 = Theme.Card,
					BackgroundTransparency = 0.65,
					BorderSizePixel = 0,
					ZIndex = 9999,
					Parent = target.Parent
				})
				corner(skeleton, 16)
				stroke(skeleton, Theme.Stroke, 1, 0.4)
			end

			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then
					dragging = false
					if skeleton then
						target.Position = skeleton.Position
						skeleton:Destroy()
						skeleton = nil
					end
				end
			end)
		end
	end)

	local changeConn = UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local dragFps = (window and window.SettingsConfig and window.SettingsConfig.DragFpsCap) or 60
			local delay = dragFps == 0 and 0 or (1 / dragFps)
			if tick() - lastDragUpdate >= delay then
				lastDragUpdate = tick()
				local d = i.Position - dragStart
				local newPos = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + d.X,
					startPos.Y.Scale,
					startPos.Y.Offset + d.Y
				)
				if skeleton then
					skeleton.Position = newPos
				else
					target.Position = newPos
				end
			end
		end
	end)
	if window and window.TrackConnection then
		window:TrackConnection(changeConn)
	end
end)

----------------------------------------------------------------------
-- MAIN WINDOW CREATION
----------------------------------------------------------------------
local Library = {}
Library.__index = Library
Library.Theme = Theme

-- Reuse the existing global tables (wipe them in-place) so any external
-- code that already captured a reference to getgenv().Toggles / .Options
-- continues to point at the live table after re-execute, rather than
-- being silently orphaned on the old, stale table.
if getgenv then
	if type(getgenv().Toggles) == "table" then
		for k in next, getgenv().Toggles do getgenv().Toggles[k] = nil end
		Library.Toggles = getgenv().Toggles
	else
		Library.Toggles = {}
		getgenv().Toggles = Library.Toggles
	end
	if type(getgenv().Options) == "table" then
		for k in next, getgenv().Options do getgenv().Options[k] = nil end
		Library.Options = getgenv().Options
	else
		Library.Options = {}
		getgenv().Options = Library.Options
	end
else
	Library.Toggles = {}
	Library.Options = {}
end

local makePlaceholder = LPH_JIT(function(win, flag)
	local placeholder = {}
	function placeholder:Get()
		if win and win._rawRegistry then
			return win._rawRegistry[flag]
		end
	end
	function placeholder:Set(val)
		if win then
			win._rawRegistry = win._rawRegistry or {}
			win._rawRegistry[flag] = val
			win:TriggerAutoSave()
		end
	end
	function placeholder:OnChanged(fn)
		return placeholder
	end
	setmetatable(placeholder, {
		__index = function(self, key)
			if key == "Value" then return self:Get() end
			return rawget(self, key)
		end,
		__newindex = function(self, key, val)
			if key == "Value" then self:Set(val) else rawset(self, key, val) end
		end
	})
	return placeholder
end)

setmetatable(Library.Toggles, {
	__index = function(tbl, key)
		local win = Library._activeInstance
		if win then
			return makePlaceholder(win, key)
		end
	end
})

setmetatable(Library.Options, {
	__index = function(tbl, key)
		local win = Library._activeInstance
		if win then
			return makePlaceholder(win, key)
		end
	end
})

-- Normalize the legacy Linoria-style control config used by existing scripts.
-- This keeps compatibility inside Mist UI instead of requiring per-script adapters.
local function legacyControlConfig(flag, oldConfig)
	local config = table.clone(oldConfig or {})
	config.Flag = flag or config.Flag
	config.Title = config.Title or config.Text
	config.Desc = config.Desc or config.Tooltip
	config.Options = config.Options or config.Values
	config.Decimals = config.Decimals or config.Rounding
	config.Text = nil
	config.Tooltip = nil
	config.Values = nil
	config.Rounding = nil
	return config
end

local makeCompatible = LPH_JIT(function(api, flag, isToggle)
	if not api then return end

	-- Add Linoria aliases
	if api.Set and not api.SetValue then
		api.SetValue = function(self, ...)
			return self:Set(...)
		end
	end
	if api.SetOptions and not api.SetValues then
		api.SetValues = function(self, ...)
			return self:SetOptions(...)
		end
	end

	-- Wrap OnChanged to fire callback immediately (Linoria standard behavior)
	if api.OnChanged then
		local oldOnChanged = api.OnChanged
		api.OnChanged = function(self, func)
			oldOnChanged(self, func)
			pcall(func, self:Get())
			return self
		end
	end

	-- Add .Value property getter and setter via metatable
	local mt = {
		__index = function(self, key)
			if key == "Value" then
				local value = self:Get()
				if self._LegacyMultiSelect then
					local selected = {}
					for _, item in ipairs(value) do selected[item] = true end
					return selected
				end
				return value
			end
			return rawget(self, key)
		end,
		__newindex = function(self, key, val)
			if key == "Value" then
				if self._LegacyMultiSelect and type(val) == "table" then
					local selected = {}
					for key, item in pairs(val) do
						if type(key) == "number" then
							table.insert(selected, item)
						elseif item then
							table.insert(selected, key)
						end
					end
					self:Set(selected)
				else
					self:Set(val)
				end
			else
				rawset(self, key, val)
			end
		end
	}
	setmetatable(api, mt)

	if flag then
		if isToggle then
			Library.Toggles[flag] = api
		else
			Library.Options[flag] = api
		end
	end
end)

local IsValidCustomIcon = LPH_JIT(function(Icon)
	return typeof(Icon) == "string" and (Icon:match("rbxasset") or Icon:match("roblox%.com/asset/%?id=") or Icon:match("rbxthumb://type="))
end)

local FetchIcons, Icons = pcall(function()
	return loadstring(
		game:HttpGet("https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua")
	)()
end)

Library.GetIcon = LPH_JIT(function(self, IconName)
	if not FetchIcons then
		return nil
	end

	local Success, Icon = pcall(Icons.GetAsset, IconName)
	if not Success then
		return nil
	end
	return Icon
end)

Library.GetCustomIcon = LPH_JIT(function(self, IconName)
	if not IconName then
		return nil
	end

	if tonumber(IconName) then
		IconName = string.format("rbxassetid://%s", tostring(IconName))
	end

	local CustomIcon = IsValidCustomIcon(IconName)
	if CustomIcon then
		return {
			Url = IconName,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
			Custom = true,
		}
	end

	local LucideIcon = Library:GetIcon(IconName)
	if LucideIcon then
		return LucideIcon
	end

	return nil
end)

local iconPlay = LPH_JIT(function(parent, color, size)
	size = size or 16
	local playData = Library:GetCustomIcon("play")
	return new("ImageLabel", {
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = playData and playData.Url or "rbxassetid://10734923549",
		ImageRectOffset = playData and playData.ImageRectOffset or Vector2.zero,
		ImageRectSize = playData and playData.ImageRectSize or Vector2.zero,
		ImageColor3 = color,
		Parent = parent
	})
end)

function Library:CreateWindow(opts)
	opts = opts or {}
	local self = setmetatable({}, Library)
	local W, H = opts.Width or 800, opts.Height or 500
	self._unloadCallbacks = {}
	self._connections = {}

	function self:TrackConnection(conn)
		if self._connections then
			table.insert(self._connections, conn)
		end
		return conn
	end

	local parentGui
	local ok = pcall(function()
		parentGui = (gethui and gethui()) or CoreGui
	end)
	if not ok or not parentGui then
		parentGui = LocalPlayer:WaitForChild("PlayerGui")
	end

	local gui = new("ScreenGui", {
		Name = "MistHub",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 999,
		Parent = parentGui
	})
	self.Gui = gui
	self._snapshotRows = {}

	-- Start background loop for real-time relative time updates
	task.spawn(function()
		while task.wait(1) do
			if not gui or not gui.Parent then break end
			if self._snapshotRows then
				for snapName, rowInfo in pairs(self._snapshotRows) do
					pcall(function()
						if rowInfo.Label and rowInfo.Label.Parent then
							rowInfo.Label.Text = formatRelativeTime(rowInfo.Timestamp)
						else
							self._snapshotRows[snapName] = nil
						end
					end)
				end
			end
		end
	end)

	-- Container frame to hold both root and shadow
	-- This allows UIScale to scale both the window and its shadow simultaneously
	local container = new("Frame", {
		Name = "MistHubContainer",
		Size = UDim2.fromOffset(W, H),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 1,
		Parent = gui
	})
	self.Container = container

	-- Soft ambient drop-shadow that tracks the window (rendered behind it)
	local shadow = new("ImageLabel", {
		Name = "WindowShadow",
		BackgroundTransparency = 1,
		Image = GLOW_ASSET,
		ImageColor3 = Color3.fromRGB(0, 0, 0),
		ImageTransparency = 0.5, -- slightly softer shadow
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		Size = UDim2.new(1, 44, 1, 44),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		ZIndex = 0,
		Parent = container
	})
	self._shadow = shadow

	-- Root window container using CanvasGroup for premium fade transitions
	local root = new("CanvasGroup", {
		Name = "Window",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Theme.Window,
		BackgroundTransparency = 0.2,
		GroupTransparency = 1, -- start faded out
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = container
	})
	corner(root, 16)
	self.Root = root

	local backgroundDrag = new("Frame", {
		Name = "BackgroundDrag",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = root
	})
	makeDraggable(backgroundDrag, container, self)

	-- Responsive UI Scale (applied to container so it scales both window + shadow)
	local uiScale = new("UIScale", {
		Scale = 0.92,
		Parent = container
	})

	local function targetScale()
		local cam = workspace.CurrentCamera
		local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
		return math.min(1, (vp.X - 48) / W, (vp.Y - 48) / H)
	end

	local ts = targetScale()
	uiScale.Scale = ts * 0.92
	root.GroupTransparency = 1
	shadow.ImageTransparency = 1
	tween(uiScale, 0.28, { Scale = ts }, Enum.EasingStyle.Back)
	tween(root, 0.26, { GroupTransparency = 0 })
	tween(shadow, 0.26, { ImageTransparency = 0.5 })

	local cam = workspace.CurrentCamera
	if cam then
		self:TrackConnection(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			uiScale.Scale = targetScale()
		end))
	end
	self._uiScale = uiScale

	------------------------------------------------
	-- SIDEBAR SECTION
	------------------------------------------------
	local sidebar = new("Frame", {
		Name = "Sidebar",
		Position = UDim2.new(0, 10, 0, 10),
		Size = UDim2.new(0, 48, 1, -20),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Parent = root
	})
	corner(sidebar, 14)
	stroke(sidebar, Theme.Stroke, 1, 0.4)

	self.Sidebar = sidebar

	-- Clusters inside sidebar
	local topCluster = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(0, 18),
		BackgroundTransparency = 1,
		Parent = sidebar
	})
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = topCluster
	})

	local botCluster = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -16),
		BackgroundTransparency = 1,
		Parent = sidebar
	})
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = botCluster
	})

	self._topCluster = topCluster
	self._botCluster = botCluster
	self._topCount = 0
	self._botCount = 0

	-- Sidebar Logo Button (accent tile + soft accent glow)
	local logoBtn = new("Frame", {
		Size = UDim2.fromOffset(38, 38),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 0,
		ZIndex = 2,
		Parent = topCluster
	})
	corner(logoBtn, 9)

	local logoGlow = new("ImageLabel", {
		Name = "LogoGlow",
		BackgroundTransparency = 1,
		Image = "rbxassetid://5538771868",
		ImageColor3 = Theme.AccentDim,
		ImageTransparency = 0.85, -- 10% opacity (less opacity)
		Size = UDim2.fromOffset(58, 58), -- bigger
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 1,
		Parent = logoBtn
	})

	local logoData = self:GetCustomIcon(opts.Logo or "waves")
	local logoIcon = new("ImageLabel", {
		Size = UDim2.fromOffset(34, 34),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = logoData and logoData.Url or "rbxassetid://10709805477",
		ImageRectOffset = logoData and logoData.ImageRectOffset or Vector2.zero,
		ImageRectSize = logoData and logoData.ImageRectSize or Vector2.zero,
		ImageColor3 = Theme.Accent,
		ZIndex = 3,
		Parent = logoBtn
	})
	self._logoIcon = logoIcon

	-- Main Content Panel
	local content = new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -58, 1, 0),
		Position = UDim2.fromOffset(58, 0),
		BackgroundTransparency = 1,
		Parent = root
	})
	pad(content, 10, 10, 12, 10)
	self.Content = content

	-- Top Bar
	local topBar = new("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		Parent = content
	})
	self.TopBar = topBar

	local topBarDrag = new("Frame", {
		Name = "TopBarDrag",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = topBar
	})
	makeDraggable(topBarDrag, container, self)

	-- Capsule-style Tab menu container with outline
	local pillHolder = new("Frame", {
		Name = "Pills",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = topBar
	})
	corner(pillHolder, 15)
	stroke(pillHolder, Theme.Stroke, 1, 0.3)
	pad(pillHolder, 20, 6, 20, 6)

	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 20),
		Parent = pillHolder
	})
	self.PillHolder = pillHolder

	-- Animated active subpage underline selector (layered cleanly inside the capsule)
	local underlineBar = new("Frame", {
		Name = "Underline",
		Size = UDim2.fromOffset(0, 1.5),
		Position = UDim2.new(0, 0, 0, 31),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = topBar
	})
	corner(underlineBar, 1)
	self.UnderlineBar = underlineBar

	-- Whenever the pill row re-lays-out (tab switch, AutomaticSize, scale change),
	-- re-glue the underline to the active pill.
	local function onPillLayoutChanged()
		self:_RefreshUnderline(false)
	end
	self:TrackConnection(pillHolder:GetPropertyChangedSignal("AbsoluteSize"):Connect(onPillLayoutChanged))
	self:TrackConnection(pillHolder:GetPropertyChangedSignal("AbsolutePosition"):Connect(onPillLayoutChanged))
	self:TrackConnection(topBar:GetPropertyChangedSignal("AbsolutePosition"):Connect(onPillLayoutChanged))

	-- Main Window Body
	local body = new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Parent = content
	})
	self.Body = body

	-- Dropdowns / Overlays Layer
	local overlay = new("Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = true,
		ZIndex = 500,
		Parent = gui
	})
	self.Overlay = overlay

	-- Close logic
	local function destroyAll()
		local ts = targetScale()
		tween(uiScale, 0.22, { Scale = ts * 0.92 })
		tween(root, 0.22, { GroupTransparency = 1 })
		tween(shadow, 0.22, { ImageTransparency = 1 })
		task.delay(0.24, function()
			gui:Destroy()
		end)
	end

	local function getScale()
		local cam = workspace.CurrentCamera
		local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
		return math.min(1, (vp.X - 48) / W, (vp.Y - 48) / H)
	end

	local function toggleUI(visible)
		if visible == nil then
			visible = not container.Visible
		end

		if self.SettingsConfig and self.SettingsConfig.FullUIVisibilityAnimation then
			if visible then
				uiScale.Scale = getScale() * 0.92
				root.GroupTransparency = 1
				shadow.ImageTransparency = 1
				container.Visible = true
				overlay.Visible = true
				tween(uiScale, 0.28, { Scale = getScale() }, Enum.EasingStyle.Back)
				tween(root, 0.25, { GroupTransparency = 0 })
				tween(shadow, 0.25, { ImageTransparency = 0.5 })
			else
				tween(uiScale, 0.22, { Scale = getScale() * 0.92 }, Enum.EasingStyle.Quad)
				tween(root, 0.22, { GroupTransparency = 1 }, Enum.EasingStyle.Quad)
				tween(shadow, 0.22, { ImageTransparency = 1 }, Enum.EasingStyle.Quad)
				task.delay(0.24, function()
					container.Visible = false
					overlay.Visible = false
				end)
			end
		else
			container.Visible = visible
			overlay.Visible = visible
			uiScale.Scale = getScale()
			root.GroupTransparency = visible and 0 or 1
			shadow.ImageTransparency = visible and 0.5 or 1
		end
	end

	self.Toggle = toggleUI

	-- Hotkey Toggle
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightControl
	self:TrackConnection(UserInputService.InputBegan:Connect(function(i, gpe)
		if not gpe and i.KeyCode == self.ToggleKey then
			toggleUI()
		end
	end))

	-- Accent real-time coloring system registry
	self._accentElements = {}
	table.insert(self._accentElements, { Object = underlineBar, Property = "BackgroundColor3", State = "Accent" })
	table.insert(self._accentElements, { Object = logoBtn, Property = "BackgroundColor3", State = "Accent" })
	table.insert(self._accentElements, { Object = logoGlow, Property = "ImageColor3", State = "AccentDim" })

	self.LogoSynced = true
	self._rawRegistry = {}
	self._optionsRegistry = {}
	setmetatable(self._optionsRegistry, {
		__index = function(tbl, key)
			return makePlaceholder(self, key)
		end
	})
	self._localizationRegistry = {}
	self._autoLocalizable = {}
	self._autoSaveDebounce = false

	self.Tabs = {}
	self._activeTab = nil

	pcall(function()
		self:LoadSettings()
	end)

	-- Register as the active instance for singleton cleanup on re-execute
	Library._activeInstance = self

	return self
end

Library.OnUnload = LPH_JIT(function(self, callback)
	if self._unloadCallbacks then
		table.insert(self._unloadCallbacks, callback)
	end
end)

Library.Unload = LPH_NO_VIRTUALIZE(function(self)
	if self._unloadCallbacks then
		for _, cb in ipairs(self._unloadCallbacks) do
			pcall(cb)
		end
		self._unloadCallbacks = nil
	end

	if self._connections then
		for _, conn in ipairs(self._connections) do
			if conn and conn.Connected then
				pcall(function() conn:Disconnect() end)
			end
		end
		self._connections = nil
	end

	-- Wipe (but keep) the global tables so external references stay valid;
	-- the next run will reuse and re-populate these same tables.
	if getgenv then
		if type(getgenv().Toggles) == "table" then
			for k in next, getgenv().Toggles do getgenv().Toggles[k] = nil end
		end
		if type(getgenv().Options) == "table" then
			for k in next, getgenv().Options do getgenv().Options[k] = nil end
		end
		getgenv()._MistHubUnload = nil
	end

	if self.Gui then
		pcall(function() self.Gui:Destroy() end)
		self.Gui = nil
	end
end)

-- Real-time color updates across the UI components
function Library:UpdateAccent(col)
	Theme.Accent = col
	if not self._activatingBuiltInTheme then
		Theme.CustomAccent = col
	end

	-- Calculate AccentDim
	local h, s, v = col:ToHSV()
	Theme.AccentDim = Color3.fromHSV(h, s, math.clamp(v - 0.15, 0, 1))

	if self.LogoSynced then
		self._logoIcon.ImageColor3 = Theme.Accent
	end

	for _, item in ipairs(self._accentElements) do
		local obj = item.Object
		if obj and obj.Parent then
			if obj:IsA("UIGradient") and item.State == nil then
				obj.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Theme.Accent),
					ColorSequenceKeypoint.new(1, Theme.AccentDim)
				})
			elseif item.State == "Accent" and item.Property then
				obj[item.Property] = Theme.Accent
			elseif item.State == "AccentDim" and item.Property then
				obj[item.Property] = Theme.AccentDim
			elseif item.State == "ToggleActiveState" then
				if item.ToggleApi:Get() then
					obj.BackgroundColor3 = Theme.Accent
				end
			elseif item.State == "TabActiveState" then
				if item.Button:GetAttribute("active") and item.Property then
					obj[item.Property] = Theme.Accent
				end
			elseif item.State == "ThemeCardStroke" then
				if item.IsActiveFn and item.IsActiveFn() then
					obj.Color = Theme.Accent
				end
			elseif item.State == "ThemeCardGradient" then
				if item.IsActiveFn and item.IsActiveFn() then
					obj.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Theme.Accent),
						ColorSequenceKeypoint.new(1, Theme.Black)
					})
				end
			elseif item.State == "CustomThemeCardGradient" then
				obj.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Theme.CustomAccent or col),
					ColorSequenceKeypoint.new(1, Theme.Black)
				})
			end
		end
	end

	pcall(function()
		self:SaveSettings()
	end)
end

-- Dynamic Auto-Translation Engine
Library.RegisterLocalizable = LPH_JIT(function(self, key, titleLbl, descLbl)
	-- Compatibility dummy function since everything is now dynamically translated
end)

Library.PruneDeadElements = LPH_JIT(function(self)
	if not self._autoLocalizable then return end
	local dead = {}
	for labelObj, data in pairs(self._autoLocalizable) do
		if not labelObj or not labelObj.Parent then
			table.insert(dead, labelObj)
		end
	end
	for _, labelObj in ipairs(dead) do
		self._autoLocalizable[labelObj] = nil
	end
end)

function Library:QueueTranslation(labelObject, data, activeLang)
	self:PruneDeadElements()
	self._queuedTranslations = self._queuedTranslations or {}
	self._queuedTranslations[labelObject] = data

	if not self._processingQueue then
		self._processingQueue = true
		task.spawn(function()
			task.wait(0.1)
			self._processingQueue = false

			-- Re-check language after debounce; if user switched to English, skip
			local currentLang = self.SettingsConfig and self.SettingsConfig.Language or "English"
			if currentLang == "English" then
				self._queuedTranslations = {}
				return
			end

			local queue = self._queuedTranslations
			self._queuedTranslations = {}

			local texts = {}
			local lookup = {}
			for obj, d in pairs(queue) do
				if obj and obj.Parent then
					if not lookup[d.OriginalText] then
						lookup[d.OriginalText] = true
						table.insert(texts, d.OriginalText)
					end
				end
			end

			if #texts > 0 then
				local results = self:TranslateBatch(texts, currentLang)
				for obj, d in pairs(queue) do
					if obj and obj.Parent then
						local translated = results[d.OriginalText]
						if translated and translated ~= d.OriginalText then
							d.CurrentText = translated
							obj.Text = translated
						end
					end
				end
			end
		end)
	end
end

function Library:RegisterAutoLocalizable(labelObject)
	if not labelObject or not (labelObject:IsA("TextLabel") or labelObject:IsA("TextButton")) then
		return
	end
	
	if not self._autoLocalizable then
		self._autoLocalizable = {}
	end
	
	local originalText = labelObject.Text
	local data = {
		OriginalText = originalText,
		CurrentText = originalText
	}
	self._autoLocalizable[labelObject] = data

	local activeLang = self.SettingsConfig and self.SettingsConfig.Language or "English"
	if activeLang ~= "English" then
		self:QueueTranslation(labelObject, data, activeLang)
	end

	labelObject.Changed:Connect(function(prop)
		if prop == "Text" then
			if labelObject.Text == data.CurrentText then return end
			local newText = labelObject.Text
			data.OriginalText = newText
			data.CurrentText = newText
			
			local currentLang = self.SettingsConfig and self.SettingsConfig.Language or "English"
			if currentLang ~= "English" then
				self:QueueTranslation(labelObject, data, currentLang)
			end
		end
	end)
end

function Library:TranslateBatch(texts, targetLang)
	local langCodeMap = {
		English = "en",
		Espanol = "es",
		Francais = "fr",
		Portugues = "pt",
		Japanese = "ja"
	}
	local code = langCodeMap[targetLang] or "en"
	if code == "en" then
		local result = {}
		for _, t in ipairs(texts) do
			result[t] = t
		end
		return result
	end

	self._translationCache = self._translationCache or {}
	self._translationCache[code] = self._translationCache[code] or {}

	local toTranslate = {}
	local results = {}

	for _, text in ipairs(texts) do
		if text == "" or tonumber(text) or string.gsub(text, "%s+", "") == "" then
			results[text] = text
		elseif self._translationCache[code][text] then
			results[text] = self._translationCache[code][text]
		else
			table.insert(toTranslate, text)
		end
	end

	if #toTranslate == 0 then
		return results
	end

	local hs = game:GetService("HttpService")
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	if not req then
		for _, t in ipairs(toTranslate) do
			results[t] = t
		end
		return results
	end

	-- Build chunks (larger batches = fewer requests = faster)
	local chunks = {}
	local currentChunk = {}
	local currentLength = 0
	for _, text in ipairs(toTranslate) do
		table.insert(currentChunk, text)
		currentLength = currentLength + #text
		if #currentChunk >= 40 or currentLength >= 2000 then
			table.insert(chunks, currentChunk)
			currentChunk = {}
			currentLength = 0
		end
	end
	if #currentChunk > 0 then
		table.insert(chunks, currentChunk)
	end

	-- Fire all chunks in parallel
	local remaining = #chunks
	local done = Instance.new("BindableEvent")

	for _, chunk in ipairs(chunks) do
		task.spawn(function()
			local joined = table.concat(chunk, "\n")
			local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=" .. code .. "&dt=t&q=" .. hs:UrlEncode(joined)

			local success, response = pcall(function()
				return req({ Url = url, Method = "GET" })
			end)

			if success and response and response.StatusCode == 200 then
				local ok, data = pcall(function()
					return hs:JSONDecode(response.Body)
				end)
				if ok and data and data[1] then
					local translatedLines = {}
					for _, part in ipairs(data[1]) do
						if part[1] then
							table.insert(translatedLines, part[1])
						end
					end
					local fullTranslated = table.concat(translatedLines, "")
					local splitTranslated = string.split(fullTranslated, "\n")

					local cleaned = {}
					for _, line in ipairs(splitTranslated) do
						local trimmed = string.gsub(line, "^%s*(.-)%s*$", "%1")
						if trimmed ~= "" then
							table.insert(cleaned, trimmed)
						end
					end

					if #cleaned == #chunk then
						for idx, originalText in ipairs(chunk) do
							local val = cleaned[idx]
							self._translationCache[code][originalText] = val
							results[originalText] = val
						end
					else
						-- Fallback: fire individual requests in parallel
						local subRemaining = #chunk
						local subDone = Instance.new("BindableEvent")
						for _, originalText in ipairs(chunk) do
							task.spawn(function()
								local singleUrl = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=" .. code .. "&dt=t&q=" .. hs:UrlEncode(originalText)
								local singleSuccess, singleRes = pcall(function()
									return req({ Url = singleUrl, Method = "GET" })
								end)
								if singleSuccess and singleRes and singleRes.StatusCode == 200 then
									local ok2, data2 = pcall(function() return hs:JSONDecode(singleRes.Body) end)
									if ok2 and data2 and data2[1] and data2[1][1] and data2[1][1][1] then
										local val = string.gsub(data2[1][1][1], "^%s*(.-)%s*$", "%1")
										self._translationCache[code][originalText] = val
										results[originalText] = val
									else
										results[originalText] = originalText
									end
								else
									results[originalText] = originalText
								end
								subRemaining = subRemaining - 1
								if subRemaining <= 0 then
									subDone:Fire()
								end
							end)
						end
						if subRemaining > 0 then
							subDone.Event:Wait()
						end
						subDone:Destroy()
					end
				else
					for _, t in ipairs(chunk) do results[t] = t end
				end
			else
				for _, t in ipairs(chunk) do results[t] = t end
			end

			remaining = remaining - 1
			if remaining <= 0 then
				done:Fire()
			end
		end)
	end

	if remaining > 0 then
		done.Event:Wait()
	end
	done:Destroy()

	return results
end

function Library:UpdateLanguage(langName)
	if not self._autoLocalizable then return end
	self:PruneDeadElements()

	-- Re-check current language to avoid stale translations
	local currentLang = self.SettingsConfig and self.SettingsConfig.Language or "English"
	if langName ~= currentLang then return end

	local uniqueTexts = {}
	for labelObj, data in pairs(self._autoLocalizable) do
		if labelObj and labelObj.Parent then
			uniqueTexts[data.OriginalText] = true
		end
	end

	local textList = {}
	for t in pairs(uniqueTexts) do
		table.insert(textList, t)
	end

	-- For English, apply immediately without async (instant revert)
	if langName == "English" then
		for labelObj, data in pairs(self._autoLocalizable) do
			if labelObj and labelObj.Parent then
				if labelObj.Text ~= data.OriginalText then
					data.CurrentText = data.OriginalText
					labelObj.Text = data.OriginalText
				end
			end
		end
		return
	end

	-- For other languages, translate in parallel and apply progressively
	task.spawn(function()
		local translations = self:TranslateBatch(textList, langName)
		-- Re-check language hasn't changed while we were translating
		local stillCurrent = self.SettingsConfig and self.SettingsConfig.Language or "English"
		if stillCurrent ~= langName then return end
		for labelObj, data in pairs(self._autoLocalizable) do
			if labelObj and labelObj.Parent then
				local targetText = translations[data.OriginalText] or data.OriginalText
				if labelObj.Text ~= targetText then
					data.CurrentText = targetText
					labelObj.Text = targetText
				end
			end
		end
	end)
end

function Library:TriggerAutoSave()
	if self.SettingsConfig and self.SettingsConfig.AutoSaveSnapshots then
		if self._autoSaveDebounce then return end
		self._autoSaveDebounce = true

		local freq = self.SettingsConfig.AutoSaveFrequency or "Continuous"
		local delayTime = 0.5
		if freq == "10 seconds" then
			delayTime = 10
		elseif freq == "30 seconds" then
			delayTime = 30
		elseif freq == "1 minute" then
			delayTime = 60
		end

		task.delay(delayTime, function()
			self._autoSaveDebounce = false
			if self.SettingsConfig and self.SettingsConfig.AutoSaveSnapshots then
				local sync = self.SettingsConfig.SyncSnapshotsAcrossAccounts
				local folder = "mist/snapshots"
				if not sync then
					local localPlayer = game:GetService("Players").LocalPlayer
					local userId = localPlayer and localPlayer.UserId or "local"
					folder = folder .. "/" .. tostring(userId)
				else
					folder = folder .. "/shared"
				end
				pcall(function()
					if not isfolder("mist") then makefolder("mist") end
					if not isfolder("mist/snapshots") then makefolder("mist/snapshots") end
					if not isfolder(folder) then makefolder(folder) end
					local data = {}
					for flag, optionApi in pairs(self._optionsRegistry) do
						if optionApi and optionApi.Get then
							pcall(function()
								self._rawRegistry[flag] = optionApi:Get()
							end)
						end
					end
					for flag, val in pairs(self._rawRegistry) do
						pcall(function()
							if typeof(val) == "EnumItem" then
								data[flag] = { __type = "EnumItem", Name = val.Name }
							elseif typeof(val) == "Color3" then
								data[flag] = { __type = "Color3", R = val.R, G = val.G, B = val.B }
							else
								data[flag] = val
							end
						end)
					end
					data.__updated = os.date("%Y-%m-%d %H:%M")
					data.__timestamp = os.time()
					writefile(folder .. "/default.json", game:GetService("HttpService"):JSONEncode(data))
					if self._snapshotRows and self._snapshotRows["default"] then
						self._snapshotRows["default"].Timestamp = os.time()
					else
						if self.RefreshSnapshotsList then
							self:RefreshSnapshotsList()
						end
					end
				end)
			end
		end)
	end
end

Library.SaveSettings = LPH_JIT(function(self)
	local data = self.SettingsConfig or {}
	local serialData = {}
	for k, v in pairs(data) do
		serialData[k] = v
	end
	if self.ToggleKey then
		serialData.ToggleKey = self.ToggleKey.Name
	end

	-- Save Theme colors
	local themeData = {}
	for k, v in pairs(Theme) do
		if typeof(v) == "Color3" then
			themeData[k] = { R = v.R, G = v.G, B = v.B }
		end
	end
	serialData.ThemeCustom = themeData

	pcall(function()
		if not isfolder("mist") then makefolder("mist") end
		writefile("mist/settings.json", game:GetService("HttpService"):JSONEncode(serialData))
	end)
end)

Library.LoadSettings = LPH_JIT(function(self)
	if not isfile("mist/settings.json") then return end
	local ok, content = pcall(function() return readfile("mist/settings.json") end)
	if not ok or not content then return end
	
	local data
	local parseOk = pcall(function() data = game:GetService("HttpService"):JSONDecode(content) end)
	if not parseOk or not data then return end
	
	for k, v in pairs(data) do
		if k == "ToggleKey" then
			pcall(function()
				self.ToggleKey = Enum.KeyCode[v]
			end)
		elseif k == "ThemeCustom" then
			pcall(function()
				for colorKey, rgb in pairs(v) do
					if Theme[colorKey] then
						Theme[colorKey] = Color3.new(rgb.R, rgb.G, rgb.B)
					end
				end
				if v.CustomAccent then
					Theme.CustomAccent = Color3.new(v.CustomAccent.R, v.CustomAccent.G, v.CustomAccent.B)
				end
				if v.Accent then
					local col = Color3.new(v.Accent.R, v.Accent.G, v.Accent.B)
					self:UpdateAccent(col)
				end
			end)
		elseif self.SettingsConfig then
			self.SettingsConfig[k] = v
		end
	end
end)


local getSnapshotFolder = LPH_JIT(function(win)
	local sync = win.SettingsConfig and win.SettingsConfig.SyncSnapshotsAcrossAccounts
	if sync then
		return "mist/snapshots/shared"
	else
		local userId = game:GetService("Players").LocalPlayer and game:GetService("Players").LocalPlayer.UserId or "local"
		return "mist/snapshots/" .. tostring(userId)
	end
end)

function Library:SaveSnapshot(name)
	local folder = getSnapshotFolder(self)
	pcall(function()
		if not isfolder("mist") then makefolder("mist") end
		if not isfolder("mist/snapshots") then makefolder("mist/snapshots") end
		if not isfolder(folder) then makefolder(folder) end
	end)

	local data = {}
	for flag, optionApi in pairs(self._optionsRegistry) do
		if optionApi and optionApi.Get then
			pcall(function()
				self._rawRegistry[flag] = optionApi:Get()
			end)
		end
	end
	for flag, val in pairs(self._rawRegistry) do
		pcall(function()
			if typeof(val) == "EnumItem" then
				data[flag] = { __type = "EnumItem", Name = val.Name }
			elseif typeof(val) == "Color3" then
				data[flag] = { __type = "Color3", R = val.R, G = val.G, B = val.B }
			else
				data[flag] = val
			end
		end)
	end

	-- Save theme info in snapshot
	local themeData = {}
	for k, v in pairs(Theme) do
		if typeof(v) == "Color3" then
			themeData[k] = { R = v.R, G = v.G, B = v.B }
		end
	end
	data.__themeCustom = themeData

	data.__updated = os.date("%Y-%m-%d %H:%M")
	data.__timestamp = os.time()

	local filepath = folder .. "/" .. name .. ".json"
	local json = game:GetService("HttpService"):JSONEncode(data)
	local ok, err = pcall(function()
		writefile(filepath, json)
	end)
	if ok then
		if self._snapshotRows and self._snapshotRows[name:lower()] then
			self._snapshotRows[name:lower()].Timestamp = os.time()
		end
		self:Notify({ Title = "Snapshot Saved", Content = "Saved snapshot '" .. name .. "' successfully.", Duration = 3 })
	else
		self:Notify({ Title = "Save Error", Content = "Failed to write snapshot to disk: " .. tostring(err), Duration = 4 })
	end
end

function Library:LoadSnapshot(name)
	local folder = getSnapshotFolder(self)
	local filepath = folder .. "/" .. name .. ".json"
	if not isfile(filepath) then
		self:Notify({ Title = "Load Error", Content = "Snapshot file '" .. name .. "' does not exist.", Duration = 4 })
		return false
	end

	local ok, content = pcall(function() return readfile(filepath) end)
	if not ok or not content then
		self:Notify({ Title = "Load Error", Content = "Failed to read snapshot file from disk.", Duration = 4 })
		return false
	end

	local data
	local parseOk = pcall(function()
		data = game:GetService("HttpService"):JSONDecode(content)
	end)
	if not parseOk or not data then
		self:Notify({ Title = "Load Error", Content = "Failed to decode snapshot JSON.", Duration = 4 })
		return false
	end

	for flag, val in pairs(data) do
		local optionApi = self._optionsRegistry[flag]
		if optionApi and optionApi.Set then
			pcall(function()
				local parsedVal = val
				if typeof(val) == "table" and val.__type then
					if val.__type == "EnumItem" then
						parsedVal = Enum.KeyCode[val.Name] or Enum.KeyCode.Unknown
					elseif val.__type == "Color3" then
						parsedVal = Color3.new(val.R, val.G, val.B)
					end
				end
				optionApi:Set(parsedVal)
			end)
		end
	end

	if data.__themeCustom then
		pcall(function()
			for colorKey, rgb in pairs(data.__themeCustom) do
				if Theme[colorKey] then
					Theme[colorKey] = Color3.new(rgb.R, rgb.G, rgb.B)
				end
			end
			if data.__themeCustom.CustomAccent then
				Theme.CustomAccent = Color3.new(data.__themeCustom.CustomAccent.R, data.__themeCustom.CustomAccent.G, data.__themeCustom.CustomAccent.B)
			end
			if data.__themeCustom.Accent then
				local col = Color3.new(data.__themeCustom.Accent.R, data.__themeCustom.Accent.G, data.__themeCustom.Accent.B)
				self:UpdateAccent(col)
			end
		end)
		pcall(function()
			self:SaveSettings()
		end)
	end

	self:Notify({ Title = "Snapshot Loaded", Content = "Loaded snapshot '" .. name .. "' successfully.", Duration = 3 })
	return true
end

function Library:DeleteSnapshot(name)
	local folder = getSnapshotFolder(self)
	local filepath = folder .. "/" .. name .. ".json"
	if isfile(filepath) then
		local ok, err = pcall(function() delfile(filepath) end)
		if ok then
			self:Notify({ Title = "Snapshot Deleted", Content = "Deleted snapshot '" .. name .. "' successfully.", Duration = 3 })
			return true
		else
			self:Notify({ Title = "Delete Error", Content = "Failed to delete: " .. tostring(err), Duration = 4 })
		end
	end
	return false
end

-- Place / glue the top underline selector under a given pill. The selector is
-- re-snapped whenever pill layout shifts (AutomaticSize centering) so it is always
-- correct, even on the very first render before anything is clicked.
function Library:_PlaceUnderline(pill, animate)
	if not pill or not pill.Parent then return end

	-- AbsolutePosition/AbsoluteSize include the UIScale on the container;
	-- Position/Size offsets inside the topbar get scaled again, so undo it here.
	local scale = (self._uiScale and self._uiScale.Scale) or 1
	if scale <= 0 then scale = 1 end

	local rel = (pill.AbsolutePosition.X - self.TopBar.AbsolutePosition.X) / scale
	local w = pill.AbsoluteSize.X / scale
	if w <= 0 then return end
	self.UnderlineBar.Visible = true

	local targetWidth = math.max(16, w - 12)
	local targetX = rel + (w - targetWidth) / 2
	local targetHeight = 1.5

	-- Kill any in-flight tween so it can't overwrite a newer, correct placement
	if self._underlineTween then
		self._underlineTween:Cancel()
		self._underlineTween = nil
	end

	if animate then
		self._underlineTween = tween(self.UnderlineBar, 0.22, {
			Position = UDim2.new(0, targetX, 0, 31),
			Size = UDim2.new(0, targetWidth, 0, targetHeight)
		}, Enum.EasingStyle.Quint)
	else
		self.UnderlineBar.Position = UDim2.new(0, targetX, 0, 31)
		self.UnderlineBar.Size = UDim2.new(0, targetWidth, 0, targetHeight)
	end
end

-- Re-snap the underline to whichever pill is currently active
function Library:_RefreshUnderline(animate)
	local tab = self._activeTab
	if tab and tab._activePage and tab._activePage._pill then
		self:_PlaceUnderline(tab._activePage._pill, animate)
	end
end
----------------------------------------------------------------------
-- CUSTOM POPUP/MODAL SYSTEM (Springy Zoom + Fade)
----------------------------------------------------------------------
function Library:CreateModal(opts)
	opts = opts or {}
	local win = self
	local width = opts.Width or 500
	local height = opts.Height or 400

	-- Backdrop dimming overlay
	local dim = new("TextButton", {
		Name = "ModalDim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 1000,
		Parent = win.Gui
	})

	-- Modal card using CanvasGroup for perfect fading/zooming transitions
	local card = new("CanvasGroup", {
		Name = "ModalCard",
		Size = UDim2.fromOffset(width * 0.9, height * 0.9),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		Parent = dim
	})
	corner(card, 16)
	stroke(card, Theme.Stroke, 1, 0.4)

	-- Title Bar
	local titleBar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundTransparency = 1,
		Parent = card
	})
	pad(titleBar, 16, 0, 16, 0)

	local modalTitle = new("TextLabel", {
		Size = UDim2.new(1, -30, 1, 0),
		BackgroundTransparency = 1,
		Text = opts.Title or "Modal",
		FontFace = Fonts.Medium,
		TextSize = 18,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = titleBar
	})
	win:RegisterAutoLocalizable(modalTitle)

	local closeBtn = new("TextButton", {
		Size = UDim2.fromOffset(24, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		Text = "",
		Parent = titleBar
	})
	local closeIcon = iconX(closeBtn, Theme.SubText, 14)
	closeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	closeIcon.Position = UDim2.fromScale(0.5, 0.5)

	-- Header Separator line
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 48),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = card
	})

	-- Content scrollframe area
	local sframe = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -49),
		Position = UDim2.fromOffset(0, 49),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Theme.Accent,
		ScrollBarImageTransparency = 0.3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = card
	})
	pad(sframe, 16, 16, 16, 16)
	vlist(sframe, 14)

	local function close()
		tween(dim, 0.2, { BackgroundTransparency = 1 })
		tween(card, 0.2, {
			Size = UDim2.fromOffset(width * 0.9, height * 0.9),
			GroupTransparency = 1
		})
		task.delay(0.22, function()
			dim:Destroy()
		end)
	end

	closeBtn.MouseButton1Click:Connect(close)

	dim.MouseButton1Click:Connect(function()
		local mouse = UserInputService:GetMouseLocation()
		local p, s = card.AbsolutePosition, card.AbsoluteSize
		local inside = (mouse.X >= p.X and mouse.X <= p.X + s.X and mouse.Y >= p.Y and mouse.Y <= p.Y + s.Y)
		if not inside then
			close()
		end
	end)

	-- Pop animation
	tween(dim, 0.22, { BackgroundTransparency = 0.55 })
	tween(card, 0.26, {
		Size = UDim2.fromOffset(width, height),
		GroupTransparency = 0
	}, Enum.EasingStyle.Back)

	makeDraggable(titleBar, card, win)

	local modalSection = {}

	function modalSection:CreateSection(title)
		local wrap = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = sframe
		})
		vlist(wrap, 4)

		if title then
			local titleLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				Text = string.upper(title),
				FontFace = Fonts.Medium,
				TextSize = 14,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = wrap
			})
			win:RegisterAutoLocalizable(titleLbl)
		end

		local innerCard = new("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Parent = wrap
		})
		corner(innerCard, 12)
		local cardStroke = stroke(innerCard, Theme.Stroke, 1, 0.4)
		vlist(innerCard, 0)

		-- wrap in temporary parent wrapper to build rows
		return win:_CreateSection({
			_card = innerCard,
			_n = 0,
			Sections = {}
		}, nil, nil)
	end

	function modalSection:Close()
		close()
	end

	return modalSection
end

----------------------------------------------------------------------
-- TAB SYSTEM
----------------------------------------------------------------------
function Library:CreateTab(o)
	o = o or {}
	local win = self
	local tab = {
		Pages = {},
		Pills = {},
		_activePage = nil,
		Window = win
	}

	local bottom = (o.Bottom == true)
	local cluster = bottom and win._botCluster or win._topCluster
	local order

	if bottom then
		win._botCount = win._botCount + 1
		order = win._botCount
	else
		win._topCount = win._topCount + 1
		order = 10 + win._topCount
	end

	-- Sidebar Tab Button
	local btn = new("TextButton", {
		Name = "Tab_" .. (o.Name or "tab"),
		Size = UDim2.fromOffset(32, 32),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		Parent = cluster
	})

	-- Filled accent tile shown behind the icon when the tab is active.
	-- Starts fully transparent; tweens in on activate / hover.
	local highlight = new("Frame", {
		Name = "Highlight",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = btn
	})
	corner(highlight, 9)

	local highlightGradient = new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Accent),
			ColorSequenceKeypoint.new(1, Theme.AccentDim)
		}),
		Parent = highlight
	})

	-- Sidebar indicator (vertical line on the left side of the tab)
	local indicator = new("Frame", {
		Name = "Indicator",
		Size = UDim2.fromOffset(4, 0),
		Position = UDim2.new(0, -8, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = btn
	})
	corner(indicator, 2)

	-- Accent glow that fades in only while the tab is active (behind the selector indicator)
	local hlGlow = new("ImageLabel", {
		Name = "TabGlow",
		BackgroundTransparency = 1,
		Image = "rbxassetid://5538771868",
		ImageColor3 = Theme.AccentDim,
		ImageTransparency = 1, -- starts invisible
		Size = UDim2.new(1, 16, 1, 16), -- soft glow around the indicator
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3, -- behind indicator (ZIndex 4)
		Parent = indicator
	})

	local iconColor = Theme.SubText
	local glyph

	local iconData = win:GetCustomIcon(o.Image)
	if iconData then
		glyph = new("ImageLabel", {
			Size = UDim2.fromOffset(22, 22),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundTransparency = 1,
			Image = iconData.Url,
			ImageRectOffset = iconData.ImageRectOffset,
			ImageRectSize = iconData.ImageRectSize,
			ImageColor3 = iconColor,
			ZIndex = 3,
			Parent = btn
		})
	else
		glyph = new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = string.upper(string.sub(o.Name or "?", 1, 1)),
			FontFace = Fonts.Bold,
			TextSize = 16,
			TextColor3 = iconColor,
			ZIndex = 3,
			Parent = btn
		})
	end

	-- Tab Container Frame
	local sframe = new("ScrollingFrame", {
		Name = "Body_" .. (o.Name or "tab"),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = Theme.Accent,
		ScrollBarImageTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Visible = false,
		Parent = win.Body
	})
	pad(sframe, 4, 0, 8, 0)
	tab.Body = sframe

	local glyphProp = glyph:IsA("TextLabel") and "TextColor3" or "ImageColor3"

	local function setActiveVisual(active)
		btn:SetAttribute("active", active)
		highlightGradient.Enabled = active
		highlight.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or Theme.Hover
		tween(highlight, 0.18, {
			BackgroundTransparency = active and 0 or 1
		})
		tween(hlGlow, 0.2, { ImageTransparency = active and 0.8 or 1 })
		tween(glyph, 0.15, { [glyphProp] = active and Theme.Window or Theme.SubText })
		tween(indicator, 0.18, {
			BackgroundTransparency = active and 0 or 1,
			Size = active and UDim2.fromOffset(4, 16) or UDim2.fromOffset(4, 0)
		})
	end

	local function activate()
		if win._activeTab == tab then
			return
		end

		if win._activeTab then
			win._activeTab.Body.Visible = false
			win._activeTab._setVisual(false)
			for _, p in ipairs(win._activeTab.Pills) do
				p.Visible = false
			end
		end

		win._activeTab = tab
		sframe.Visible = true
		setActiveVisual(true)

		for _, p in ipairs(tab.Pills) do
			p.Visible = true
		end
		local hasPills = (#tab.Pills > 0)
		win.PillHolder.Visible = hasPills
		win.TopBar.Visible = hasPills
		if hasPills then
			win.Body.Position = UDim2.fromOffset(0, 48)
			win.Body.Size = UDim2.new(1, 0, 1, -48)
		else
			win.Body.Position = UDim2.fromOffset(0, 0)
			win.Body.Size = UDim2.new(1, 0, 1, 0)
		end

		-- Slide the top underline selector to this tab's active sub-page
		if tab._activePage and tab._activePage._pill then
			task.defer(function()
				-- place immediately (no slide from the previous tab's pill)...
				win:_PlaceUnderline(tab._activePage._pill, false)
				-- ...then once more after the layout has actually settled
				RunService.RenderStepped:Wait()
				if win._activeTab == tab then
					win:_RefreshUnderline(false)
				end
			end)
		else
			win.UnderlineBar.Visible = false
		end
	end

	tab._setVisual = setActiveVisual
	tab._activate = activate

	btn.MouseEnter:Connect(function()
		if not btn:GetAttribute("active") then
			highlightGradient.Enabled = false
			highlight.BackgroundColor3 = Theme.Hover
			tween(highlight, 0.12, { BackgroundTransparency = 0.0 })
			tween(glyph, 0.12, { [glyphProp] = Theme.Text })
		end
	end)

	btn.MouseLeave:Connect(function()
		if not btn:GetAttribute("active") then
			tween(highlight, 0.12, { BackgroundTransparency = 1 })
			tween(glyph, 0.12, { [glyphProp] = Theme.SubText })
		end
	end)

	btn.MouseButton1Click:Connect(activate)

	function tab:CreatePage(name, columns)
		return win:_CreatePage(tab, name, columns)
	end

	function tab:CreateSection(title, side)
		if not tab._defaultPage then
			tab._defaultPage = win:_CreatePage(tab, nil)
		end
		return tab._defaultPage:CreateSection(title, side)
	end

	table.insert(win.Tabs, tab)

	-- Accent sweep: the active tile + its glow track the live accent colour
	table.insert(win._accentElements, { Object = highlightGradient })
	table.insert(win._accentElements, { Object = hlGlow, Property = "ImageColor3", State = "AccentDim" })
	table.insert(win._accentElements, { Object = indicator, Property = "BackgroundColor3", State = "Accent" })

	if not win._activeTab then
		task.defer(activate)
	end

	return tab
end

----------------------------------------------------------------------
-- PAGE SYSTEM (top pill page + two-column board)
----------------------------------------------------------------------
function Library:_CreatePage(tab, name, columns)
	local win = self
	columns = columns or 2
	local page = {
		Sections = {},
		Tab = tab
	}

	local board = new("Frame", {
		Name = "Page_" .. (name or "default"),
		Size = UDim2.new(1, -4, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = (name == nil),
		Parent = tab.Body
	})

	page._columns = columns
	page._n = 0

	if columns == 1 then
		-- Single full-width column (used by Settings: General / Theme / Snapshots)
		vlist(board, 10)
		page._single = board
	else
		-- Two column board
		local cols = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = board
		})

		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
			Parent = cols
		})

		local leftCol = new("Frame", {
			Size = UDim2.new(0.5, -5, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Parent = cols
		})

		local rightCol = new("Frame", {
			Size = UDim2.new(0.5, -5, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Parent = cols
		})

		vlist(leftCol, 10)
		vlist(rightCol, 10)

		page._left = leftCol
		page._right = rightCol
	end

	if name then
		local pill = new("TextButton", {
			Name = "Pill_" .. name,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = name,
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.SubText,
			ZIndex = 3,
			LayoutOrder = #tab.Pills + 1,
			Parent = win.PillHolder
		})
		win:RegisterAutoLocalizable(pill)

		table.insert(tab.Pills, pill)

		local function activatePage()
			if tab._activePage == page then
				return
			end

			if tab._activePage then
				tab._activePage.Board.Visible = false
				tab._activePage._pill:SetAttribute("active", false)
				tween(tab._activePage._pill, 0.15, {
					TextColor3 = Theme.SubText
				})
			end

			tab._activePage = page
			board.Visible = true
			pill:SetAttribute("active", true)
			tween(pill, 0.15, { TextColor3 = Theme.Accent })

			-- Slide underline to this pill once layout has settled
			task.defer(function()
				win:_PlaceUnderline(pill, true)
			end)
		end

		page._pill = pill
		pill.MouseButton1Click:Connect(activatePage)

		-- Keep the underline glued to the active pill whenever the pill row
		-- re-centres (AutomaticSize shifts every pill as more are added). This is
		-- what makes the selector correct on first render, before any click.
		local function glueUnderline()
			if win._activeTab == tab and tab._activePage == page then
				win:_PlaceUnderline(pill, false)
			end
		end
		pill:GetPropertyChangedSignal("AbsolutePosition"):Connect(glueUnderline)
		pill:GetPropertyChangedSignal("AbsoluteSize"):Connect(glueUnderline)

		pill.MouseEnter:Connect(function()
			if tab._activePage ~= page then
				tween(pill, 0.12, { TextColor3 = Theme.Text })
			end
		end)

		pill.MouseLeave:Connect(function()
			if tab._activePage ~= page then
				tween(pill, 0.12, { TextColor3 = Theme.SubText })
			end
		end)

		table.insert(win._accentElements, { Object = pill, Property = "TextColor3", State = "TabActiveState", Button = pill })

		if not tab._activePage then
			task.defer(activatePage)
		end
	end

	page.Board = board

	function page:CreateSection(title, side, translationKey, borderless)
		return win:_CreateSection(page, title, side, translationKey, borderless)
	end

	table.insert(tab.Pages, page)
	return page
end

----------------------------------------------------------------------
-- SECTION SYSTEM (card columns setup)
----------------------------------------------------------------------
function Library:_CreateSection(page, title, side, translationKey, borderless)
	local win = self

	local innerCard = page._card
	local section

	if not innerCard then
		page._n = page._n + 1
		local col
		if page._columns == 1 then
			col = page._single
		elseif side == "Left" then
			col = page._left
		elseif side == "Right" then
			col = page._right
		else
			col = (page._n % 2 == 1) and page._left or page._right
		end

		local wrap = new("Frame", {
			Name = "Sec_" .. (title or "s"),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = page._n,
			Parent = col
		})
		vlist(wrap, 4)

		local titleLbl
		if title then
			titleLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				Text = string.upper(title),
				FontFace = Fonts.Medium,
				TextSize = 14,
				TextColor3 = Theme.Muted,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
				Parent = wrap
			})
			win:RegisterAutoLocalizable(titleLbl)
		end

		innerCard = new("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = borderless and 1 or 0,
			BorderSizePixel = 0,
			LayoutOrder = 1,
			Parent = wrap
		})
		corner(innerCard, 12)
			if not borderless then
				local cardStroke = stroke(innerCard, Theme.Stroke, 1, 0.4)
			else
				pad(innerCard, 2, 2, 2, 2)
			end
		vlist(innerCard, borderless and 10 or 0)
	end

	section = {
		_card = innerCard,
		_n = 0
	}

	-- base row: left (title+desc) + right (control mount)
	local function row(t, d, ctrlW)
		section._n = section._n + 1

		local r = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Hover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = section._n,
			Parent = innerCard
		})
		pad(r, 16, 8, 16, 8)

		r.MouseEnter:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 0 })
		end)

		r.MouseLeave:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 1 })
		end)

		if section._n > 1 then
			new("Frame", {
				Size = UDim2.new(1, 32, 0, 1),
				Position = UDim2.new(0, -16, 0, -8),
				BackgroundColor3 = Theme.Stroke,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				Parent = r
			})
		end

		local left = new("Frame", {
			Size = UDim2.new(1, -(ctrlW or 60) - 14, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = r
		})
		vlist(left, 3)

		local titleLbl = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = t or "",
			FontFace = Fonts.Medium,
			TextSize = 16,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			LayoutOrder = 0,
			Parent = left
		})
		win:RegisterAutoLocalizable(titleLbl)

		local descLbl
		if d then
			descLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = d,
				FontFace = Fonts.Regular,
				TextSize = 14,
				TextColor3 = Theme.SubText,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextWrapped = true,
				LayoutOrder = 1,
				Parent = left
			})
			win:RegisterAutoLocalizable(descLbl)
		end

		local right = new("Frame", {
			Size = UDim2.fromOffset(ctrlW or 60, 30),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = r
		})

		return r, right, titleLbl, descLbl
	end

	------------------------------------------------------------------
	-- TOGGLE COMPONENT
	------------------------------------------------------------------
	function section:CreateToggle(c)
		c = c or {}
		local changed
		local function fireCallback(val)
			if c.Callback then
				task.spawn(c.Callback, val)
			end
			if changed then
				task.spawn(changed, val)
			end
		end

		local flag = c.Flag or c.Title
		local state = (c.Default == true)
		if flag and win._optionsRegistry[flag] then
			state = (win._optionsRegistry[flag]:Get() == true)
		end

		local r, right, titleLbl, descLbl = row(c.Title, c.Desc, 40)
		right.Size = UDim2.fromOffset(40, 22)

		local track = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff,
			BackgroundTransparency = 0,
			AutoButtonColor = false,
			Text = "",
			Parent = right
		})
		corner(track, 11)

		local knob = new("Frame", {
			Size = UDim2.fromOffset(16, 16),
			Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8),
			BackgroundColor3 = Theme.Knob,
			BorderSizePixel = 0,
			Parent = track
		})
		corner(knob, 8)

		local api = {}

		local function set(v, fire)
			state = v
			tween(track, 0.16, {
				BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff
			})
			tween(knob, 0.18, {
				Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
			}, Enum.EasingStyle.Back)

			if fire ~= false then
				fireCallback(state)
			end
			win:TriggerAutoSave()
		end

		track.MouseButton1Click:Connect(function()
			set(not state)
		end)

		function api:Set(v)
			set(v)
		end

		function api:Get()
			return state
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		local flag = c.Flag or c.Title
		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, true)

		table.insert(win._accentElements, { Object = track, Property = "BackgroundColor3", State = "ToggleActiveState", ToggleApi = api })

		if state then
			fireCallback(state)
		end

		return api
	end

	------------------------------------------------------------------
	-- DROPDOWN COMPONENT (overlay popup)
	------------------------------------------------------------------
	function section:CreateDropdown(c)
		c = c or {}
		local changed
		local function fireCallback(val)
			if c.Callback then
				task.spawn(c.Callback, val)
			end
			if changed then
				task.spawn(changed, val)
			end
		end

		local options = c.Options or {}
		local flag = c.Flag or c.Title
		local dw = c.Width or 160

		local value
		if c.Multi then
			value = {}
			if type(c.Default) == "table" then
				for _, v in ipairs(c.Default) do
					value[v] = true
				end
			elseif c.Default ~= nil then
				value[c.Default] = true
			end
		else
			value = c.Default or options[1]
		end

		local function getDisplayText()
			if c.Multi then
				local selected = {}
				for _, opt in ipairs(options) do
					if value[opt] then
						table.insert(selected, tostring(opt))
					end
				end
				if #selected == 0 then
					return c.Placeholder or "Select"
				end
				return table.concat(selected, ", ")
			else
				return tostring(value or c.Placeholder or "Select")
			end
		end

		local api = {}
		api.Values = options
		api._LegacyMultiSelect = c.Multi == true

		if flag and win._optionsRegistry[flag] then
			local saved = win._optionsRegistry[flag]:Get()
			if c.Multi then
				value = {}
				if type(saved) == "table" then
					for k, v in pairs(saved) do
						-- Supports both array style { "All" } and map style { All = true }
						if type(v) == "string" then
							value[v] = true
						elseif type(k) == "string" and v == true then
							value[k] = true
						end
					end
				elseif saved ~= nil then
					value[saved] = true
				end
			else
				value = saved
			end
		end

		local r, right, titleLbl, descLbl = row(c.Title, c.Desc, dw)
		right.Size = UDim2.fromOffset(dw, 30)

		local box = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Field,
			AutoButtonColor = false,
			Text = "",
			Parent = right
		})
		corner(box, 9)
		stroke(box, Theme.Stroke, 1, 0.4)

		local lbl = new("TextLabel", {
			Size = UDim2.new(1, -36, 1, 0),
			Position = UDim2.fromOffset(12, 0),
			BackgroundTransparency = 1,
			Text = getDisplayText(),
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = box
		})
		win:RegisterAutoLocalizable(lbl)

		local chevHold = new("Frame", {
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = box
		})

		local chev = iconChevron(chevHold, Theme.SubText, 0, 13)
		chev.AnchorPoint = Vector2.new(0.5, 0.5)
		chev.Position = UDim2.new(0.5, 0, 0.5, 0)

		local open = false
		local menu = nil
		local bgBtn = nil

		local function closeMenu()
			if menu then
				local m = menu
				menu = nil
				local scale = m:FindFirstChildOfClass("UIScale")
				if scale then
					tween(scale, 0.15, { Scale = 0.9 }, Enum.EasingStyle.Quad)
				end
				tween(m, 0.15, { GroupTransparency = 1 }, Enum.EasingStyle.Quad)
				task.delay(0.16, function()
					m:Destroy()
				end)
			end
			if bgBtn then
				bgBtn:Destroy()
				bgBtn = nil
			end
			open = false
			tween(chev, 0.15, { Rotation = 0 })
		end

		local function openMenu()
			open = true
			tween(chev, 0.15, { Rotation = 180 })

			bgBtn = new("TextButton", {
				Name = "DropdownCloseBg",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 500,
				Parent = win.Overlay
			})
			bgBtn.MouseButton1Click:Connect(closeMenu)

			menu = new("CanvasGroup", {
				BackgroundColor3 = Theme.Card,
				BorderSizePixel = 0,
				ZIndex = 501,
				Parent = win.Overlay,
				Size = UDim2.fromOffset(box.AbsoluteSize.X, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				GroupTransparency = 1, -- start faded out
				Position = UDim2.fromOffset(
					box.AbsolutePosition.X,
					box.AbsolutePosition.Y + box.AbsoluteSize.Y + 6
				)
			})
			corner(menu, 9)
			stroke(menu, Theme.Stroke, 1, 0.4)
			pad(menu, 4, 4, 4, 4)
			vlist(menu, 2)

			local menuScale = new("UIScale", {
				Scale = 0.9,
				Parent = menu
			})
			tween(menuScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
			tween(menu, 0.16, { GroupTransparency = 0 })

			local optionButtons = {}

			local searchBox = nil
			local searchContainer = nil
			if c.Searchable then
				searchContainer = new("Frame", {
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundColor3 = Theme.Field,
					BorderSizePixel = 0,
					LayoutOrder = -1,
					Parent = menu
				})
				corner(searchContainer, 6)
				stroke(searchContainer, Theme.Stroke, 1, 0.4)
				pad(searchContainer, 8, 0, 8, 0)

				searchBox = new("TextBox", {
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = "",
					PlaceholderText = "Search...",
					PlaceholderColor3 = Theme.Muted,
					FontFace = Fonts.Medium,
					TextSize = 13,
					TextColor3 = Theme.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
					ClearTextOnFocus = false,
					Parent = searchContainer
				})
				task.defer(function()
					searchBox:CaptureFocus()
				end)
			end

			for i, opt in ipairs(options) do
				local it = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundColor3 = Theme.CardHover,
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Text = tostring(opt),
					FontFace = Fonts.Regular,
					TextSize = 13,
					TextColor3 = (c.Multi and value[opt] or (not c.Multi and opt == value)) and Theme.Accent or Theme.SubText,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 502,
					LayoutOrder = i,
					Parent = menu
				})
				corner(it, 6)
				pad(it, 10, 0, 10, 0)
				win:RegisterAutoLocalizable(it)

				optionButtons[opt] = it

				it.MouseEnter:Connect(function()
					tween(it, 0.1, { BackgroundTransparency = 0 })
				end)

				it.MouseLeave:Connect(function()
					tween(it, 0.1, { BackgroundTransparency = 1 })
				end)

				it.MouseButton1Click:Connect(function()
					if c.Multi then
						if value[opt] then
							value[opt] = nil
						else
							value[opt] = true
						end
						it.TextColor3 = value[opt] and Theme.Accent or Theme.SubText

						local textVal = getDisplayText()
						local lblData = win._autoLocalizable and win._autoLocalizable[lbl]
						if lblData then
							lblData.OriginalText = textVal
							lblData.CurrentText = textVal
						end
						lbl.Text = textVal

						fireCallback(api:Get())
						win:TriggerAutoSave()
					else
						value = opt
						local lblData = win._autoLocalizable and win._autoLocalizable[lbl]
						if lblData then
							lblData.OriginalText = tostring(opt)
							lblData.CurrentText = tostring(opt)
						end
						lbl.Text = tostring(opt)
						closeMenu()
						fireCallback(opt)
						win:TriggerAutoSave()
					end
				end)
			end

			if searchBox then
				local searchConn = searchBox:GetPropertyChangedSignal("Text"):Connect(function()
					local filter = searchBox.Text:lower()
					for opt, btn in pairs(optionButtons) do
						local txt = tostring(opt):lower()
						if txt:find(filter, 1, true) then
							btn.Visible = true
						else
							btn.Visible = false
						end
					end
				end)
				win:TrackConnection(searchConn)
			end
		end

		box.MouseButton1Click:Connect(function()
			if open then
				closeMenu()
			else
				openMenu()
			end
		end)

		function api:Set(v)
			if c.Multi then
				value = {}
				if type(v) == "table" then
					for _, item in ipairs(v) do
						value[item] = true
					end
				elseif v ~= nil then
					value[v] = true
				end
			else
				value = v
			end
			local textVal = getDisplayText()
			local lblData = win._autoLocalizable and win._autoLocalizable[lbl]
			if lblData then
				lblData.OriginalText = textVal
				lblData.CurrentText = textVal
			end
			lbl.Text = textVal
			fireCallback(api:Get())
			win:TriggerAutoSave()
		end

		function api:Get()
			if c.Multi then
				local selected = {}
				for _, opt in ipairs(options) do
					if value[opt] then
						table.insert(selected, opt)
					end
				end
				return selected
			else
				return value
			end
		end

		function api:SetOptions(o)
			options = o
			api.Values = o
			if open then
				closeMenu()
			end
		end

		function api:ClearOptions()
			options = {}
			api.Values = {}
			if c.Multi then
				value = {}
			else
				value = nil
			end
			local textVal = getDisplayText()
			local lblData = win._autoLocalizable and win._autoLocalizable[lbl]
			if lblData then
				lblData.OriginalText = textVal
				lblData.CurrentText = textVal
			end
			lbl.Text = textVal
			if open then
				closeMenu()
			end
			fireCallback(api:Get())
			win:TriggerAutoSave()
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, false)

		return api
	end

	------------------------------------------------------------------
	-- COMPACT SIDE-BY-SIDE SLIDER
	------------------------------------------------------------------
	function section:CreateSlider(c)
		c = c or {}
		local changed
		local function fireCallback(val)
			if c.Callback then
				task.spawn(c.Callback, val)
			end
			if changed then
				task.spawn(changed, val)
			end
		end

		local min = c.Min or 0
		local max = c.Max or 100
		local increment = tonumber(c.Increment) or 1
		local flag = c.Flag or c.Title
		local suffix = c.Suffix or ""
		local decimals = c.Decimals
		if decimals == nil then
			decimals = c.Rounding
		end
		if decimals ~= nil then
			decimals = math.max(0, math.floor(tonumber(decimals) or 0))
		end

		local function normalizeValue(raw)
			local n = math.clamp(tonumber(raw) or min, min, max)
			if increment > 0 then
				n = min + math.floor(((n - min) / increment) + 0.5) * increment
			end
			if decimals ~= nil then
				local mult = 10 ^ decimals
				n = math.floor(n * mult + 0.5) / mult
			else
				n = math.floor(n + 0.5)
			end
			return math.clamp(n, min, max)
		end

		local function valueToRel(v)
			if max == min then
				return 0
			end
			return math.clamp((v - min) / (max - min), 0, 1)
		end

		local value = normalizeValue(c.Default or min)
		if flag and win._optionsRegistry[flag] then
			value = normalizeValue(win._optionsRegistry[flag]:Get() or value)
		end

		-- Stacked, full-width slider: title + value chip on top, track below.
		section._n = section._n + 1
		local r = new("Frame", {
			Name = "Slider",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Hover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = section._n,
			Parent = innerCard
		})
		pad(r, 16, 8, 16, 9)

		r.MouseEnter:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 0 })
		end)

		r.MouseLeave:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 1 })
		end)

		if section._n > 1 then
			new("Frame", {
				Size = UDim2.new(1, 32, 0, 1),
				Position = UDim2.new(0, -16, 0, -8),
				BackgroundColor3 = Theme.Stroke,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				Parent = r
			})
		end

		local container = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = r
		})
		vlist(container, 10)

		-- Header (title + desc on the left, value chip pinned right)
		local header = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 0,
			Parent = container
		})

		local txt = new("Frame", {
			Size = UDim2.new(1, -78, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = header
		})
		vlist(txt, 3)

		local titleLbl = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = c.Title or "",
			FontFace = Fonts.Medium,
			TextSize = 16,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 0,
			Parent = txt
		})
		win:RegisterAutoLocalizable(titleLbl)

		local descLbl
		if c.Desc then
			descLbl = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Text = c.Desc,
				FontFace = Fonts.Regular,
				TextSize = 14,
				TextColor3 = Theme.SubText,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextWrapped = true,
				LayoutOrder = 1,
				Parent = txt
			})
			win:RegisterAutoLocalizable(descLbl)
		end

		-- Value chip
		local chip = new("Frame", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 24),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, -2),
			BackgroundColor3 = Theme.Field,
			BackgroundTransparency = 0.25,
			Parent = header
		})
		corner(chip, 7)
		stroke(chip, Theme.Stroke, 1, 0.4)
		pad(chip, 9, 0, 9, 0)
		local valLbl = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 24),
			BackgroundTransparency = 1,
			Text = tostring(value) .. suffix,
			FontFace = Fonts.Medium,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = chip
		})

		-- Full-width track
		local trackHolder = new("Frame", {
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Parent = container
		})

		local track = new("Frame", {
			Size = UDim2.new(1, 0, 0, 6),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = Theme.ToggleOff,
			BorderSizePixel = 0,
			Parent = trackHolder
		})
		corner(track, 3)

		local rel0 = valueToRel(value)
		local fill = new("Frame", {
			Size = UDim2.new(rel0, 0, 1, 0),
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			Parent = track
		})
		corner(fill, 3)

		local knob = new("Frame", {
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(rel0, 0, 0.5, 0),
			BackgroundColor3 = Theme.Accent,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = track
		})
		corner(knob, 7)
		stroke(knob, Theme.Black, 1, 0.6)

		local hit = new("TextButton", {
			Size = UDim2.new(1, 0, 3.4, 0),
			Position = UDim2.new(0, 0, -1.2, 0),
			BackgroundTransparency = 1,
			Text = "",
			Parent = track
		})

		local api = {}
		local dragging = false

		local function setFromX(px)
			local relv = math.clamp((px - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
			local raw = min + (max - min) * relv
			value = normalizeValue(raw)
			relv = valueToRel(value)

			fill.Size = UDim2.new(relv, 0, 1, 0)
			knob.Position = UDim2.new(relv, 0, 0.5, 0)
			valLbl.Text = tostring(value) .. suffix

			if c.Callback then
				task.spawn(c.Callback, value)
			end
			if changed then
				task.spawn(changed, value)
			end
			win:TriggerAutoSave()
		end

		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				setFromX(i.Position.X)
			end
		end)

		win:TrackConnection(UserInputService.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))

		win:TrackConnection(UserInputService.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				setFromX(i.Position.X)
			end
		end))

		function api:Set(v)
			value = normalizeValue(v)
			local relv = valueToRel(value)
			tween(fill, 0.22, { Size = UDim2.new(relv, 0, 1, 0) }, Enum.EasingStyle.Quad)
			tween(knob, 0.22, { Position = UDim2.new(relv, 0, 0.5, 0) }, Enum.EasingStyle.Quad)
			valLbl.Text = tostring(value) .. suffix

			fireCallback(value)
			win:TriggerAutoSave()
		end

		function api:Get()
			return value
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		local flag = c.Flag or c.Title
		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, false)

		table.insert(win._accentElements, { Object = fill, Property = "BackgroundColor3", State = "Accent" })
		table.insert(win._accentElements, { Object = knob, Property = "BackgroundColor3", State = "Accent" })

		return api
	end

	------------------------------------------------------------------
	-- KEYBIND COMPONENT
	------------------------------------------------------------------
	function section:CreateKeybind(c)
		c = c or {}
		local changed
		local function fireChanged(k)
			if c.Changed then
				task.spawn(c.Changed, k)
			end
			if changed then
				task.spawn(changed, k)
			end
		end

		local flag = c.Flag or c.Title
		local key = c.Default or Enum.KeyCode.RightControl
		if flag and win._optionsRegistry[flag] then
			key = win._optionsRegistry[flag]:Get() or key
		end

		local function keyName(k)
			if not k or k == Enum.KeyCode.Unknown then return "None" end
			return k.Name
		end

		local r, right, titleLbl, descLbl = row(c.Title, c.Desc, 110)
		right.Size = UDim2.fromOffset(110, 28)

		local b = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Field,
			AutoButtonColor = false,
			Text = keyName(key),
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.Text,
			Parent = right
		})
		corner(b, 9)
		stroke(b, Theme.Stroke, 1, 0.4)

		local listening = false
		local api = {}

		b.MouseButton1Click:Connect(function()
			listening = true
			b.Text = "..."
			tween(b, 0.12, { TextColor3 = Theme.Accent })
		end)

		win:TrackConnection(UserInputService.InputBegan:Connect(function(i, gpe)
			if listening and (i.UserInputType == Enum.UserInputType.Keyboard or i.UserInputType == Enum.UserInputType.MouseButton2) then
				listening = false
				-- Backspace / Escape clears the bind to "None"
				if i.KeyCode == Enum.KeyCode.Backspace or i.KeyCode == Enum.KeyCode.Escape then
					key = Enum.KeyCode.Unknown
				else
					key = i.KeyCode
				end
				b.Text = keyName(key)
				tween(b, 0.12, { TextColor3 = Theme.Text })

				fireChanged(key)
				win:TriggerAutoSave()
			elseif not gpe and not listening and key ~= Enum.KeyCode.Unknown and i.KeyCode == key then
				if c.Callback then
					task.spawn(c.Callback)
				end
			end
		end))

		function api:Set(k)
			if typeof(k) == "string" then
				local ok, parsed = pcall(function() return Enum.KeyCode[k] end)
				key = ok and parsed or Enum.KeyCode.Unknown
			else
				key = k
			end
			b.Text = keyName(key)
			fireChanged(key)
			win:TriggerAutoSave()
		end

		function api:Get()
			return key
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		local flag = c.Flag or c.Title
		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, false)

		return api
	end

	------------------------------------------------------------------
	-- BUTTON COMPONENT (lime action chip)
	------------------------------------------------------------------
	function section:CreateButton(c)
		c = c or {}

		-- Row action = a bare play triangle on the right (muted, brightens on hover).
		local r, right = row(c.Title, c.Desc, 24)
		right.Size = UDim2.fromOffset(24, 24)

		local hit = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 3,
			Parent = r
		})

		local tri = iconPlay(right, Theme.SubText, 16)

		hit.MouseEnter:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 0 })
			tween(tri, 0.12, { ImageColor3 = Theme.Accent })
		end)

		hit.MouseLeave:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 1 })
			tween(tri, 0.12, { ImageColor3 = Theme.SubText })
		end)

		hit.MouseButton1Click:Connect(function()
			-- brief press feedback
			tri.ImageColor3 = Theme.AccentDim
			task.delay(0.12, function() tri.ImageColor3 = Theme.SubText end)
			if c.Callback then
				task.spawn(c.Callback)
			end
		end)

		local proxy = setmetatable({
			SetVisible = function(self, v)
				r.Visible = v
			end
		}, {
			__index = function(_, k)
				return r[k]
			end,
			__newindex = function(_, k, v)
				r[k] = v
			end
		})

		return proxy
	end

	------------------------------------------------------------------
	-- INPUT COMPONENT
	------------------------------------------------------------------
	function section:CreateInput(c)
		c = c or {}
		local changed
		local function fireCallback(val)
			if c.Callback then
				task.spawn(c.Callback, val)
			end
			if changed then
				task.spawn(changed, val)
			end
		end

		local flag = c.Flag or c.Title
		if flag and win._optionsRegistry[flag] then
			c.Default = win._optionsRegistry[flag]:Get() or c.Default
		end

		local r, right, titleLbl, descLbl = row(c.Title, c.Desc, 150)
		right.Size = UDim2.fromOffset(150, 30)

		local box = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Field,
			BorderSizePixel = 0,
			Parent = right
		})
		corner(box, 9)
		stroke(box, Theme.Stroke, 1, 0.4)

		local tb = new("TextBox", {
			Size = UDim2.new(1, -16, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			Text = c.Default or "",
			PlaceholderText = c.Placeholder or "",
			PlaceholderColor3 = Theme.Muted,
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = box
		})

		tb.FocusLost:Connect(function()
			fireCallback(tb.Text)
			win:TriggerAutoSave()
		end)

		local api = {}

		function api:Set(v)
			tb.Text = v
			fireCallback(v)
			win:TriggerAutoSave()
		end

		function api:Get()
			return tb.Text
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		local flag = c.Flag or c.Title
		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, false)

		return api
	end

	------------------------------------------------------------------
	-- COLOR SELECTOR COMPONENT (Grid picker popup)
	------------------------------------------------------------------
	function section:CreateColorSelector(c)
		c = c or {}
		local changed
		local function fireCallback(val)
			if c.Callback then
				task.spawn(c.Callback, val)
			end
			if changed then
				task.spawn(changed, val)
			end
		end

		local flag = c.Flag or c.Title
		local value = c.Default or Theme.Accent
		if flag and win._optionsRegistry[flag] then
			local existing = win._optionsRegistry[flag]:Get()
			if typeof(existing) == "Color3" then
				value = existing
			end
		end
		local h, s, v = value:ToHSV()

		local r, right, titleLbl, descLbl = row(c.Title, c.Desc, 32)
		right.Size = UDim2.fromOffset(32, 32)

		local btn = new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = value,
			AutoButtonColor = false,
			Text = "",
			Parent = right
		})
		corner(btn, 8)
		stroke(btn, Theme.Stroke, 1.5, 0.4)

		local open = false
		local pickerPanel = nil
		local bgBtn = nil
		
		local hueKnob, satKnob, valKnob
		local satGradient, valGradient
		local hexInput

		local function closePicker()
			if pickerPanel then pickerPanel:Destroy() pickerPanel = nil end
			if bgBtn then bgBtn:Destroy() bgBtn = nil end
			hueKnob = nil
			satKnob = nil
			valKnob = nil
			satGradient = nil
			valGradient = nil
			hexInput = nil
			open = false
		end

		local function updateColor()
			local col = Color3.fromHSV(h, s, v)
			value = col
			btn.BackgroundColor3 = col
			
			-- Update Saturation slider gradient
			if satGradient then
				satGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(h, 1, 1))
				})
			end
			
			-- Update Value slider gradient
			if valGradient then
				valGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(0, 0, 0)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(h, s, 1))
				})
			end
			
			-- Update knobs positions
			if hueKnob then hueKnob.Position = UDim2.new(h, 0, 0.5, 0) end
			if satKnob then satKnob.Position = UDim2.new(s, 0, 0.5, 0) end
			if valKnob then valKnob.Position = UDim2.new(v, 0, 0.5, 0) end
			
			-- Update Hex code
			if hexInput and not hexInput:IsFocused() then
				local r255, g255, b255 = math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)
				hexInput.Text = string.format("#%02X%02X%02X", r255, g255, b255)
			end
			
			fireCallback(col)
			win:TriggerAutoSave()
		end

		local function makeSliderBar(parent, name, height, gradient)
			local bar = new("Frame", {
				Name = name .. "Bar",
				Size = UDim2.new(1, 0, 0, height),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Parent = parent
			})
			corner(bar, 4)
			stroke(bar, Theme.Stroke, 1, 0.3)
			
			if gradient then
				gradient.Parent = bar
			end
			
			local knob = new("Frame", {
				Name = "Knob",
				Size = UDim2.fromOffset(6, height + 4),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				BackgroundColor3 = Theme.Knob or Color3.fromRGB(240, 240, 240),
				BorderSizePixel = 0,
				ZIndex = 3005,
				Parent = bar
			})
			corner(knob, 2)
			stroke(knob, Theme.Stroke, 1, 0.5)
			
			return bar, knob
		end

		local function setupSliderDrag(bar, callback)
			local dragging = false
			
			local function update(input)
				local absPos = bar.AbsolutePosition.X
				local absSize = bar.AbsoluteSize.X
				if absSize <= 0 then return end
				local percentage = math.clamp((input.Position.X - absPos) / absSize, 0, 1)
				callback(percentage)
			end
			
			bar.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					update(input)
				end
			end)
			
			win:TrackConnection(UserInputService.InputChanged:Connect(function(input)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					update(input)
				end
			end))
			
			win:TrackConnection(UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end))
		end

		btn.MouseButton1Click:Connect(function()
			if open then
				closePicker()
				return
			end

			open = true

			bgBtn = new("TextButton", {
				Name = "PickerCloseBg",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 2999,
				Parent = win.Gui
			})
			bgBtn.MouseButton1Click:Connect(closePicker)

			pickerPanel = new("Frame", {
				Size = UDim2.fromOffset(200, 120),
				Position = UDim2.fromOffset(
					btn.AbsolutePosition.X + btn.AbsoluteSize.X - 200,
					btn.AbsolutePosition.Y + btn.AbsoluteSize.Y + 8
				),
				BackgroundColor3 = Theme.Card,
				ZIndex = 3000,
				Parent = win.Gui
			})
			corner(pickerPanel, 10)
			stroke(pickerPanel, Theme.Stroke, 1, 0.4)
			pad(pickerPanel, 8, 8, 8, 8)

			new("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				Parent = pickerPanel
			})

			-- 1. Hue Slider
			local hueGradient = new("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(0.167, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(0.667, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0))
				})
			})
			local hueBar, hKnob = makeSliderBar(pickerPanel, "Hue", 12, hueGradient)
			hueKnob = hKnob
			setupSliderDrag(hueBar, function(pct)
				h = pct
				updateColor()
			end)

			-- 2. Saturation Slider
			satGradient = new("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(h, 1, 1))
				})
			})
			local satBar, sKnob = makeSliderBar(pickerPanel, "Sat", 12, satGradient)
			satKnob = sKnob
			setupSliderDrag(satBar, function(pct)
				s = pct
				updateColor()
			end)

			-- 3. Value/Brightness Slider
			valGradient = new("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(0, 0, 0)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(h, s, 1))
				})
			})
			local valBar, vKnob = makeSliderBar(pickerPanel, "Val", 12, valGradient)
			valKnob = vKnob
			setupSliderDrag(valBar, function(pct)
				v = pct
				updateColor()
			end)

			-- 4. Hex Input Row
			local hexRow = new("Frame", {
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundTransparency = 1,
				Parent = pickerPanel
			})
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Parent = hexRow
			})

			local hexLabel = new("TextLabel", {
				Size = UDim2.new(0, 32, 1, 0),
				BackgroundTransparency = 1,
				Text = "HEX:",
				FontFace = Fonts.Medium,
				TextSize = 12,
				TextColor3 = Theme.SubText,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = hexRow
			})

			local hexBox = new("TextBox", {
				Size = UDim2.new(1, -40, 1, 0),
				BackgroundColor3 = Theme.Field,
				TextColor3 = Theme.Text,
				FontFace = Fonts.Regular,
				TextSize = 12,
				Text = "",
				ClearTextOnFocus = false,
				Parent = hexRow
			})
			corner(hexBox, 6)
			stroke(hexBox, Theme.Stroke, 1, 0.4)
			hexInput = hexBox

			hexBox.FocusLost:Connect(function()
				local t = hexBox.Text:gsub("^#", "")
				if #t == 6 then
					local rIdx = tonumber(t:sub(1, 2), 16)
					local gIdx = tonumber(t:sub(3, 4), 16)
					local bIdx = tonumber(t:sub(5, 6), 16)
					if rIdx and gIdx and bIdx then
						local newCol = Color3.fromRGB(rIdx, gIdx, bIdx)
						h, s, v = newCol:ToHSV()
						updateColor()
					end
				else
					-- Reset hex display to actual color
					local col = Color3.fromHSV(h, s, v)
					local r255, g255, b255 = math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)
					hexBox.Text = string.format("#%02X%02X%02X", r255, g255, b255)
				end
			end)

			updateColor()
		end)

		local api = {}
		function api:Set(v)
			if typeof(v) == "table" and v.R and v.G and v.B then
				value = Color3.new(v.R, v.G, v.B)
			else
				value = v
			end
			btn.BackgroundColor3 = value
			h, s, v = value:ToHSV()
			
			if open then
				updateColor()
			else
				if c.Callback then
					task.spawn(c.Callback, value)
				end
				win:TriggerAutoSave()
			end
		end
		function api:Get()
			return value
		end

		function api:OnChanged(func)
			changed = func
			return api
		end

		function api:SetVisible(v)
			r.Visible = v
		end

		if c.TranslationKey then
			win:RegisterLocalizable(c.TranslationKey, titleLbl, descLbl)
		end

		local flag = c.Flag or c.Title
		if flag then
			win._optionsRegistry[flag] = api
		end

		makeCompatible(api, flag, false)

		return api
	end

	------------------------------------------------------------------
	-- THEME CARD COMPONENT
	------------------------------------------------------------------
	function section:CreateThemeCard(c)
		c = c or {}
		local name = c.Name or "Unnamed"
		local isCustom = (c.Subtitle == "Custom Theme") or (name:lower():match("copy")) or (c.Custom == true)
		local accent = c.Accent or Theme.Accent
		if isCustom and Theme.CustomAccent then
			accent = Theme.CustomAccent
		end
		local isActive = c.Active == true

		section._n = section._n + 1
		local container = new("Frame", {
			Size = UDim2.new(1, 0, 0, 64), -- 64 height
			BackgroundTransparency = 1,
			LayoutOrder = section._n,
			Parent = innerCard
		})
		pad(container, 0, 0, 0, 0)

		local r = new("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Theme.Card,
			BackgroundTransparency = 0.5,
			Parent = container
		})
		corner(r, 10)
		local cardStroke = stroke(r, isActive and Theme.Accent or Theme.Stroke, isActive and 1.5 or 1, isActive and 0 or 0.4)
		pad(r, 16, 8, 16, 8)

		r.MouseEnter:Connect(function()
			if not isActive then
				tween(r, 0.15, { BackgroundColor3 = Theme.CardHover })
				tween(cardStroke, 0.15, { Color = Theme.Stroke, Transparency = 0.25 })
			end
		end)

		r.MouseLeave:Connect(function()
			if not isActive then
				tween(r, 0.15, { BackgroundColor3 = Theme.Card })
				tween(cardStroke, 0.15, { Color = Theme.Stroke, Transparency = 0.4 })
			end
		end)

		-- Accent halo shown only on the active card (disabled/invisible in v3 update)
		local cardGlow = glow(r, Theme.Accent, 1, 7, 0)

		local preview = new("Frame", {
			Size = UDim2.fromOffset(40, 40),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			ZIndex = 2,
			Parent = r
		})
		corner(preview, 8)

		local previewGradient = new("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, accent),
				ColorSequenceKeypoint.new(1, Theme.Black)
			}),
			Rotation = 135,
			Parent = preview
		})

		local dot = new("Frame", {
			Size = UDim2.fromOffset(12, 12),
			Position = UDim2.new(0, 4, 1, -16),
			BackgroundColor3 = Theme.Knob,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = preview
		})
		corner(dot, 6)
		stroke(dot, Theme.Black, 1.5)

		local info = new("Frame", {
			Size = UDim2.new(1, -190, 0, 38),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 50, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = r
		})
		local infoList = vlist(info, 2)
		infoList.VerticalAlignment = Enum.VerticalAlignment.Center

		local titleLbl = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = name,
			FontFace = Fonts.Medium,
			TextSize = 16,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			Parent = info
		})
		win:RegisterAutoLocalizable(titleLbl)

		local row2 = new("Frame", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Parent = info
		})
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
			Parent = row2
		})

		local subLbl = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromScale(0, 1),
			BackgroundTransparency = 1,
			Text = c.Subtitle or "Built-in",
			FontFace = Fonts.Regular,
			TextSize = 13,
			TextColor3 = Theme.SubText,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			Parent = row2
		})
		win:RegisterAutoLocalizable(subLbl)

		local activePill = new("Frame", {
			Name = "ActivePill",
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundColor3 = Theme.Accent,
			Visible = isActive,
			LayoutOrder = 2,
			Parent = row2
		})
		corner(activePill, 9)
		pad(activePill, 8, 3, 8, 3)

		local activeLbl = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Text = "Active",
			FontFace = Fonts.Bold,
			TextSize = 11,
			TextColor3 = Theme.Black,
			Parent = activePill
		})
		win:RegisterAutoLocalizable(activeLbl)

		local ctrls = new("Frame", {
			Size = UDim2.fromOffset(140, 32),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = r
		})
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = ctrls
		})

		local function makeBtn(order, image, callback)
			local iconData = win:GetCustomIcon(image)
			local btn = new("TextButton", {
				Size = UDim2.fromOffset(32, 32),
				BackgroundColor3 = Theme.CardHover,
				BackgroundTransparency = 0.5, -- standard state transparency
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = order,
				Parent = ctrls
			})
			corner(btn, 8)
			stroke(btn, Theme.Stroke, 1, 0.4)

			local img = new("ImageLabel", {
				Size = UDim2.fromOffset(16, 16),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = iconData and iconData.Url or image,
				ImageRectOffset = iconData and iconData.ImageRectOffset or Vector2.zero,
				ImageRectSize = iconData and iconData.ImageRectSize or Vector2.zero,
				ImageColor3 = Theme.SubText,
				Parent = btn
			})

			btn.MouseEnter:Connect(function()
				tween(btn, 0.1, { BackgroundTransparency = 0 })
				tween(img, 0.1, { ImageColor3 = Theme.Text })
			end)

			btn.MouseLeave:Connect(function()
				tween(btn, 0.1, { BackgroundTransparency = 0.5 })
				tween(img, 0.1, { ImageColor3 = Theme.SubText })
			end)

			btn.MouseButton1Click:Connect(callback)
			return btn
		end

		local actBtn = new("TextButton", {
			Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = Theme.Accent,
			AutoButtonColor = false,
			Text = "",
			Visible = not isActive,
			LayoutOrder = 1,
			Parent = ctrls
		})
		corner(actBtn, 8)
		local checkData = win:GetCustomIcon("check")
		local checkImg = new("ImageLabel", {
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = checkData and checkData.Url or "rbxassetid://10709790644", -- fallback
			ImageRectOffset = checkData and checkData.ImageRectOffset or Vector2.zero,
			ImageRectSize = checkData and checkData.ImageRectSize or Vector2.zero,
			ImageColor3 = Theme.Black,
			Parent = actBtn
		})

		actBtn.MouseButton1Click:Connect(function()
			win._activatingBuiltInTheme = not isCustom
			if c.OnActivate then
				c.OnActivate()
			end
			win._activatingBuiltInTheme = false
		end)

		local editBtn = makeBtn(2, "palette", function() -- lucide palette
			if c.OnEdit then
				c.OnEdit()
			end
		end)

		local copyBtn = makeBtn(3, "copy", function() -- lucide copy
			if c.OnCopy then
				c.OnCopy()
			end
		end)

		local cardApi = {}
		function cardApi:SetActive(active)
			isActive = active
			activePill.Visible = active
			actBtn.Visible = not active
			tween(r, 0.15, { BackgroundColor3 = active and Theme.CardHover or Theme.Card })
			tween(cardGlow, 0.2, { ImageTransparency = 1 })
			cardStroke.Color = active and Theme.Accent or Theme.Stroke
			cardStroke.Thickness = active and 1.5 or 1
			cardStroke.Transparency = active and 0 or 0.25
		end
		function cardApi:SetAccent(newAccent)
			accent = newAccent
			previewGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, newAccent),
				ColorSequenceKeypoint.new(1, Theme.Black)
			})
		end

		function cardApi:SetVisible(v)
			container.Visible = v
		end

		table.insert(win._accentElements, { Object = activePill, Property = "BackgroundColor3", State = "Accent" })
		table.insert(win._accentElements, { Object = actBtn, Property = "BackgroundColor3", State = "Accent" })
		table.insert(win._accentElements, { Object = cardGlow, Property = "ImageColor3", State = "Accent" })
		table.insert(win._accentElements, { Object = cardStroke, Property = "Color", State = "ThemeCardStroke", Card = cardApi, IsActiveFn = function() return isActive end })
		
		if isCustom then
			table.insert(win._accentElements, { Object = previewGradient, Property = "Color", State = "CustomThemeCardGradient" })
		else
			table.insert(win._accentElements, { Object = previewGradient, Property = "Color", State = "ThemeCardGradient", Card = cardApi, IsActiveFn = function() return isActive end })
		end

		return cardApi
	end

	------------------------------------------------------------------
	-- LABEL COMPONENT
	------------------------------------------------------------------
	function section:CreateLabel(text)
		section._n = section._n + 1

		local l = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = text or "",
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = section._n,
			Parent = innerCard
		})
		pad(l, 16, 6, 16, 6)
		win:RegisterAutoLocalizable(l)

		local api = {}

		function api:Set(t)
			l.Text = t
		end

		function api:SetVisible(v)
			l.Visible = v
		end

		return api
	end

	------------------------------------------------------------------
	-- STAT ROW COMPONENT (divided read-only rows, e.g. "Level: 29")
	------------------------------------------------------------------
	function section:CreateStat(text)
		section._n = section._n + 1
		local r = new("Frame", {
			Name = "Stat",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.Hover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = section._n,
			Parent = innerCard
		})
		pad(r, 16, 8, 16, 8)

		r.MouseEnter:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 0 })
		end)

		r.MouseLeave:Connect(function()
			tween(r, 0.15, { BackgroundTransparency = 1 })
		end)

		if section._n > 1 then
			new("Frame", {
				Size = UDim2.new(1, 32, 0, 1),
				Position = UDim2.new(0, -16, 0, -8),
				BackgroundColor3 = Theme.Stroke,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				Parent = r
			})
		end

		local l = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = text or "",
			FontFace = Fonts.Medium,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Parent = r
		})
		win:RegisterAutoLocalizable(l)

		local api = {}
		function api:Set(t)
			l.Text = t
		end
		function api:SetVisible(v)
			r.Visible = v
		end
		return api
	end

		function section:CreateSnapshotRow(name, onLoad, onOverwrite, onDelete)
			section._n = section._n + 1
			local container = new("Frame", {
				Size = UDim2.new(1, 0, 0, 64), -- 64 height
				BackgroundColor3 = Theme.Card,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = section._n,
				Parent = innerCard
			})
			pad(container, 16, 8, 16, 8)

			local r = container

			r.MouseEnter:Connect(function()
				tween(r, 0.15, { BackgroundTransparency = 0 })
			end)

			r.MouseLeave:Connect(function()
				tween(r, 0.15, { BackgroundTransparency = 1 })
			end)

			if section._n > 1 then
				new("Frame", {
					Size = UDim2.new(1, 32, 0, 1),
					Position = UDim2.new(0, -16, 0, -8),
					BackgroundColor3 = Theme.Stroke,
					BackgroundTransparency = 0.45,
					BorderSizePixel = 0,
					Parent = r
				})
			end

		-- Left preview box (solid dark grey)
		local preview = new("Frame", {
			Size = UDim2.fromOffset(40, 40),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = Theme.Field,
			BackgroundTransparency = 0.25,
			ZIndex = 2,
			Parent = r
		})
		corner(preview, 8)
			stroke(preview, Color3.fromRGB(55, 55, 50), 1, 0.4)

		-- Yellow-green custom document-settings icon in preview
		local docIconData = win:GetCustomIcon("file-cog")
		new("ImageLabel", {
			Size = UDim2.fromOffset(20, 20),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = docIconData and docIconData.Url or "rbxassetid://10723345518",
			ImageRectOffset = docIconData and docIconData.ImageRectOffset or Vector2.zero,
			ImageRectSize = docIconData and docIconData.ImageRectSize or Vector2.zero,
			ImageColor3 = Theme.Accent,
			ZIndex = 3,
			Parent = preview
		})

		-- Text Info (resized to fit up to 6 buttons and default badge)
		local info = new("Frame", {
			Size = UDim2.new(1, -300, 0, 38),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 50, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = r
		})
		local infoList = vlist(info, 2)
		infoList.VerticalAlignment = Enum.VerticalAlignment.Center

		local displayName = name
		if name:lower() == "default" then
			displayName = "Auto Save - Default"
		end

		local titleLbl = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = displayName,
			FontFace = Fonts.Medium,
			TextSize = 15,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			Parent = info
		})
		win:RegisterAutoLocalizable(titleLbl)

		local row2 = new("Frame", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Parent = info
		})
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
			Parent = row2
		})

		local updatedTime = "Snapshot File"
		local timestamp = nil
		pcall(function()
			local folder = getSnapshotFolder(win)
			local filepath = folder .. "/" .. name .. ".json"
			if isfile(filepath) then
				local content = readfile(filepath)
				local data = game:GetService("HttpService"):JSONDecode(content)
				if data then
					if data.__timestamp then
						timestamp = data.__timestamp
						updatedTime = formatRelativeTime(timestamp)
					elseif data.__updated then
						updatedTime = "Updated " .. data.__updated
						local y, m, d, h, min = string.match(data.__updated, "(%d+)-(%d+)-(%d+) (%d+):(%d+)")
						if y and m and d and h and min then
							timestamp = os.time({year=tonumber(y), month=tonumber(m), day=tonumber(d), hour=tonumber(h), min=tonumber(min)})
						end
					end
				end
			end
		end)

		local subLbl = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromScale(0, 1),
			BackgroundTransparency = 1,
			Text = updatedTime,
			FontFace = Fonts.Regular,
			TextSize = 14,
			TextColor3 = Theme.SubText,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			Parent = row2
		})
		win:RegisterAutoLocalizable(subLbl)

		if timestamp then
			win._snapshotRows[name:lower()] = { Label = subLbl, Timestamp = timestamp }
		end

		local isDefault = (win.SettingsConfig.DefaultSnapshotName == name) or (not win.SettingsConfig.DefaultSnapshotName and name:lower() == "default")

		-- Control Buttons on the right
		local ctrls = new("Frame", {
			Size = UDim2.new(1, -200, 1, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			Parent = r
		})
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
			Parent = ctrls
		})

		-- Default Pill Badge (placed in the list)
		local defaultPill = new("Frame", {
			Name = "DefaultPill",
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundColor3 = Theme.Accent,
			Visible = isDefault,
			LayoutOrder = 1,
			Parent = ctrls
		})
		corner(defaultPill, 6)
		pad(defaultPill, 6, 2, 6, 2)

		if isDefault then
			table.insert(win._accentElements, { Object = defaultPill, Property = "BackgroundColor3", State = "Accent" })
		end

		local defaultLbl = new("TextLabel", {
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Text = "Default",
			FontFace = Fonts.Bold,
			TextSize = 12,
			TextColor3 = Theme.Black,
			Parent = defaultPill
		})
		win:RegisterAutoLocalizable(defaultLbl)

		local FALLBACK_ICONS = {
			play = "rbxassetid://10747387991",
			star = "rbxassetid://10734946868",
			save = "rbxassetid://10747372702",
			copy = "rbxassetid://10723348321",
			pencil = "rbxassetid://10734951478",
			trash = "rbxassetid://10733432168"
		}

		local function makeMiniBtn(order, image, callback, isActive, isDelete)
			local iconData = win:GetCustomIcon(image)
			local fallbackId = FALLBACK_ICONS[image]
			local color = Theme.CardHover
			if isActive then
				color = Theme.Accent
			elseif isDelete then
				color = Color3.fromRGB(45, 20, 20)
			end

			local btn = new("TextButton", {
				Size = UDim2.fromOffset(28, 28),
				BackgroundColor3 = color,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = order,
				Parent = ctrls
			})
			corner(btn, 6)
			
			local strokeColor = Theme.Stroke
			if isActive then
				strokeColor = Theme.Accent
			elseif isDelete then
				strokeColor = Color3.fromRGB(120, 40, 40)
			end
			local btnStroke = stroke(btn, strokeColor, 1, 0.4)

			if isActive then
				table.insert(win._accentElements, { Object = btn, Property = "BackgroundColor3", State = "Accent" })
				table.insert(win._accentElements, { Object = btnStroke, Property = "Color", State = "Accent" })
			end

			local imgColor = Theme.SubText
			if isActive then
				imgColor = Theme.Black
			elseif isDelete then
				imgColor = Color3.fromRGB(220, 80, 80)
			end

			local img = new("ImageLabel", {
				Size = UDim2.fromOffset(14, 14),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = iconData and iconData.Url or (fallbackId or image),
				ImageRectOffset = iconData and iconData.ImageRectOffset or Vector2.zero,
				ImageRectSize = iconData and iconData.ImageRectSize or Vector2.zero,
				ImageColor3 = imgColor,
				Parent = btn
			})

			btn.MouseEnter:Connect(function()
				if not isActive then
					if isDelete then
						tween(btn, 0.1, { BackgroundColor3 = Color3.fromRGB(60, 25, 25) })
						tween(img, 0.1, { ImageColor3 = Color3.fromRGB(255, 100, 100) })
					else
						tween(btn, 0.1, { BackgroundColor3 = Theme.CardHover:Lerp(Color3.new(1,1,1), 0.1) })
						tween(img, 0.1, { ImageColor3 = Theme.Text })
					end
				end
			end)

			btn.MouseLeave:Connect(function()
				if not isActive then
					if isDelete then
						tween(btn, 0.1, { BackgroundColor3 = color })
						tween(img, 0.1, { ImageColor3 = imgColor })
					else
						tween(btn, 0.1, { BackgroundColor3 = color })
						tween(img, 0.1, { ImageColor3 = imgColor })
					end
				end
			end)

			btn.MouseButton1Click:Connect(callback)
			return btn
		end

		-- 1. Play button (Load)
		makeMiniBtn(2, "play", onLoad, false, false)

		-- 2. Star button (Favorite/Default)
		makeMiniBtn(3, "star", function()
			local isCurrentDefault = (win.SettingsConfig.DefaultSnapshotName == name) or (not win.SettingsConfig.DefaultSnapshotName and name:lower() == "default")
			if isCurrentDefault then
				pcall(function()
					local folder = getSnapshotFolder(win)
					local filepath = folder .. "/default.json"
					if isfile(filepath) then
						delfile(filepath)
					end
				end)
				win.SettingsConfig.DefaultSnapshotName = nil
				win:SaveSettings()
				win:Notify({ Title = "Default Snapshot Cleared", Content = displayName, Duration = 3 })
			else
				pcall(function()
					local folder = getSnapshotFolder(win)
					local srcFile = folder .. "/" .. name .. ".json"
					local destFile = folder .. "/default.json"
					if isfile(srcFile) then
						local content = readfile(srcFile)
						writefile(destFile, content)
					end
				end)
				win.SettingsConfig.DefaultSnapshotName = name
				win:SaveSettings()
				win:Notify({ Title = "Default Snapshot Set", Content = displayName, Duration = 3 })
			end
			win:RefreshSnapshotsList()
		end, isDefault, false)

		-- 3. Save button (Overwrite)
		makeMiniBtn(4, "save", onOverwrite, false, false)

		-- 4. Copy button (Export to Clipboard)
		makeMiniBtn(5, "copy", function()
			local folder = getSnapshotFolder(win)
			local filepath = folder .. "/" .. name .. ".json"
			if isfile(filepath) then
				local content = readfile(filepath)
				if content then
					setclipboard(content)
					win:Notify({ Title = "Snapshot Exported", Content = "Snapshot '" .. name .. "' JSON copied to clipboard!", Duration = 3 })
				else
					win:Notify({ Title = "Export Error", Content = "Failed to read snapshot file.", Duration = 3 })
				end
			else
				win:Notify({ Title = "Export Error", Content = "Snapshot file does not exist.", Duration = 3 })
			end
		end, false, false)

		-- 5. Edit button (Rename Modal)
		makeMiniBtn(6, "pencil", function()
			local modal = win:CreateModal({ Title = "Rename Snapshot", Width = 340, Height = 190 })
			local section = modal:CreateSection("RENAME")
			local newName = name
			section:CreateInput({
				Title = "Snapshot Name",
				Desc = "Choose a new snapshot name.",
				Default = name,
				Callback = function(v)
					newName = v
				end
			})
			section:CreateButton({
				Title = "Save Name",
				Callback = function()
					if newName == "" then
						win:Notify({ Title = "Rename Error", Content = "Snapshot name cannot be empty.", Duration = 3 })
						return
					end
					if newName == name then
						modal:Close()
						return
					end
					local folder = getSnapshotFolder(win)
					local oldPath = folder .. "/" .. name .. ".json"
					local newPath = folder .. "/" .. newName .. ".json"
					if isfile(oldPath) then
						local ok, err = pcall(function()
							local content = readfile(oldPath)
							writefile(newPath, content)
							delfile(oldPath)
						end)
						if ok then
							if win.SettingsConfig.DefaultSnapshotName == name then
								win.SettingsConfig.DefaultSnapshotName = newName
								win:SaveSettings()
							elseif name:lower() == "default" then
								win.SettingsConfig.DefaultSnapshotName = nil
								win:SaveSettings()
							end
							win:Notify({ Title = "Snapshot Renamed", Content = "Renamed '" .. name .. "' to '" .. newName .. "'", Duration = 3 })
							win:RefreshSnapshotsList()
							modal:Close()
						else
							win:Notify({ Title = "Rename Error", Content = "Failed to rename: " .. tostring(err), Duration = 4 })
						end
					else
						win:Notify({ Title = "Rename Error", Content = "Source snapshot file not found.", Duration = 4 })
					end
				end
			})
		end, false, false)

		-- 6. Delete button
		makeMiniBtn(7, "trash", onDelete, false, true)

		local proxy = setmetatable({
			SetVisible = function(self, v)
				container.Visible = v
			end
		}, {
			__index = function(_, k)
				return r[k]
			end,
			__newindex = function(_, k, v)
				r[k] = v
			end
		})

		return proxy
	end

	-- Legacy API aliases. Config translation lives in the library so client
	-- scripts can use AddToggle/AddDropdown/AddSlider without adapter wrappers.
	function section:AddToggle(flag, config)
		return self:CreateToggle(legacyControlConfig(flag, config))
	end

	function section:AddDropdown(flag, config)
		return self:CreateDropdown(legacyControlConfig(flag, config))
	end

	function section:AddSlider(flag, config)
		return self:CreateSlider(legacyControlConfig(flag, config))
	end

	function section:AddButton(config)
		return self:CreateButton(legacyControlConfig(nil, config))
	end

	function section:AddTextbox(flag, config)
		return self:CreateInput(legacyControlConfig(flag, config))
	end

	table.insert(page.Sections, section)
	return section
end

----------------------------------------------------------------------
-- NOTIFICATION SYSTEM
----------------------------------------------------------------------
function Library:Notify(opts)
	opts = opts or {}
	-- Accept both Mist UI names and legacy script names.
	opts.Content = opts.Content or opts.Description
	opts.Duration = opts.Duration or opts.Time

	local notifContainer = self.Gui and self.Gui:FindFirstChild("NotifContainer")
	if not notifContainer and self.Gui then
		notifContainer = new("Frame", {
			Name = "NotifContainer",
			Position = UDim2.new(0, 20, 0, 20),
			Size = UDim2.new(0, 260, 1, -40),
			BackgroundTransparency = 1,
			ZIndex = 1000,
			Parent = self.Gui
		})
		new("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = notifContainer
		})
	end

	local parent = notifContainer or self.Gui
	if not parent then return end

	local n = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BackgroundTransparency = 0.25,
		ZIndex = 1001,
		Parent = parent
	})
	corner(n, 18)
	local notifStroke = stroke(n, Color3.fromRGB(60, 60, 60), 1, 0.8)
	pad(n, 16, 10, 16, 10)
	vlist(n, 3)

	local notifTitle = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = opts.Title or "Notice",
		FontFace = Fonts.Medium,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 1002,
		Parent = n
	})
	self:RegisterAutoLocalizable(notifTitle)

	local notifContent
	if opts.Content then
		notifContent = new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = opts.Content,
			FontFace = Fonts.Regular,
			TextSize = 11,
			TextColor3 = Color3.fromRGB(160, 160, 160),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			ZIndex = 1002,
			Parent = n
		})
		self:RegisterAutoLocalizable(notifContent)
	end

	task.delay(opts.Duration or 4, function()
		tween(n, 0.3, { BackgroundTransparency = 1 })
		if notifStroke then tween(notifStroke, 0.3, { Transparency = 1 }) end
		tween(notifTitle, 0.3, { TextTransparency = 1 })
		if notifContent then tween(notifContent, 0.3, { TextTransparency = 1 }) end
		task.wait(0.32)
		n:Destroy()
	end)
end


	----------------------------------------------------------------------
	-- TAB 7 — SETTINGS (pinned bottom, single-column pages with pills)
	----------------------------------------------------------------------
	function Library:CreateSettings()
		local win = self
		if win.SettingsTab then return win.SettingsTab end

		-- Initialize settings config table
		win.SettingsConfig = {
			Language = "English",
			FpsCap = "60 FPS",
			DisableThreeDRendering = false,
			DragFpsCap = 60,
			UseDragSkeleton = true,
			FullUIVisibilityAnimation = true,
			ServerHopIfLowPlayer = false,
			MinimumPlayers = 15,
			MinutesToRejoin = "30",
			RejoinAfterXMinutes = false,
			JobId = "",
			ActiveTheme = "Default",
			SyncSnapshotsAcrossAccounts = false,
			AutoSaveSnapshots = true,
			AutoSaveFrequency = "Continuous"
		}

		-- Load settings from disk if available
		win:LoadSettings()

		local Settings = win:CreateTab({ Name = "Settings", Image = "settings", Bottom = true })
		win.SettingsTab = Settings

		-- ---- General ----------------------------------------------------------
		local General = Settings:CreatePage("General", 1)

		local loc = General:CreateSection("LOCALIZATION", nil, "LocalizationSection")
		loc:CreateDropdown({
			Title = "Language",
			Desc = "Display language for the MistHub built-in interface.",
			TranslationKey = "Language",
			Options = { "English", "Espanol", "Francais", "Portugues", "Japanese" },
			Default = win.SettingsConfig.Language,
			Width = 150,
			Callback = function(v)
				win.SettingsConfig.Language = v
				win:UpdateLanguage(v)
				win:SaveSettings()
			end
		})

		local perf = General:CreateSection("PERFORMANCE", nil, "PerformanceSection")
		perf:CreateDropdown({
			Title = "FPS Cap",
			Desc = "Global frame rate cap for this client. Requires the executor's setfpscap function.",
			TranslationKey = "FpsCap",
			Options = { "30 FPS", "60 FPS", "120 FPS", "144 FPS", "Unlimited" },
			Default = win.SettingsConfig.FpsCap,
			Width = 150,
			Callback = function(v)
				win.SettingsConfig.FpsCap = v
				local fpsVal = v == "Unlimited" and 9999 or tonumber(string.match(v, "%d+"))
				if setfpscap then
					setfpscap(fpsVal)
				end
				win:SaveSettings()
			end
		})

		perf:CreateToggle({
			Title = "Disable 3D Rendering",
			Desc = "Disable 3D world rendering to save GPU. Warning: the screen will go black; use the Toggle UI Keybind to find this setting again.",
			TranslationKey = "DisableThreeDRendering",
			Default = win.SettingsConfig.DisableThreeDRendering,
			Callback = function(v)
				win.SettingsConfig.DisableThreeDRendering = v
				pcall(function()
					game:GetService("RunService"):Set3dRenderingEnabled(not v)
				end)
				win:SaveSettings()
			end
		})

		local winSec = General:CreateSection("WINDOW", nil, "WindowSection")
		winSec:CreateSlider({
			Title = "Drag FPS Cap",
			Desc = "0 = uncapped drag updates. Higher cap = smoother but more work.",
			TranslationKey = "DragFpsCap",
			Min = 0,
			Max = 240,
			Default = win.SettingsConfig.DragFpsCap,
			Suffix = "Hz",
			Callback = function(v)
				win.SettingsConfig.DragFpsCap = v
				win:SaveSettings()
			end
		})

		winSec:CreateToggle({
			Title = "Use Drag Skeleton",
			Desc = "Show drag skeleton instead of moving full window while dragging.",
			TranslationKey = "UseDragSkeleton",
			Default = win.SettingsConfig.UseDragSkeleton,
			Callback = function(v)
				win.SettingsConfig.UseDragSkeleton = v
				win:SaveSettings()
			end
		})

		winSec:CreateToggle({
			Title = "Full UI Visibility Animation",
			Desc = "Use scale + fade like modal dialogs when hiding or showing the main window.",
			TranslationKey = "FullUIVisibilityAnimation",
			Default = win.SettingsConfig.FullUIVisibilityAnimation,
			Callback = function(v)
				win.SettingsConfig.FullUIVisibilityAnimation = v
				win:SaveSettings()
			end
		})

		winSec:CreateKeybind({
			Title = "Toggle UI Keybind",
			Desc = "Press this key to hide or show the MistHub window.",
			TranslationKey = "ToggleUiKeybind",
			Default = win.ToggleKey,
			Changed = function(k)
				win.ToggleKey = k
				win:SaveSettings()
			end
		})

		local serverSec = General:CreateSection("SERVER ACTIONS", nil, "ServerActionsSection")
		serverSec:CreateButton({
			Title = "Rejoin Same Server",
			Desc = "Reconnect to the current server instance.",
			TranslationKey = "RejoinSameServer",
			Callback = function()
				local TeleportService = game:GetService("TeleportService")
				if #Players:GetPlayers() <= 1 then
					TeleportService:Teleport(game.PlaceId, LocalPlayer)
				else
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end
			end
		})

		local function hopServer(lowPlayer)
			local HttpService = game:GetService("HttpService")
			local TeleportService = game:GetService("TeleportService")
			local api = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=" .. (lowPlayer and "Asc" or "Desc") .. "&limit=100"
			local req = (syn and syn.request) or (http and http.request) or http_request or request
			if req then
				win:Notify({ Title = "Server Hop", Content = "Searching for a server...", Duration = 3 })
				task.spawn(function()
					local res = pcall(function()
						local response = req({ Url = api })
						if response and response.Body then
							local data = HttpService:JSONDecode(response.Body)
							if data and data.data then
								for _, server in ipairs(data.data) do
									if server.id ~= game.JobId and server.playing < server.maxPlayers then
										TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id, LocalPlayer)
										return
									end
								end
							end
						end
					end)
					if not res then
						TeleportService:Teleport(game.PlaceId, LocalPlayer)
					end
				end)
			else
				win:Notify({ Title = "Error", Content = "Your executor does not support HTTP requests.", Duration = 4 })
				TeleportService:Teleport(game.PlaceId, LocalPlayer)
			end
		end

		serverSec:CreateButton({
			Title = "Manual Server Hop",
			Desc = "Find and join a different public server on demand.",
			TranslationKey = "ManualServerHop",
			Callback = function()
				hopServer(false)
			end
		})

		serverSec:CreateButton({
			Title = "Join Low Player Server",
			Desc = "Search for a public server with fewer active players.",
			TranslationKey = "JoinLowPlayerServer",
			Callback = function()
				hopServer(true)
			end
		})

		local hopSec = General:CreateSection("LOW PLAYER HOP", nil, "LowPlayerHopSection")
		hopSec:CreateToggle({
			Title = "Server Hop if Low Player",
			Desc = "Automatically hop when the current server population is below the threshold.",
			TranslationKey = "ServerHopIfLowPlayer",
			Default = win.SettingsConfig.ServerHopIfLowPlayer,
			Callback = function(v)
				win.SettingsConfig.ServerHopIfLowPlayer = v
				win:SaveSettings()
				if v then
					task.spawn(function()
						while win.SettingsConfig.ServerHopIfLowPlayer do
							if #Players:GetPlayers() < win.SettingsConfig.MinimumPlayers then
								hopServer(true)
								break
							end
							task.wait(10)
						end
					end)
				end
			end
		})

		hopSec:CreateSlider({
			Title = "Minimum Players",
			Desc = "Population threshold used by low-player server hop automation.",
			TranslationKey = "MinimumPlayers",
			Min = 1,
			Max = 25,
			Default = win.SettingsConfig.MinimumPlayers,
			Suffix = "/25",
			Callback = function(v)
				win.SettingsConfig.MinimumPlayers = v
				win:SaveSettings()
			end
		})

		local rejoinSec = General:CreateSection("SCHEDULED REJOIN", nil, "ScheduledRejoinSection")
		rejoinSec:CreateInput({
			Title = "Minutes to Rejoin",
			Desc = "Delay before a timed rejoin action is allowed to run.",
			TranslationKey = "MinutesToRejoin",
			Default = win.SettingsConfig.MinutesToRejoin,
			Callback = function(v)
				win.SettingsConfig.MinutesToRejoin = v
				win:SaveSettings()
			end
		})

		rejoinSec:CreateToggle({
			Title = "Rejoin after X Minutes",
			Desc = "Enable scheduled rejoin using the minutes value above.",
			TranslationKey = "RejoinAfterXMinutes",
			Default = win.SettingsConfig.RejoinAfterXMinutes,
			Callback = function(v)
				win.SettingsConfig.RejoinAfterXMinutes = v
				win:SaveSettings()
				if v then
					local mins = tonumber(win.SettingsConfig.MinutesToRejoin) or 30
					task.delay(mins * 60, function()
						if win.SettingsConfig.RejoinAfterXMinutes then
							local TeleportService = game:GetService("TeleportService")
							if #Players:GetPlayers() <= 1 then
								TeleportService:Teleport(game.PlaceId, LocalPlayer)
							else
								TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
							end
						end
					end)
				end
			end
		})

		local jobSec = General:CreateSection("JOB JOIN", nil, "JobJoinSection")
		jobSec:CreateInput({
			Title = "Job ID",
			Desc = "Target Roblox server JobId for direct join actions.",
			TranslationKey = "JobId",
			Placeholder = "Paste Job ID here",
			Callback = function(v)
				win.SettingsConfig.JobId = v
				win:SaveSettings()
			end
		})

		jobSec:CreateButton({
			Title = "Join Job ID",
			Desc = "Join the server matching the Job ID field.",
			TranslationKey = "JoinJobId",
			Callback = function()
				local jobId = win.SettingsConfig.JobId
				if jobId and jobId ~= "" then
					game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
				else
					win:Notify({ Title = "Error", Content = "Please enter a valid Job ID.", Duration = 4 })
				end
			end
		})

		jobSec:CreateButton({
			Title = "Copy Current Job ID",
			Desc = "Copy the current server JobId.",
			TranslationKey = "CopyCurrentJobId",
			Callback = function()
				local jobId = game.JobId
				local setFn = setclipboard or toclipboard or (Clipboard and Clipboard.set)
				if setFn then
					setFn(jobId)
					win:Notify({ Title = "Success", Content = "Job ID copied to clipboard!", Duration = 3 })
				else
					win:Notify({ Title = "Error", Content = "Your executor does not support copying to clipboard.", Duration = 4 })
				end
			end
		})

		-- ---- Theme ------------------------------------------------------------
		local ThemePage  = Settings:CreatePage("Theme", 1)
		local presetsSec = ThemePage:CreateSection("THEME PRESETS", nil, "ThemePresetsSection", true)

		-- Customize theme modal
		local function openCustomizeModal(themeName, accentCol, accentDimCol, logoSynced, isBuiltIn)
			local modal = win:CreateModal({ Title = "Customize: " .. themeName, Width = 520, Height = 440 })

			local tempName = themeName
			local tempAccent = accentCol
			local tempAccentDim = accentDimCol
			local tempLogoSynced = logoSynced

			local overview = modal:CreateSection("OVERVIEW")
			overview:CreateInput({
				Title = "Preset Name",
				Desc = "Rename custom themes. Built-ins clone only after the first change.",
				Default = themeName,
				Callback = function(v)
					tempName = v
				end
			})

			local function saveTheme(newName, newAccent, newAccentDim, newLogoSynced)
				local data = {
					Name = newName,
					Accent = { R = newAccent.R, G = newAccent.G, B = newAccent.B },
					AccentDim = { R = newAccentDim.R, G = newAccentDim.G, B = newAccentDim.B },
					LogoSynced = newLogoSynced
				}
				local ok, err = pcall(function()
					if not isfolder("mist") then makefolder("mist") end
					if not isfolder("mist/themes") then makefolder("mist/themes") end
					writefile("mist/themes/" .. newName .. ".json", game:GetService("HttpService"):JSONEncode(data))
				end)
				if ok then
					win:Notify({ Title = "Success", Content = "Saved theme '" .. newName .. "'", Duration = 3 })
				else
					win:Notify({ Title = "Error", Content = "Failed to save: " .. tostring(err), Duration = 4 })
				end
			end

			overview:CreateButton({
				Title = "Rename",
				Desc = "Rename this custom preset.",
				Callback = function()
					if isBuiltIn then
						win:Notify({ Title = "Error", Content = "Built-in themes cannot be renamed. Clone it first by saving a custom color.", Duration = 4 })
						return
					end
					if tempName == "" or tempName == themeName then return end
					pcall(function()
						delfile("mist/themes/" .. themeName .. ".json")
					end)
					saveTheme(tempName, tempAccent, tempAccentDim, tempLogoSynced)
					win.SettingsConfig.ActiveTheme = tempName
					win:SaveSettings()
					win:refreshThemesList()
					modal:Close()
				end
			})

			overview:CreateButton({
				Title = "Save",
				Desc = "Persist preset JSON into mist/themes.",
				Callback = function()
					if isBuiltIn then
						local count = 1
						local saveName = tempName .. " Custom"
						while isfile("mist/themes/" .. saveName .. ".json") do
							saveName = tempName .. " Custom " .. tostring(count)
							count = count + 1
						end
						saveTheme(saveName, tempAccent, tempAccentDim, tempLogoSynced)
						win.SettingsConfig.ActiveTheme = saveName
						win:SaveSettings()
						win:refreshThemesList()
						modal:Close()
					else
						saveTheme(themeName, tempAccent, tempAccentDim, tempLogoSynced)
						win:refreshThemesList()
					end
				end
			})

			if not isBuiltIn then
				overview:CreateButton({
					Title = "Delete Theme",
					Desc = "Permanently delete this custom theme preset.",
					Callback = function()
						pcall(function()
							delfile("mist/themes/" .. themeName .. ".json")
						end)
						win:Notify({ Title = "Theme Deleted", Content = "Deleted theme '" .. themeName .. "'", Duration = 3 })
						if win.SettingsConfig.ActiveTheme == themeName then
							win.SettingsConfig.ActiveTheme = "Default"
						end
						win:SaveSettings()
						win:refreshThemesList()
						modal:Close()
					end
				})
			end

			overview:CreateButton({
				Title = "Close",
				Desc = "Close editor. Unsaved runtime changes stay marked on the theme card.",
				Callback = function()
					modal:Close()
				end
			})

			local brand = modal:CreateSection("BRAND")
			brand:CreateToggle({
				Title = "Sync Logo With Accent",
				Desc = "Logo follows Accent when enabled.",
				Default = tempLogoSynced,
				Callback = function(v)
					tempLogoSynced = v
					win.LogoSynced = v
					if v then
						win._logoIcon.ImageColor3 = Theme.Accent
					else
						win._logoIcon.ImageColor3 = Theme.SubText
					end
				end
			})

			brand:CreateColorSelector({
				Title = "Accent",
				Desc = "Primary accent color.",
				Default = tempAccent,
				Callback = function(col)
					tempAccent = col
					win:UpdateAccent(col)
				end
			})

			brand:CreateColorSelector({
				Title = "Accent Dark",
				Desc = "Secondary accent color used to rebuild gradient.",
				Default = tempAccentDim,
				Callback = function(col)
					tempAccentDim = col
					Theme.AccentDim = col
					win:UpdateAccent(tempAccent)
				end
			})
		end

		local function activateTheme(themeName, accentCol, accentDimCol)
			for name, card in pairs(win._themeCards) do
				card:SetActive(name == themeName)
			end
			win.SettingsConfig.ActiveTheme = themeName
			Theme.AccentDim = accentDimCol or Theme.AccentDim
			win:UpdateAccent(accentCol)
			win:SaveSettings()
		end

		function win:refreshThemesList()
			for _, child in ipairs(presetsSec._card:GetChildren()) do
				if child:IsA("Frame") and child.Name ~= "UIListLayout" and child.Name ~= "UIPadding" then
					child:Destroy()
				end
			end
			presetsSec._n = 0
			win._themeCards = {}

			local function addThemeCard(name, subtitle, accentCol, accentDimCol, logoSynced, isBuiltIn)
				local active = (win.SettingsConfig.ActiveTheme == name)
				if active then
					Theme.AccentDim = accentDimCol or Theme.AccentDim
					win.LogoSynced = logoSynced
					win:UpdateAccent(accentCol)
				end

				local card = presetsSec:CreateThemeCard({
					Name = name,
					Subtitle = subtitle,
					Accent = accentCol,
					Active = active,
					OnActivate = function()
						activateTheme(name, accentCol, accentDimCol)
					end,
					OnEdit = function()
						openCustomizeModal(name, accentCol, accentDimCol, logoSynced, isBuiltIn)
					end,
					OnCopy = function()
						local newName = name .. " Copy"
						local count = 1
						while isfile("mist/themes/" .. newName .. ".json") do
							newName = name .. " Copy " .. tostring(count)
							count = count + 1
						end
						local newTheme = {
							Name = newName,
							Accent = { R = accentCol.R, G = accentCol.G, B = accentCol.B },
							AccentDim = { R = accentDimCol.R, G = accentDimCol.G, B = accentDimCol.B },
							LogoSynced = logoSynced
						}
						pcall(function()
							if not isfolder("mist/themes") then makefolder("mist/themes") end
							writefile("mist/themes/" .. newName .. ".json", game:GetService("HttpService"):JSONEncode(newTheme))
						end)
						win:Notify({ Title = "Theme Copied", Content = "Created custom theme '" .. newName .. "'", Duration = 3 })
						win:refreshThemesList()
					end
				})
				win._themeCards[name] = card
				return card
			end

			local defaultAccent = Color3.fromRGB(87, 169, 246)
			local defaultAccentDim = Color3.fromRGB(74, 144, 209)
			addThemeCard("Default", "Built-in", defaultAccent, defaultAccentDim, true, true)

			local shadcnAccent = Color3.fromRGB(45, 95, 235)
			local shadcnAccentDim = Color3.fromRGB(30, 70, 180)
			addThemeCard("ShadcnDark", "Built-in", shadcnAccent, shadcnAccentDim, true, true)

			local files = {}
			pcall(function()
				if isfolder("mist/themes") then
					files = listfiles("mist/themes")
				end
			end)
			for _, filepath in ipairs(files) do
				if string.match(filepath, "%.json$") then
					local ok, content = pcall(function() return readfile(filepath) end)
					if ok and content then
						local data
						pcall(function() data = game:GetService("HttpService"):JSONDecode(content) end)
						if data and data.Name and data.Accent then
							local accentCol = Color3.new(data.Accent.R, data.Accent.G, data.Accent.B)
							local accentDimCol = data.AccentDim and Color3.new(data.AccentDim.R, data.AccentDim.G, data.AccentDim.B) or Color3.fromRGB(74, 144, 209)
							local logoSynced = data.LogoSynced ~= false
							addThemeCard(data.Name, "Custom Theme", accentCol, accentDimCol, logoSynced, false)
						end
					end
				end
			end
		end

		-- ---- Snapshots --------------------------------------------------------
		local SnapshotsPage = Settings:CreatePage("Snapshots", 1)

		local syncSec = SnapshotsPage:CreateSection("ACCOUNT SYNC", nil, "AccountSyncSection")

		local listSec = SnapshotsPage:CreateSection("SNAPSHOT LIST")

		local function getSnapshotNameFromPath(path)
			local cleanPath = string.gsub(path, "\\", "/")
			local parts = string.split(cleanPath, "/")
			local filename = parts[#parts]
			local name = string.gsub(filename, "%.json$", "")
			return name
		end

		function win:RefreshSnapshotsList()
			win._snapshotRows = {}
			for _, child in ipairs(listSec._card:GetChildren()) do
				if child:IsA("Frame") and child.Name ~= "UIListLayout" and child.Name ~= "UIPadding" then
					child:Destroy()
				end
			end
			listSec._n = 0

			local folder = getSnapshotFolder(win)
			local files = {}
			pcall(function()
				if isfolder(folder) then
					files = listfiles(folder)
				end
			end)

			for _, filepath in ipairs(files) do
				if string.match(filepath, "%.json$") then
					local snapName = getSnapshotNameFromPath(filepath)
					listSec:CreateSnapshotRow(
						snapName,
						function()
							win:LoadSnapshot(snapName)
						end,
						function()
							win:SaveSnapshot(snapName)
						end,
						function()
							win:DeleteSnapshot(snapName)
							win:RefreshSnapshotsList()
						end
					)
				end
			end
		end

		syncSec:CreateToggle({
			Title = "Sync Snapshots Across Accounts",
			Desc = "Off: each Roblox account stores its own snapshots, settings, and default. On: all accounts on this executor share one set of snapshots.",
			TranslationKey = "SyncSnapshotsAcrossAccounts",
			Default = win.SettingsConfig.SyncSnapshotsAcrossAccounts,
			Callback = function(v)
				win.SettingsConfig.SyncSnapshotsAcrossAccounts = v
				win:SaveSettings()
				win:RefreshSnapshotsList()
			end
		})

		syncSec:CreateButton({
			Title = "Borrow Snapshot",
			Desc = "Copy a snapshot from another Roblox account on this executor into the current scope.",
			TranslationKey = "BorrowSnapshot",
			Callback = function()
				local otherAccounts = {}
				pcall(function()
					local allFiles = listfiles("mist/snapshots")
					for _, path in ipairs(allFiles) do
						local cleanPath = string.gsub(path, "\\", "/")
						local parts = string.split(cleanPath, "/")
						local folderName = parts[#parts]
						local userId = game:GetService("Players").LocalPlayer and tostring(game:GetService("Players").LocalPlayer.UserId) or "local"
						if folderName ~= userId and folderName ~= "shared" then
							if isfolder(path) then
								table.insert(otherAccounts, { Path = path, UserId = folderName })
							end
						end
					end
				end)

				if #otherAccounts == 0 then
					win:Notify({ Title = "Borrow Snapshot", Content = "No other account snapshot folders found on disk.", Duration = 4 })
					return
				end

				local modal = win:CreateModal({ Title = "Borrow Snapshot", Width = 480, Height = 400 })
				for _, acc in ipairs(otherAccounts) do
					local snapSection = modal:CreateSection("Account: " .. acc.UserId)
					local snaps = {}
					pcall(function()
						snaps = listfiles(acc.Path)
					end)
					local found = false
					for _, snapPath in ipairs(snaps) do
						if string.match(snapPath, "%.json$") then
							found = true
							local snapName = getSnapshotNameFromPath(snapPath)
							snapSection:CreateButton({
								Title = snapName,
								Desc = "Copy this snapshot into your current list.",
								Callback = function()
									local targetFolder = getSnapshotFolder(win)
									pcall(function()
										if not isfolder(targetFolder) then makefolder(targetFolder) end
										local content = readfile(snapPath)
										writefile(targetFolder .. "/" .. snapName .. ".json", content)
									end)
									win:Notify({ Title = "Borrowed Successfully", Content = "Borrowed snapshot '" .. snapName .. "'", Duration = 3 })
									win:RefreshSnapshotsList()
									modal:Close()
								end
							})
						end
					end
					if not found then
						snapSection:CreateLabel("No snapshots found in this folder.")
					end
				end
			end
		})

		local saveSec = SnapshotsPage:CreateSection("AUTO SAVE", nil, "AutoSaveSection")
		saveSec:CreateToggle({
			Title = "Auto Save Snapshots",
			Desc = "Automatically overwrite the current theme default snapshot.",
			TranslationKey = "AutoSaveSnapshots",
			Default = win.SettingsConfig.AutoSaveSnapshots,
			Callback = function(v)
				win.SettingsConfig.AutoSaveSnapshots = v
				win:SaveSettings()
				if v then
					win:TriggerAutoSave()
				end
			end
		})

		saveSec:CreateDropdown({
			Title = "Auto Save Frequency",
			Desc = "Continuous uses a short debounce-like interval; longer intervals reduce disk writes.",
			TranslationKey = "AutoSaveFrequency",
			Options = { "Continuous", "10 seconds", "30 seconds", "1 minute" },
			Default = win.SettingsConfig.AutoSaveFrequency,
			Width = 140,
			Callback = function(v)
				win.SettingsConfig.AutoSaveFrequency = v
				win:SaveSettings()
				if win.SettingsConfig.AutoSaveSnapshots then
					win:TriggerAutoSave()
				end
			end
		})

		local createSec = SnapshotsPage:CreateSection("CREATE SNAPSHOT", nil, "CreateSnapshotSection")
		local snapNameInput = ""
		createSec:CreateInput({
			Title = "Snapshot Name",
			Desc = "Create a new snapshot of current element values.",
			TranslationKey = "SnapshotName",
			Placeholder = "Main Snapshot",
			Callback = function(v)
				snapNameInput = v
			end
		})

		createSec:CreateButton({
			Title = "Create Snapshot",
			Desc = "Save current element values under this name.",
			TranslationKey = "CreateSnapshot",
			Callback = function()
				if snapNameInput ~= "" then
					win:SaveSnapshot(snapNameInput)
					win:RefreshSnapshotsList()
				else
					win:Notify({ Title = "Error", Content = "Please enter a snapshot name first.", Duration = 4 })
				end
			end
		})

		local importJsonInput = ""
		createSec:CreateInput({
			Title = "Import JSON",
			Desc = "Paste snapshot JSON to import.",
			Placeholder = "Paste snapshot JSON here...",
			Callback = function(v)
				importJsonInput = v
			end
		})

		createSec:CreateButton({
			Title = "Import Snapshot",
			Desc = "Import the pasted snapshot JSON under the name in 'Snapshot Name'.",
			Callback = function()
				if #importJsonInput == 0 then
					win:Notify({ Title = "Import Error", Content = "Please paste JSON content first.", Duration = 3 })
					return
				end

				local data
				local parseOk = pcall(function()
					data = game:GetService("HttpService"):JSONDecode(importJsonInput)
				end)

				if not parseOk or not data then
					win:Notify({ Title = "Import Error", Content = "Failed to decode snapshot JSON.", Duration = 4 })
					return
				end

				local name = "Imported_" .. os.date("%m-%d_%H%M")
				if snapNameInput ~= "" then
					name = snapNameInput
				end

				local folder = getSnapshotFolder(win)
				pcall(function()
					if not isfolder("mist") then makefolder("mist") end
					if not isfolder("mist/snapshots") then makefolder("mist/snapshots") end
					if not isfolder(folder) then makefolder(folder) end
				end)

				local filepath = folder .. "/" .. name .. ".json"
				local ok, err = pcall(function()
					writefile(filepath, importJsonInput)
				end)

				if ok then
					win:Notify({ Title = "Snapshot Imported", Content = "Snapshot '" .. name .. "' imported successfully.", Duration = 3 })
					win:RefreshSnapshotsList()
				else
					win:Notify({ Title = "Import Error", Content = "Failed to save snapshot: " .. tostring(err), Duration = 4 })
				end
			end
		})

		-- Load presets and files
		win:refreshThemesList()
		win:RefreshSnapshotsList()

		-- Load default snapshot if it exists
		task.spawn(function()
			local folder = getSnapshotFolder(win)
			local filepath = folder .. "/default.json"
			if isfile(filepath) then
				win:LoadSnapshot("default")
			end
		end)

		-- Apply initial translation key updates
		win:UpdateLanguage(win.SettingsConfig.Language)

		return Settings
	end

----------------------------------------------------------------------
-- Register this instance's unload function for singleton cleanup
----------------------------------------------------------------------
if getgenv then
	getgenv()._MistHubUnload = function()
		if Library._activeInstance then
			pcall(function() Library._activeInstance:Unload() end)
			Library._activeInstance = nil
		end
	end
end

return Library
