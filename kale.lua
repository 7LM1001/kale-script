--!nocheck
-- واجهة شريط جانبي الـتـكـرونـي + نافذة منبثقة متعددة الصفحات (الرئيسية / اللاعب / القنص والكشف / الاستهداف)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if workspace.CurrentCamera then
		Camera = workspace.CurrentCamera
	end
end)

-- ==========================================
-- 1. إعدادات الحالة والألوان والصورة
-- ==========================================
local MODIFIER_NAME = "الـتـكـرونـي"
local DIRECT_IMAGE_URL = "https://i.postimg.cc/MT2My9Sx/image.png"
local DOCK_IMAGE_URL = "https://i.pinimg.com/564x/49/12/b9/4912b9e492c929e2f13cf967bb516ea2.jpg"
local CUSTOM_BACKGROUND_IMAGE = ""
local BACKGROUND_TRANSPARENCY = 0.14
local DOCK_IMAGE_TRANSPARENCY = 0.16

local DEFAULT_WALKSPEED = 16
local DEFAULT_JUMPPOWER = 50
local DEFAULT_FLYSPEED = 60

local ESP_COLORS = {
	{ name = "أحمر", color = Color3.fromRGB(239, 68, 68) },
	{ name = "أخضر", color = Color3.fromRGB(34, 197, 94) },
	{ name = "أزرق", color = Color3.fromRGB(59, 130, 246) },
	{ name = "أصفر", color = Color3.fromRGB(250, 204, 21) },
	{ name = "بنفسجي", color = Color3.fromRGB(168, 85, 247) },
	{ name = "سماوي", color = Color3.fromRGB(34, 211, 238) },
	{ name = "أبيض", color = Color3.fromRGB(255, 255, 255) },
}

local State = {
	-- القنص والكشف (Aimbot & ESP)
	Aimbot = false,
	ShowFOVCircle = true,
	ESP = false,
	ESPColor = ESP_COLORS[1].color,
	ESPFillTransparency = 0.45,
	ESPTargetMode = "avoid_team", -- "avoid_team" | "all"
	AimFOV = 320,
	AimSmoothness = 14,
	AimTargetMode = "avoid_team", -- "avoid_team" | "all"

	-- اللاعب
	WalkSpeedValue = DEFAULT_WALKSPEED,
	JumpPowerValue = DEFAULT_JUMPPOWER,
	FlyEnabled = false,
	FlySpeedValue = DEFAULT_FLYSPEED,
	NoclipEnabled = false,
	InvisibleEnabled = false,

	-- الاستهداف
	SelectedTarget = nil,
	SpectateEnabled = false,
	StickEnabled = false,
	SkinCopySource = "map", -- "map" (سكن الماب/السيرفر) | "original" (السكن الأصلي)

	-- الواجهة
	MinimizedToBubble = false,
	DockOnlyMode = false,
	ActiveTab = "Home",
	Destroyed = false,
}

local Theme = {
	BgDock = Color3.fromRGB(10, 11, 15),
	BgMain = Color3.fromRGB(12, 13, 18),
	BgCard = Color3.fromRGB(18, 20, 28),
	BgTopBar = Color3.fromRGB(14, 16, 22),
	GlassOption = Color3.fromRGB(215, 222, 238),
	SelectedBlackGlass = Color3.fromRGB(6, 8, 12),
	Stroke = Color3.fromRGB(115, 125, 152),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextMuted = Color3.fromRGB(210, 216, 228),
	OffBg = Color3.fromRGB(48, 52, 66),
	OffKnob = Color3.fromRGB(215, 220, 232),
	OnBg = Color3.fromRGB(34, 197, 94),
	OnKnob = Color3.fromRGB(255, 255, 255),
	CloseBg = Color3.fromRGB(127, 29, 29),
}

local allConnections = {}
local function trackConn(conn)
	if conn then
		table.insert(allConnections, conn)
	end
	return conn
end

local function tween(instance, info, props)
	if State.Destroyed or not instance then
		return nil
	end
	local ok, anim = pcall(function()
		return TweenService:Create(instance, info, props)
	end)
	if ok and anim then
		anim:Play()
		return anim
	end
	for k, v in pairs(props) do
		pcall(function()
			instance[k] = v
		end)
	end
	return nil
end

local function fetchUrlBytes(url)
	local okGet, body = pcall(function()
		return game:HttpGet(url)
	end)
	if okGet and type(body) == "string" and #body > 0 then
		return body
	end

	local reqFn = (typeof(request) == "function" and request)
		or (typeof(http_request) == "function" and http_request)
		or (syn and typeof(syn.request) == "function" and syn.request)

	if reqFn then
		local okReq, res = pcall(function()
			return reqFn({ Url = url, Method = "GET" })
		end)
		if okReq and type(res) == "table" and type(res.Body) == "string" and #res.Body > 0 then
			return res.Body
		end
	end

	return nil
end

local sharedLoadedAsset = nil
local imageLabelsToHydrate = {}

local function applyAssetToAll(asset)
	if State.Destroyed then
		return
	end
	sharedLoadedAsset = asset
	for _, lbl in ipairs(imageLabelsToHydrate) do
		if lbl and lbl.Parent then
			lbl.Image = asset
		end
	end
end

local function registerImageLabel(imageLabel)
	table.insert(imageLabelsToHydrate, imageLabel)
	if sharedLoadedAsset then
		imageLabel.Image = sharedLoadedAsset
		return
	end

	if CUSTOM_BACKGROUND_IMAGE ~= "" and CUSTOM_BACKGROUND_IMAGE ~= "rbxassetid://0" then
		imageLabel.Image = CUSTOM_BACKGROUND_IMAGE
	end
end

local dockImageLabelsToHydrate = {}
local sharedDockAsset = nil

local function applyDockAssetToAll(asset)
	if State.Destroyed then
		return
	end
	sharedDockAsset = asset
	for _, lbl in ipairs(dockImageLabelsToHydrate) do
		if lbl and lbl.Parent then
			lbl.Image = asset
		end
	end
end

local function registerDockImageLabel(imageLabel)
	table.insert(dockImageLabelsToHydrate, imageLabel)
	if sharedDockAsset then
		imageLabel.Image = sharedDockAsset
	end
end

if DIRECT_IMAGE_URL ~= "" and typeof(getcustomasset) == "function" and typeof(writefile) == "function" then
	task.spawn(function()
		local data = fetchUrlBytes(DIRECT_IMAGE_URL)
		if data and not State.Destroyed then
			local fileName = "panel_bg_postimg.png"
			local okWrite = pcall(function()
				writefile(fileName, data)
			end)
			if okWrite and not State.Destroyed then
				local okAsset, asset = pcall(function()
					return getcustomasset(fileName)
				end)
				if okAsset and asset and not State.Destroyed then
					applyAssetToAll(asset)
				end
			end
		end
	end)
end

if DOCK_IMAGE_URL ~= "" and typeof(getcustomasset) == "function" and typeof(writefile) == "function" then
	task.spawn(function()
		local data = fetchUrlBytes(DOCK_IMAGE_URL)
		if data and not State.Destroyed then
			local fileName = "dock_bg_pinterest.jpg"
			local okWrite = pcall(function()
				writefile(fileName, data)
			end)
			if okWrite and not State.Destroyed then
				local okAsset, asset = pcall(function()
					return getcustomasset(fileName)
				end)
				if okAsset and asset and not State.Destroyed then
					applyDockAssetToAll(asset)
				end
			end
		end
	end)
end

-- ==========================================
-- 2. بناء الشريط الجانبي والنافذة المنبثقة ومربع التصغير
-- ==========================================
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local oldGui = PlayerGui:FindFirstChild("SideDockControlPanel_Takroni")
if oldGui then
	oldGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SideDockControlPanel_Takroni"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = PlayerGui

-- دائرة مجال القنص (FOV / POV) حول منتصف الشاشة
local FOVCircle = Instance.new("Frame")
FOVCircle.Name = "AimbotFOVCircle"
FOVCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FOVCircle.Position = UDim2.fromScale(0.5, 0.5)
FOVCircle.Size = UDim2.fromOffset(State.AimFOV * 2, State.AimFOV * 2)
FOVCircle.BackgroundTransparency = 1
FOVCircle.BorderSizePixel = 0
FOVCircle.Visible = false
FOVCircle.ZIndex = 5
FOVCircle.Parent = ScreenGui

local FOVCircleCorner = Instance.new("UICorner")
FOVCircleCorner.CornerRadius = UDim.new(1, 0)
FOVCircleCorner.Parent = FOVCircle

local FOVCircleStroke = Instance.new("UIStroke")
FOVCircleStroke.Color = Color3.fromRGB(255, 255, 255)
FOVCircleStroke.Thickness = 1.6
FOVCircleStroke.Transparency = 0.22
FOVCircleStroke.Parent = FOVCircle

local function updateFOVCircleVisual()
	if State.Destroyed or not FOVCircle or not FOVCircle.Parent then
		return
	end
	local diameter = math.max(24, math.floor((State.AimFOV or 320) * 2))
	FOVCircle.Size = UDim2.fromOffset(diameter, diameter)
	FOVCircle.Visible = (State.Aimbot and State.ShowFOVCircle) and true or false
end

local DOCK_WIDTH = 132
local FULL_MAIN_SIZE = UDim2.fromOffset(396, 436)
local OPEN_MAIN_POS = UDim2.new(0, 4, 0.5, -218)
local COLLAPSED_MAIN_SIZE = UDim2.fromOffset(10, 436)
local COLLAPSED_MAIN_POS = UDim2.new(0, 390, 0.5, -218)
local ROOT_WIDTH = 4 + 396 + 8 + DOCK_WIDTH

local RootContainer = Instance.new("Frame")
RootContainer.Name = "RootContainer"
RootContainer.Size = UDim2.fromOffset(ROOT_WIDTH, 468)
RootContainer.Position = UDim2.new(0.5, -math.floor(ROOT_WIDTH * 0.5), 0.5, -234)
RootContainer.BackgroundTransparency = 1
RootContainer.ZIndex = 10
RootContainer.Parent = ScreenGui

local animatedBorderGradients = {}

local function attachAnimatedBorder(targetInstance, thickness, orderIndex, customSequence)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = thickness or 1.8
	stroke.Transparency = 0
	stroke.Parent = targetInstance

	local grad = Instance.new("UIGradient")
	grad.Color = customSequence or ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(26, 30, 42)),
		ColorSequenceKeypoint.new(0.36, Color3.fromRGB(85, 98, 138)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.64, Color3.fromRGB(85, 98, 138)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(26, 30, 42)),
	})
	grad.Rotation = ((orderIndex or 1) - 1) * 75
	grad.Parent = stroke
	table.insert(animatedBorderGradients, grad)
	return stroke, grad
end

local DOCK_GLOW_GRADIENT_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(56, 189, 248)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(168, 85, 247)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(34, 197, 94)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(56, 189, 248)),
})

-- مربع صغير ناعم قابل للسحب عند التصغير
local BUBBLE_SIZE = 54
local BUBBLE_RADIUS = UDim.new(0, 18)

local MiniBubble = Instance.new("Frame")
MiniBubble.Name = "MiniBubble"
MiniBubble.Size = UDim2.fromOffset(BUBBLE_SIZE, BUBBLE_SIZE)
MiniBubble.Position = UDim2.new(0.84, -math.floor(BUBBLE_SIZE * 0.5), 0.22, -math.floor(BUBBLE_SIZE * 0.5))
MiniBubble.BackgroundColor3 = Theme.BgCard
MiniBubble.BackgroundTransparency = 0.12
MiniBubble.BorderSizePixel = 0
MiniBubble.ClipsDescendants = true
MiniBubble.Visible = false
MiniBubble.ZIndex = 40
MiniBubble.Parent = ScreenGui

local MiniBubbleCorner = Instance.new("UICorner")
MiniBubbleCorner.CornerRadius = BUBBLE_RADIUS
MiniBubbleCorner.Parent = MiniBubble
attachAnimatedBorder(MiniBubble, 1.8, 2)

local MiniBubbleScale = Instance.new("UIScale")
MiniBubbleScale.Scale = 1
MiniBubbleScale.Parent = MiniBubble

local MiniBubbleImg = Instance.new("ImageLabel")
MiniBubbleImg.Name = "MiniBubbleImg"
MiniBubbleImg.Size = UDim2.fromScale(1, 1)
MiniBubbleImg.BackgroundTransparency = 1
MiniBubbleImg.BorderSizePixel = 0
MiniBubbleImg.ScaleType = Enum.ScaleType.Crop
MiniBubbleImg.ZIndex = 41
MiniBubbleImg.Parent = MiniBubble
registerImageLabel(MiniBubbleImg)

local MiniBubbleImgCorner = Instance.new("UICorner")
MiniBubbleImgCorner.CornerRadius = BUBBLE_RADIUS
MiniBubbleImgCorner.Parent = MiniBubbleImg

local MiniBubbleTint = Instance.new("Frame")
MiniBubbleTint.Size = UDim2.fromScale(1, 1)
MiniBubbleTint.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
MiniBubbleTint.BackgroundTransparency = 0.68
MiniBubbleTint.BorderSizePixel = 0
MiniBubbleTint.ZIndex = 42
MiniBubbleTint.Parent = MiniBubble

local MiniBubbleTintCorner = Instance.new("UICorner")
MiniBubbleTintCorner.CornerRadius = BUBBLE_RADIUS
MiniBubbleTintCorner.Parent = MiniBubbleTint

local MiniBubbleBtn = Instance.new("TextButton")
MiniBubbleBtn.Name = "MiniBubbleBtn"
MiniBubbleBtn.Size = UDim2.fromScale(1, 1)
MiniBubbleBtn.BackgroundTransparency = 1
MiniBubbleBtn.Text = ""
MiniBubbleBtn.AutoButtonColor = false
MiniBubbleBtn.Active = true
MiniBubbleBtn.ZIndex = 43
MiniBubbleBtn.Parent = MiniBubble

-- الشريط الجانبي العمودي
local DockBar = Instance.new("Frame")
DockBar.Name = "DockBar"
DockBar.Size = UDim2.fromOffset(DOCK_WIDTH, 460)
DockBar.Position = UDim2.new(1, -DOCK_WIDTH, 0.5, -230)
DockBar.BackgroundColor3 = Theme.BgDock
DockBar.BackgroundTransparency = 0.25
DockBar.BorderSizePixel = 0
DockBar.ClipsDescendants = true
DockBar.Visible = true
DockBar.ZIndex = 20
DockBar.Parent = RootContainer

local DockCorner = Instance.new("UICorner")
DockCorner.CornerRadius = UDim.new(0, 18)
DockCorner.Parent = DockBar

local DockStroke = Instance.new("UIStroke")
DockStroke.Color = Theme.Stroke
DockStroke.Thickness = 1.4
DockStroke.Transparency = 0.25
DockStroke.Parent = DockBar

local DockBgLayer = Instance.new("Frame")
DockBgLayer.Name = "DockBgLayer"
DockBgLayer.Size = UDim2.fromScale(1, 1)
DockBgLayer.BackgroundTransparency = 1
DockBgLayer.ClipsDescendants = true
DockBgLayer.ZIndex = 20
DockBgLayer.Parent = DockBar

local DockBgImage = Instance.new("ImageLabel")
DockBgImage.Name = "DockBgImage"
DockBgImage.Size = UDim2.fromScale(1, 1)
DockBgImage.Position = UDim2.fromScale(0, 0)
DockBgImage.BackgroundTransparency = 1
DockBgImage.Image = ""
DockBgImage.ImageTransparency = DOCK_IMAGE_TRANSPARENCY
DockBgImage.ScaleType = Enum.ScaleType.Crop
DockBgImage.ZIndex = 20
DockBgImage.Parent = DockBgLayer

local DockBgCorner = Instance.new("UICorner")
DockBgCorner.CornerRadius = UDim.new(0, 18)
DockBgCorner.Parent = DockBgImage
registerDockImageLabel(DockBgImage)

local DockOverlay = Instance.new("Frame")
DockOverlay.Name = "DockOverlay"
DockOverlay.Size = UDim2.fromScale(1, 1)
DockOverlay.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
DockOverlay.BackgroundTransparency = 0.68
DockOverlay.BorderSizePixel = 0
DockOverlay.ZIndex = 21
DockOverlay.Parent = DockBgLayer

local DockOverlayCorner = Instance.new("UICorner")
DockOverlayCorner.CornerRadius = UDim.new(0, 18)
DockOverlayCorner.Parent = DockOverlay

local DockList = Instance.new("Frame")
DockList.Name = "DockList"
DockList.Size = UDim2.new(1, -12, 1, -124)
DockList.Position = UDim2.fromOffset(6, 14)
DockList.BackgroundTransparency = 1
DockList.Visible = true
DockList.ZIndex = 22
DockList.Parent = DockBar

local DockLayout = Instance.new("UIListLayout")
DockLayout.FillDirection = Enum.FillDirection.Vertical
DockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
DockLayout.VerticalAlignment = Enum.VerticalAlignment.Top
DockLayout.Padding = UDim.new(0, 7)
DockLayout.SortOrder = Enum.SortOrder.LayoutOrder
DockLayout.Parent = DockList

local function styleGlassDockActionBtn(btn, bgCol, bgTrans, borderCol, thickness, orderIdx)
	btn.BackgroundColor3 = bgCol
	btn.BackgroundTransparency = bgTrans
	btn.TextColor3 = Theme.TextPrimary
	btn.TextSize = 12
	btn.Font = Enum.Font.BuilderSans
	btn.AutoButtonColor = false
	btn.ZIndex = 23

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 9)
	c.Parent = btn

	local s, _ = attachAnimatedBorder(btn, thickness or 1.6, orderIdx or 1, DOCK_GLOW_GRADIENT_SEQ)
	if borderCol then
		s.Color = borderCol
	end
	return s
end

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Name = "MinimizeBtn"
MinimizeBtn.Size = UDim2.new(1, -20, 0, 26)
MinimizeBtn.Position = UDim2.new(0, 10, 1, -100)
MinimizeBtn.Text = "— تصغير القائمة"
MinimizeBtn.Parent = DockBar
styleGlassDockActionBtn(MinimizeBtn, Theme.GlassOption, 0.80, nil, 1.6, 5)

local DockOnlyBtn = Instance.new("TextButton")
DockOnlyBtn.Name = "DockOnlyBtn"
DockOnlyBtn.Size = UDim2.new(1, -20, 0, 26)
DockOnlyBtn.Position = UDim2.new(0, 10, 1, -68)
DockOnlyBtn.Text = "☰ الشريط الجانبي"
DockOnlyBtn.Parent = DockBar
local DockOnlyStroke = styleGlassDockActionBtn(DockOnlyBtn, Theme.GlassOption, 0.80, nil, 1.6, 6)

local CloseScriptBtn = Instance.new("TextButton")
CloseScriptBtn.Name = "CloseScriptBtn"
CloseScriptBtn.Size = UDim2.new(1, -20, 0, 26)
CloseScriptBtn.Position = UDim2.new(0, 10, 1, -36)
CloseScriptBtn.Text = "X إغلاق"
CloseScriptBtn.Parent = DockBar
styleGlassDockActionBtn(CloseScriptBtn, Theme.CloseBg, 0.45, Color3.fromRGB(248, 113, 113), 1.6, 7)

-- القائمة الكاملة على اليسار
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = FULL_MAIN_SIZE
MainFrame.Position = OPEN_MAIN_POS
MainFrame.BackgroundColor3 = Theme.BgMain
MainFrame.BackgroundTransparency = 0.35
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Visible = true
MainFrame.ZIndex = 12
MainFrame.Parent = RootContainer

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 20)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Theme.Stroke
MainStroke.Thickness = 1.5
MainStroke.Transparency = 0.25
MainStroke.Parent = MainFrame

local BgLayer = Instance.new("Frame")
BgLayer.Name = "BgLayer"
BgLayer.Size = UDim2.fromScale(1, 1)
BgLayer.BackgroundTransparency = 1
BgLayer.ClipsDescendants = true
BgLayer.ZIndex = 12
BgLayer.Parent = MainFrame

local CustomBgImage = Instance.new("ImageLabel")
CustomBgImage.Name = "CustomBackgroundImage"
CustomBgImage.Size = UDim2.fromScale(1, 1)
CustomBgImage.Position = UDim2.fromScale(0, 0)
CustomBgImage.BackgroundTransparency = 1
CustomBgImage.Image = ""
CustomBgImage.ImageTransparency = BACKGROUND_TRANSPARENCY
CustomBgImage.ScaleType = Enum.ScaleType.Crop
CustomBgImage.ZIndex = 12
CustomBgImage.Parent = BgLayer

local BgCorner = Instance.new("UICorner")
BgCorner.CornerRadius = UDim.new(0, 20)
BgCorner.Parent = CustomBgImage
registerImageLabel(CustomBgImage)

local SoftOverlay = Instance.new("Frame")
SoftOverlay.Name = "SoftOverlay"
SoftOverlay.Size = UDim2.fromScale(1, 1)
SoftOverlay.Position = UDim2.fromScale(0, 0)
SoftOverlay.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
SoftOverlay.BackgroundTransparency = 0.72
SoftOverlay.BorderSizePixel = 0
SoftOverlay.ZIndex = 13
SoftOverlay.Parent = BgLayer

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 46)
TopBar.BackgroundColor3 = Theme.BgTopBar
TopBar.BackgroundTransparency = 0.28
TopBar.BorderSizePixel = 0
TopBar.Visible = true
TopBar.ZIndex = 22
TopBar.Parent = MainFrame

local TopBarCorner = Instance.new("UICorner")
TopBarCorner.CornerRadius = UDim.new(0, 20)
TopBarCorner.Parent = TopBar

local TopBarFiller = Instance.new("Frame")
TopBarFiller.Size = UDim2.new(1, 0, 0, 20)
TopBarFiller.Position = UDim2.new(0, 0, 1, -20)
TopBarFiller.BackgroundColor3 = Theme.BgTopBar
TopBarFiller.BackgroundTransparency = 0.28
TopBarFiller.BorderSizePixel = 0
TopBarFiller.ZIndex = 22
TopBarFiller.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -28, 1, 0)
TitleLabel.Position = UDim2.fromOffset(14, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = MODIFIER_NAME .. " — الرئيسية"
TitleLabel.TextColor3 = Theme.TextPrimary
TitleLabel.TextSize = 16
TitleLabel.Font = Enum.Font.BuilderSans
TitleLabel.TextXAlignment = Enum.TextXAlignment.Right
TitleLabel.ZIndex = 24
TitleLabel.Parent = TopBar

local ContentArea = Instance.new("Frame")
ContentArea.Name = "ContentArea"
ContentArea.Size = UDim2.new(1, -20, 1, -56)
ContentArea.Position = UDim2.fromOffset(10, 50)
ContentArea.BackgroundTransparency = 1
ContentArea.Visible = true
ContentArea.ZIndex = 25
ContentArea.Parent = MainFrame

local PanelMotionBlur = Instance.new("Frame")
PanelMotionBlur.Name = "PanelMotionBlur"
PanelMotionBlur.Size = UDim2.fromScale(1.24, 1)
PanelMotionBlur.Position = UDim2.fromScale(-0.12, 0)
PanelMotionBlur.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
PanelMotionBlur.BackgroundTransparency = 1
PanelMotionBlur.BorderSizePixel = 0
PanelMotionBlur.Visible = false
PanelMotionBlur.ZIndex = 19
PanelMotionBlur.Parent = MainFrame

local PanelBlurGrad = Instance.new("UIGradient")
PanelBlurGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.00, 1.00),
	NumberSequenceKeypoint.new(0.18, 0.30),
	NumberSequenceKeypoint.new(0.50, 0.06),
	NumberSequenceKeypoint.new(0.82, 0.30),
	NumberSequenceKeypoint.new(1.00, 1.00),
})
PanelBlurGrad.Parent = PanelMotionBlur

local function triggerPanelMotionBlur(peakAlpha, duration, slideOffset)
	if State.Destroyed or not PanelMotionBlur or not PanelMotionBlur.Parent then
		return
	end
	local alpha = peakAlpha or 0.52
	local dur = duration or 0.38
	local offset = slideOffset or 32

	PanelMotionBlur.Visible = true
	PanelMotionBlur.Position = UDim2.fromOffset(offset, 0)
	PanelMotionBlur.BackgroundTransparency = math.clamp(1 - alpha, 0.18, 0.95)
	local anim = tween(PanelMotionBlur, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(-offset, 0),
		BackgroundTransparency = 1,
	})
	if anim then
		anim.Completed:Connect(function()
			if not State.Destroyed and PanelMotionBlur and PanelMotionBlur.BackgroundTransparency >= 0.98 then
				PanelMotionBlur.Visible = false
			end
		end)
	else
		PanelMotionBlur.Visible = false
	end
end

-- ==========================================
-- الصفحة الرئيسية
-- ==========================================
local HomePage = Instance.new("Frame")
HomePage.Name = "HomePage"
HomePage.Size = UDim2.fromScale(1, 1)
HomePage.BackgroundTransparency = 1
HomePage.Visible = true
HomePage.ZIndex = 25
HomePage.Parent = ContentArea

local HomeLayout = Instance.new("UIListLayout")
HomeLayout.Padding = UDim.new(0, 9)
HomeLayout.FillDirection = Enum.FillDirection.Vertical
HomeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
HomeLayout.SortOrder = Enum.SortOrder.LayoutOrder
HomeLayout.Parent = HomePage

local AccountCard = Instance.new("Frame")
AccountCard.Name = "AccountCard"
AccountCard.LayoutOrder = 1
AccountCard.Size = UDim2.new(1, 0, 0, 106)
AccountCard.BackgroundColor3 = Theme.BgCard
AccountCard.BackgroundTransparency = 0.84
AccountCard.Visible = true
AccountCard.ZIndex = 26
AccountCard.Parent = HomePage

local AccCorner = Instance.new("UICorner")
AccCorner.CornerRadius = UDim.new(0, 14)
AccCorner.Parent = AccountCard
attachAnimatedBorder(AccountCard, 2.0, 1)

local AvatarFrame = Instance.new("Frame")
AvatarFrame.Size = UDim2.fromOffset(70, 70)
AvatarFrame.Position = UDim2.new(1, -84, 0.5, -35)
AvatarFrame.BackgroundColor3 = Theme.BgTopBar
AvatarFrame.BackgroundTransparency = 0.2
AvatarFrame.ClipsDescendants = true
AvatarFrame.ZIndex = 27
AvatarFrame.Parent = AccountCard

local AvatarCorner = Instance.new("UICorner")
AvatarCorner.CornerRadius = UDim.new(1, 0)
AvatarCorner.Parent = AvatarFrame
attachAnimatedBorder(AvatarFrame, 1.6, 2)

local PlayerAvatarImg = Instance.new("ImageLabel")
PlayerAvatarImg.Size = UDim2.fromScale(1, 1)
PlayerAvatarImg.BackgroundTransparency = 1
PlayerAvatarImg.ScaleType = Enum.ScaleType.Crop
PlayerAvatarImg.ZIndex = 27
PlayerAvatarImg.Parent = AvatarFrame

task.spawn(function()
	local okThumb, content = pcall(function()
		return Players:GetUserThumbnailAsync(
			LocalPlayer.UserId,
			Enum.ThumbnailType.AvatarBust,
			Enum.ThumbnailSize.Size150x150
		)
	end)
	if okThumb and content and not State.Destroyed and PlayerAvatarImg and PlayerAvatarImg.Parent then
		PlayerAvatarImg.Image = content
	end
end)

local DisplayNameLbl = Instance.new("TextLabel")
DisplayNameLbl.Size = UDim2.new(1, -106, 0, 22)
DisplayNameLbl.Position = UDim2.fromOffset(14, 18)
DisplayNameLbl.BackgroundTransparency = 1
DisplayNameLbl.Text = LocalPlayer.DisplayName
DisplayNameLbl.TextColor3 = Theme.TextPrimary
DisplayNameLbl.TextSize = 16
DisplayNameLbl.Font = Enum.Font.BuilderSans
DisplayNameLbl.TextXAlignment = Enum.TextXAlignment.Right
DisplayNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
DisplayNameLbl.ZIndex = 27
DisplayNameLbl.Parent = AccountCard

local UsernameLbl = Instance.new("TextLabel")
UsernameLbl.Size = UDim2.new(1, -106, 0, 18)
UsernameLbl.Position = UDim2.fromOffset(14, 41)
UsernameLbl.BackgroundTransparency = 1
UsernameLbl.Text = "@" .. LocalPlayer.Name .. "  |  ID: " .. tostring(LocalPlayer.UserId)
UsernameLbl.TextColor3 = Theme.TextMuted
UsernameLbl.TextSize = 12
UsernameLbl.Font = Enum.Font.BuilderSans
UsernameLbl.TextXAlignment = Enum.TextXAlignment.Right
UsernameLbl.TextTruncate = Enum.TextTruncate.AtEnd
UsernameLbl.ZIndex = 27
UsernameLbl.Parent = AccountCard

local ServerCountLbl = Instance.new("TextLabel")
ServerCountLbl.Size = UDim2.new(1, -106, 0, 20)
ServerCountLbl.Position = UDim2.fromOffset(14, 62)
ServerCountLbl.BackgroundTransparency = 1
ServerCountLbl.Text = ""
ServerCountLbl.TextColor3 = Color3.fromRGB(134, 239, 172)
ServerCountLbl.TextSize = 13
ServerCountLbl.Font = Enum.Font.BuilderSans
ServerCountLbl.TextXAlignment = Enum.TextXAlignment.Right
ServerCountLbl.ZIndex = 27
ServerCountLbl.Parent = AccountCard

local function refreshServerCount()
	if State.Destroyed or not ServerCountLbl or not ServerCountLbl.Parent then
		return
	end
	local currentCount = #Players:GetPlayers()
	local maxPlrs = Players.MaxPlayers
	if maxPlrs and maxPlrs > 0 then
		ServerCountLbl.Text = "الموجودون في السيرفر: " .. tostring(currentCount) .. " / " .. tostring(maxPlrs)
	else
		ServerCountLbl.Text = "الموجودون في السيرفر: " .. tostring(currentCount)
	end
end

trackConn(Players.PlayerAdded:Connect(refreshServerCount))
trackConn(Players.PlayerRemoving:Connect(refreshServerCount))
refreshServerCount()

local InfoCard = Instance.new("Frame")
InfoCard.Name = "InfoCard"
InfoCard.LayoutOrder = 2
InfoCard.Size = UDim2.new(1, 0, 0, 114)
InfoCard.BackgroundColor3 = Theme.BgCard
InfoCard.BackgroundTransparency = 0.84
InfoCard.Visible = true
InfoCard.ZIndex = 26
InfoCard.Parent = HomePage

local InfoCorner = Instance.new("UICorner")
InfoCorner.CornerRadius = UDim.new(0, 14)
InfoCorner.Parent = InfoCard
attachAnimatedBorder(InfoCard, 2.0, 3)

local InfoTitle = Instance.new("TextLabel")
InfoTitle.Size = UDim2.new(1, -28, 0, 22)
InfoTitle.Position = UDim2.fromOffset(14, 9)
InfoTitle.BackgroundTransparency = 1
InfoTitle.Text = "معلومات " .. MODIFIER_NAME
InfoTitle.TextColor3 = Theme.TextPrimary
InfoTitle.TextSize = 15
InfoTitle.Font = Enum.Font.BuilderSans
InfoTitle.TextXAlignment = Enum.TextXAlignment.Right
InfoTitle.ZIndex = 27
InfoTitle.Parent = InfoCard

local InfoBody = Instance.new("TextLabel")
InfoBody.Size = UDim2.new(1, -28, 0, 74)
InfoBody.Position = UDim2.fromOffset(14, 32)
InfoBody.BackgroundTransparency = 1
InfoBody.Text = "• اللاعب: سرعة جري، قوة نط، طيران، اختراق جدران، اختفاء.\n• القنص والكشف: قنص تلقائي وكاشف أماكن بخيار استهداف مستقل.\n• الاستهداف: تحديد لاعب ومراقبة، تنقل، نسخ سكن، تتبّع."
InfoBody.TextColor3 = Theme.TextMuted
InfoBody.TextSize = 12
InfoBody.Font = Enum.Font.BuilderSans
InfoBody.TextXAlignment = Enum.TextXAlignment.Right
InfoBody.TextYAlignment = Enum.TextYAlignment.Top
InfoBody.TextWrapped = true
InfoBody.ZIndex = 27
InfoBody.Parent = InfoCard

local StatusCard = Instance.new("Frame")
StatusCard.Name = "StatusCard"
StatusCard.LayoutOrder = 3
StatusCard.Size = UDim2.new(1, 0, 0, 134)
StatusCard.BackgroundColor3 = Theme.BgCard
StatusCard.BackgroundTransparency = 0.84
StatusCard.Visible = true
StatusCard.ZIndex = 26
StatusCard.Parent = HomePage

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 14)
StatusCorner.Parent = StatusCard
attachAnimatedBorder(StatusCard, 2.0, 4)

local StatusTitle = Instance.new("TextLabel")
StatusTitle.Size = UDim2.new(1, -28, 0, 20)
StatusTitle.Position = UDim2.fromOffset(14, 8)
StatusTitle.BackgroundTransparency = 1
StatusTitle.Text = "حالة الخيارات الحالية"
StatusTitle.TextColor3 = Theme.TextPrimary
StatusTitle.TextSize = 14
StatusTitle.Font = Enum.Font.BuilderSans
StatusTitle.TextXAlignment = Enum.TextXAlignment.Right
StatusTitle.ZIndex = 27
StatusTitle.Parent = StatusCard

local StatusSummaryLbl = Instance.new("TextLabel")
StatusSummaryLbl.Size = UDim2.new(1, -28, 0, 38)
StatusSummaryLbl.Position = UDim2.fromOffset(14, 29)
StatusSummaryLbl.BackgroundTransparency = 1
StatusSummaryLbl.Text = ""
StatusSummaryLbl.TextColor3 = Theme.TextMuted
StatusSummaryLbl.TextSize = 12
StatusSummaryLbl.Font = Enum.Font.BuilderSans
StatusSummaryLbl.TextXAlignment = Enum.TextXAlignment.Right
StatusSummaryLbl.TextYAlignment = Enum.TextYAlignment.Top
StatusSummaryLbl.TextWrapped = true
StatusSummaryLbl.ZIndex = 27
StatusSummaryLbl.Parent = StatusCard

local ActiveOptionsTitleLbl = Instance.new("TextLabel")
ActiveOptionsTitleLbl.Size = UDim2.new(1, -28, 0, 18)
ActiveOptionsTitleLbl.Position = UDim2.fromOffset(14, 72)
ActiveOptionsTitleLbl.BackgroundTransparency = 1
ActiveOptionsTitleLbl.Text = "الخيارات المفعّلة:"
ActiveOptionsTitleLbl.TextColor3 = Color3.fromRGB(134, 239, 172)
ActiveOptionsTitleLbl.TextSize = 12
ActiveOptionsTitleLbl.Font = Enum.Font.BuilderSans
ActiveOptionsTitleLbl.TextXAlignment = Enum.TextXAlignment.Right
ActiveOptionsTitleLbl.ZIndex = 27
ActiveOptionsTitleLbl.Parent = StatusCard

local ActiveOptionsListLbl = Instance.new("TextLabel")
ActiveOptionsListLbl.Size = UDim2.new(1, -28, 0, 36)
ActiveOptionsListLbl.Position = UDim2.fromOffset(14, 91)
ActiveOptionsListLbl.BackgroundTransparency = 1
ActiveOptionsListLbl.Text = ""
ActiveOptionsListLbl.TextColor3 = Color3.fromRGB(74, 222, 128)
ActiveOptionsListLbl.TextSize = 12
ActiveOptionsListLbl.Font = Enum.Font.BuilderSans
ActiveOptionsListLbl.TextXAlignment = Enum.TextXAlignment.Right
ActiveOptionsListLbl.TextYAlignment = Enum.TextYAlignment.Top
ActiveOptionsListLbl.TextWrapped = true
ActiveOptionsListLbl.ZIndex = 27
ActiveOptionsListLbl.Parent = StatusCard

local function refreshHomeStatusSummary()
	if State.Destroyed then
		return
	end
	local aimStr = State.Aimbot and "مفعّل" or "متوقف"
	local espStr = State.ESP and "مفعّل" or "متوقف"
	local flyStr = State.FlyEnabled and "مفعّل" or "متوقف"
	local clipStr = State.NoclipEnabled and "مفعّل" or "متوقف"
	local invStr = State.InvisibleEnabled and "مفعّل" or "متوقف"
	StatusSummaryLbl.Text = string.format(
		"القنص: %s | الكشف: %s | الطيران: %s\nاختراق الجدران: %s | الاختفاء: %s",
		aimStr, espStr, flyStr, clipStr, invStr
	)

	local activeItems = {}
	if State.Aimbot then
		table.insert(activeItems, "القنص التلقائي")
	end
	if State.ESP then
		table.insert(activeItems, "كاشف الأماكن")
	end
	if State.FlyEnabled then
		table.insert(activeItems, "الطيران (" .. tostring(State.FlySpeedValue) .. ")")
	end
	if State.NoclipEnabled then
		table.insert(activeItems, "اختراق الجدران")
	end
	if State.InvisibleEnabled then
		table.insert(activeItems, "الاختفاء")
	end
	if State.WalkSpeedValue ~= DEFAULT_WALKSPEED then
		table.insert(activeItems, "السرعة (" .. tostring(State.WalkSpeedValue) .. ")")
	end
	if State.JumpPowerValue ~= DEFAULT_JUMPPOWER then
		table.insert(activeItems, "قوة النط (" .. tostring(State.JumpPowerValue) .. ")")
	end
	if State.SpectateEnabled and State.SelectedTarget then
		table.insert(activeItems, "مشاهدة " .. State.SelectedTarget.Name)
	end
	if State.StickEnabled and State.SelectedTarget then
		table.insert(activeItems, "التصاق " .. State.SelectedTarget.Name)
	end

	ActiveOptionsListLbl.Text = (#activeItems > 0) and ("• " .. table.concat(activeItems, "  •  ")) or ""
end
refreshHomeStatusSummary()

-- ==========================================
-- الصفحات الفرعية
-- ==========================================
local SubPages = {}
local TAB_ARABIC_TITLES = {
	Home = "الرئيسية",
	Player = "اللاعب",
	CombatESP = "القنص والكشف",
	Target = "الاستهداف",
}

local function createCleanSubPage(pageKey, scrolling)
	local Page = Instance.new("Frame")
	Page.Name = "SubPage_" .. pageKey
	Page.Size = UDim2.fromScale(1, 1)
	Page.BackgroundTransparency = 1
	Page.Visible = false
	Page.ZIndex = 25
	Page.Parent = ContentArea
	SubPages[pageKey] = Page

	if scrolling then
		local Scroll = Instance.new("ScrollingFrame")
		Scroll.Name = "Scroll_" .. pageKey
		Scroll.Size = UDim2.fromScale(1, 1)
		Scroll.BackgroundTransparency = 1
		Scroll.BorderSizePixel = 0
		Scroll.ScrollBarThickness = 4
		Scroll.ScrollBarImageColor3 = Theme.Stroke
		Scroll.CanvasSize = UDim2.fromOffset(0, 0)
		Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		Scroll.Visible = true
		Scroll.ZIndex = 25
		Scroll.Parent = Page

		local Pad = Instance.new("UIPadding")
		Pad.PaddingTop = UDim.new(0, 2)
		Pad.PaddingBottom = UDim.new(0, 10)
		Pad.PaddingLeft = UDim.new(0, 2)
		Pad.PaddingRight = UDim.new(0, 6)
		Pad.Parent = Scroll

		local Layout = Instance.new("UIListLayout")
		Layout.Padding = UDim.new(0, 7)
		Layout.FillDirection = Enum.FillDirection.Vertical
		Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		Layout.SortOrder = Enum.SortOrder.LayoutOrder
		Layout.Parent = Scroll

		return Page, Scroll
	else
		local Box = Instance.new("Frame")
		Box.Name = "Box_" .. pageKey
		Box.Size = UDim2.fromScale(1, 1)
		Box.BackgroundColor3 = Theme.BgCard
		Box.BackgroundTransparency = 0.85
		Box.Visible = true
		Box.ZIndex = 26
		Box.Parent = Page

		local Corner = Instance.new("UICorner")
		Corner.CornerRadius = UDim.new(0, 12)
		Corner.Parent = Box
		attachAnimatedBorder(Box, 1.9, 2)

		local Pad = Instance.new("UIPadding")
		Pad.PaddingTop = UDim.new(0, 10)
		Pad.PaddingBottom = UDim.new(0, 10)
		Pad.PaddingLeft = UDim.new(0, 12)
		Pad.PaddingRight = UDim.new(0, 12)
		Pad.Parent = Box

		local Layout = Instance.new("UIListLayout")
		Layout.Padding = UDim.new(0, 8)
		Layout.FillDirection = Enum.FillDirection.Vertical
		Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		Layout.SortOrder = Enum.SortOrder.LayoutOrder
		Layout.Parent = Box

		return Page, Box
	end
end

local dockHighlighters = {}

local function showPageCleanly(tabKey)
	local arName = TAB_ARABIC_TITLES[tabKey] or tabKey
	TitleLabel.Text = MODIFIER_NAME .. " — " .. arName

	if tabKey == "Home" then
		HomePage.Visible = true
		HomePage.Position = UDim2.fromOffset(0, 0)
		for _, page in pairs(SubPages) do
			page.Visible = false
			page.Position = UDim2.fromOffset(0, 0)
		end
		refreshServerCount()
		refreshHomeStatusSummary()
	else
		HomePage.Visible = false
		HomePage.Position = UDim2.fromOffset(0, 0)
		for key, page in pairs(SubPages) do
			local active = (key == tabKey)
			page.Visible = active
			page.Position = UDim2.fromOffset(0, 0)
		end
	end
end

local function refreshDockOnlyButton()
	if State.Destroyed or not DockOnlyBtn or not DockOnlyBtn.Parent then
		return
	end
	if State.DockOnlyMode then
		DockOnlyBtn.Text = "☰ فتح القوائم"
		DockOnlyStroke.Color = Theme.OnBg
		DockOnlyBtn.BackgroundColor3 = Theme.SelectedBlackGlass
		DockOnlyBtn.BackgroundTransparency = 0.35
	else
		DockOnlyBtn.Text = "☰ الشريط الجانبي"
		DockOnlyStroke.Color = Color3.fromRGB(255, 255, 255)
		DockOnlyBtn.BackgroundColor3 = Theme.GlassOption
		DockOnlyBtn.BackgroundTransparency = 0.80
	end
end

local dockAnimToken = 0

local function setDockOnlyMode(dockOnly)
	if State.Destroyed then
		return
	end
	dockAnimToken = dockAnimToken + 1
	local myToken = dockAnimToken

	State.DockOnlyMode = dockOnly
	State.MinimizedToBubble = false
	MiniBubble.Visible = false
	RootContainer.Visible = true
	DockBar.Visible = true
	DockList.Visible = true
	refreshDockOnlyButton()

	local info = TweenInfo.new(0.32, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	if dockOnly then
		ContentArea.Visible = false
		TopBar.Visible = false
		triggerPanelMotionBlur(0.34, 0.28, 22)

		local anim = tween(MainFrame, info, {
			Size = COLLAPSED_MAIN_SIZE,
			Position = COLLAPSED_MAIN_POS,
			BackgroundTransparency = 0.94,
		})
		tween(MainStroke, info, { Transparency = 0.9 })

		if anim then
			anim.Completed:Connect(function()
				if not State.Destroyed and dockAnimToken == myToken and State.DockOnlyMode then
					MainFrame.Visible = false
					MainFrame.Size = FULL_MAIN_SIZE
					MainFrame.Position = OPEN_MAIN_POS
					MainFrame.BackgroundTransparency = 0.35
					MainStroke.Transparency = 0.25
				end
			end)
		else
			MainFrame.Visible = false
			MainFrame.Size = FULL_MAIN_SIZE
			MainFrame.Position = OPEN_MAIN_POS
			MainFrame.BackgroundTransparency = 0.35
			MainStroke.Transparency = 0.25
		end
	else
		showPageCleanly(State.ActiveTab)
		MainFrame.Size = COLLAPSED_MAIN_SIZE
		MainFrame.Position = COLLAPSED_MAIN_POS
		MainFrame.BackgroundTransparency = 0.94
		MainStroke.Transparency = 0.9
		MainFrame.Visible = true
		TopBar.Visible = true
		ContentArea.Visible = true
		triggerPanelMotionBlur(0.42, 0.34, 24)

		tween(MainFrame, info, {
			Size = FULL_MAIN_SIZE,
			Position = OPEN_MAIN_POS,
			BackgroundTransparency = 0.35,
		})
		tween(MainStroke, info, { Transparency = 0.25 })
	end
end

local function setMinimizedToBubble(minimized)
	if State.Destroyed then
		return
	end
	dockAnimToken = dockAnimToken + 1
	State.MinimizedToBubble = minimized

	if minimized then
		State.DockOnlyMode = false
		refreshDockOnlyButton()
		RootContainer.Visible = false
		MiniBubbleScale.Scale = 0.78
		MiniBubble.Visible = true
		tween(MiniBubbleScale, TweenInfo.new(0.32, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Scale = 1,
		})
	else
		MiniBubble.Visible = false
		State.DockOnlyMode = false
		refreshDockOnlyButton()
		RootContainer.Visible = true
		DockBar.Visible = true
		DockList.Visible = true
		MainFrame.Visible = true
		MainFrame.Size = FULL_MAIN_SIZE
		MainFrame.Position = OPEN_MAIN_POS
		MainFrame.BackgroundTransparency = 0.35
		MainStroke.Transparency = 0.25
		ContentArea.Visible = true
		TopBar.Visible = true
		triggerPanelMotionBlur(0.48, 0.36, 26)
		showPageCleanly(State.ActiveTab)
	end
end

local function selectTab(tabKey)
	State.ActiveTab = tabKey
	if State.MinimizedToBubble or State.DockOnlyMode then
		setMinimizedToBubble(false)
	end

	RootContainer.Visible = true
	DockBar.Visible = true
	DockList.Visible = true
	MainFrame.Size = FULL_MAIN_SIZE
	MainFrame.Position = OPEN_MAIN_POS
	MainFrame.BackgroundTransparency = 0.35
	MainStroke.Transparency = 0.25
	MainFrame.Visible = true
	ContentArea.Visible = true
	TopBar.Visible = true

	triggerPanelMotionBlur(0.52, 0.38, 30)
	showPageCleanly(tabKey)

	for key, fn in pairs(dockHighlighters) do
		fn(key == tabKey)
	end
end

MinimizeBtn.MouseButton1Click:Connect(function()
	setMinimizedToBubble(true)
end)

DockOnlyBtn.MouseButton1Click:Connect(function()
	setDockOnlyMode(not State.DockOnlyMode)
end)

-- ==========================================
-- 3. نظام السحب (النافذة والشريط + مربع التصغير)
-- ==========================================
do
	local dragging = false
	local dragInput = nil
	local dragStart = Vector2.zero
	local startPos = RootContainer.Position

	local function beginDrag(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = RootContainer.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end

	trackConn(TopBar.InputBegan:Connect(beginDrag))
	trackConn(DockBar.InputBegan:Connect(beginDrag))

	trackConn(TopBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
			dragInput = input
		end
	end))

	trackConn(DockBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
			dragInput = input
		end
	end))

	trackConn(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
			local delta = input.Position - dragStart
			RootContainer.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
end

do
	local isHolding = false
	local isDraggingBubble = false
	local pressStartPos = Vector2.zero
	local bubbleStartPos = MiniBubble.Position
	local pressStartClock = 0
	local HOLD_THRESHOLD_SEC = 0.22

	trackConn(MiniBubbleBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			isHolding = true
			isDraggingBubble = false
			pressStartPos = Vector2.new(input.Position.X, input.Position.Y)
			bubbleStartPos = MiniBubble.Position
			pressStartClock = os.clock()
		end
	end))

	trackConn(MiniBubbleBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			local wasDragging = isDraggingBubble
			local heldDuration = os.clock() - pressStartClock
			isHolding = false
			isDraggingBubble = false

			if not wasDragging and heldDuration <= HOLD_THRESHOLD_SEC then
				setMinimizedToBubble(false)
			end
		end
	end))

	trackConn(UserInputService.InputChanged:Connect(function(input)
		if not isHolding or not MiniBubble.Visible then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
			local nowPos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = nowPos - pressStartPos
			local heldDuration = os.clock() - pressStartClock

			if heldDuration >= HOLD_THRESHOLD_SEC or delta.Magnitude > 4 then
				isDraggingBubble = true
				MiniBubble.Position = UDim2.new(
					bubbleStartPos.X.Scale,
					bubbleStartPos.X.Offset + delta.X,
					bubbleStartPos.Y.Scale,
					bubbleStartPos.Y.Offset + delta.Y
				)
			end
		end
	end))
end

-- ==========================================
-- 4. دوال اللاعب
-- ==========================================
local function getHumanoid(char)
	char = char or LocalPlayer.Character
	if not char then
		return nil
	end
	return char:FindFirstChildOfClass("Humanoid")
end

local function applyWalkAndJumpToChar(char)
	local hum = getHumanoid(char)
	if not hum then
		return
	end
	pcall(function()
		hum.WalkSpeed = State.WalkSpeedValue
		if hum.UseJumpPower then
			hum.JumpPower = State.JumpPowerValue
		else
			hum.JumpHeight = math.clamp(State.JumpPowerValue * 0.144, 1, 200)
		end
	end)
	refreshHomeStatusSummary()
end

local flyBodyVel = nil
local flyBodyGyro = nil
local savedPlatformStand = nil

local function stopFlyPhysics()
	if flyBodyVel then
		pcall(function() flyBodyVel:Destroy() end)
		flyBodyVel = nil
	end
	if flyBodyGyro then
		pcall(function() flyBodyGyro:Destroy() end)
		flyBodyGyro = nil
	end
	local hum = getHumanoid(LocalPlayer.Character)
	if hum and savedPlatformStand ~= nil then
		pcall(function()
			hum.PlatformStand = savedPlatformStand
		end)
	end
	savedPlatformStand = nil
end

local function startFlyPhysics()
	stopFlyPhysics()
	local char = LocalPlayer.Character
	local hum = getHumanoid(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	if hum then
		savedPlatformStand = hum.PlatformStand
		pcall(function()
			hum.PlatformStand = true
		end)
	end

	local bv = Instance.new("BodyVelocity")
	bv.Name = "TakroniFlyVel"
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	flyBodyVel = bv

	local bg = Instance.new("BodyGyro")
	bg.Name = "TakroniFlyGyro"
	bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	bg.P = 4500
	bg.D = 300
	bg.CFrame = Camera and Camera.CFrame or root.CFrame
	bg.Parent = root
	flyBodyGyro = bg
end

local function setFlyEnabled(enabled)
	State.FlyEnabled = enabled
	if enabled then
		startFlyPhysics()
	else
		stopFlyPhysics()
	end
	refreshHomeStatusSummary()
end

local function updateFly(dt)
	if State.Destroyed or not State.FlyEnabled then
		return
	end
	local char = LocalPlayer.Character
	local hum = getHumanoid(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	if not flyBodyVel or flyBodyVel.Parent ~= root or not flyBodyGyro or flyBodyGyro.Parent ~= root then
		startFlyPhysics()
	end

	if not Camera then
		Camera = workspace.CurrentCamera
	end

	local forward = 0
	local right = 0
	local vertical = 0

	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		forward = forward + 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		forward = forward - 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		right = right + 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		right = right - 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		vertical = vertical + 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C) then
		vertical = vertical - 1
	end

	local moveVec = Vector3.zero
	if Camera then
		local camCF = Camera.CFrame
		moveVec = (camCF.LookVector * forward) + (camCF.RightVector * right) + Vector3.new(0, vertical * 0.85, 0)
	elseif hum and hum.MoveDirection.Magnitude > 0.05 then
		moveVec = hum.MoveDirection + Vector3.new(0, vertical * 0.85, 0)
	end

	if moveVec.Magnitude > 0.01 then
		moveVec = moveVec.Unit * State.FlySpeedValue
	else
		moveVec = Vector3.zero
	end

	if flyBodyVel then
		flyBodyVel.Velocity = moveVec
	end
	if flyBodyGyro and Camera then
		flyBodyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + Camera.CFrame.LookVector)
	end
end

local savedCollision = {}

local function restoreCollisions()
	for part, originalState in pairs(savedCollision) do
		if part and part.Parent then
			pcall(function()
				part.CanCollide = originalState
			end)
		end
	end
	table.clear(savedCollision)
end

local function updateNoclip()
	if State.Destroyed or not State.NoclipEnabled then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			if savedCollision[desc] == nil then
				savedCollision[desc] = desc.CanCollide
			end
			desc.CanCollide = false
		end
	end
end

local function setNoclipEnabled(enabled)
	State.NoclipEnabled = enabled
	if not enabled then
		restoreCollisions()
	end
	refreshHomeStatusSummary()
end

local savedPartTrans = {}
local savedDecalTrans = {}
local savedNameDist = nil

local function applyInvisibleToChar(char, hide)
	char = char or LocalPlayer.Character
	if not char then
		return
	end

	if hide then
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
				if savedPartTrans[desc] == nil then
					savedPartTrans[desc] = desc.LocalTransparencyModifier
				end
				pcall(function()
					desc.LocalTransparencyModifier = 1
					desc.Transparency = 1
				end)
			elseif desc:IsA("Decal") or desc:IsA("Texture") then
				if savedDecalTrans[desc] == nil then
					savedDecalTrans[desc] = desc.Transparency
				end
				pcall(function()
					desc.Transparency = 1
				end)
			elseif desc:IsA("BillboardGui") then
				pcall(function()
					desc.Enabled = false
				end)
			end
		end

		local hum = getHumanoid(char)
		if hum then
			if savedNameDist == nil then
				savedNameDist = hum.NameDisplayDistance
			end
			pcall(function()
				hum.NameDisplayDistance = 0
				hum.HealthDisplayDistance = Enum.HumanoidDisplayDistanceType.None
			end)
		end
	else
		for part, orig in pairs(savedPartTrans) do
			if part and part.Parent then
				pcall(function()
					part.LocalTransparencyModifier = 0
					part.Transparency = orig
				end)
			end
		end
		table.clear(savedPartTrans)

		for dec, orig in pairs(savedDecalTrans) do
			if dec and dec.Parent then
				pcall(function()
					dec.Transparency = orig
				end)
			end
		end
		table.clear(savedDecalTrans)

		local hum = getHumanoid(char)
		if hum and savedNameDist ~= nil then
			pcall(function()
				hum.NameDisplayDistance = savedNameDist
				hum.HealthDisplayDistance = Enum.HumanoidDisplayDistanceType.Viewer
			end)
		end
		savedNameDist = nil
	end
end

local function setInvisibleEnabled(enabled)
	State.InvisibleEnabled = enabled
	applyInvisibleToChar(LocalPlayer.Character, enabled)
	refreshHomeStatusSummary()
end

-- ==========================================
-- 5. منطق القنص التلقائي وكاشف الأماكن
-- ==========================================
local function getCharacter(player)
	local char = player and player.Character
	if not char or not char.Parent then
		return nil
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return char
end

local function isSameTeam(player)
	if not player or player == LocalPlayer then
		return false
	end
	if LocalPlayer.Team ~= nil and player.Team ~= nil then
		return player.Team == LocalPlayer.Team
	end
	if LocalPlayer.TeamColor ~= nil and player.TeamColor ~= nil then
		return player.TeamColor == LocalPlayer.TeamColor
	end
	return false
end

local function isPlayerAllowedForMode(player, targetMode)
	if not player or player == LocalPlayer then
		return false
	end
	if targetMode == "all" then
		return true
	end
	return not isSameTeam(player)
end

local function getClosestVisibleEnemyHead()
	if not Camera then
		Camera = workspace.CurrentCamera
	end
	if not Camera then
		return nil
	end

	local screenCenter = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	local closestHead = nil
	local shortestScreenDist = State.AimFOV

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if LocalPlayer.Character then
		table.insert(ignoreList, LocalPlayer.Character)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if not isPlayerAllowedForMode(plr, State.AimTargetMode) and plr.Character then
			table.insert(ignoreList, plr.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignoreList

	for _, player in ipairs(Players:GetPlayers()) do
		if isPlayerAllowedForMode(player, State.AimTargetMode) then
			local char = getCharacter(player)
			local head = char and char:FindFirstChild("Head")
			if char and head and head:IsA("BasePart") then
				local viewportPos, onScreen = Camera:WorldToViewportPoint(head.Position)
				if onScreen and viewportPos.Z > 0 then
					local screenPos = Vector2.new(viewportPos.X, viewportPos.Y)
					local distFromCenter = (screenPos - screenCenter).Magnitude

					if distFromCenter < shortestScreenDist then
						local direction = head.Position - Camera.CFrame.Position
						local rayResult = workspace:Raycast(Camera.CFrame.Position, direction, rayParams)
						local isVisible = (rayResult == nil) or (rayResult.Instance:IsDescendantOf(char))

						if isVisible then
							shortestScreenDist = distFromCenter
							closestHead = head
						end
					end
				end
			end
		end
	end

	return closestHead
end

local function updateAimbot(dt)
	if State.Destroyed or not State.Aimbot then
		return
	end
	pcall(function()
		local targetHead = getClosestVisibleEnemyHead()
		if targetHead and Camera then
			local currentCF = Camera.CFrame
			local targetCF = CFrame.lookAt(currentCF.Position, targetHead.Position)
			local alpha = 1 - math.exp(-State.AimSmoothness * math.clamp(dt or 0.016, 0.001, 0.05))
			Camera.CFrame = currentCF:Lerp(targetCF, alpha)
		end
	end)
end

local espHighlights = {}
local espConnections = {}
local lastESPSync = 0

local function removePlayerHighlight(player)
	local hl = espHighlights[player]
	if hl then
		pcall(function() hl:Destroy() end)
		espHighlights[player] = nil
	end
	if player and player.Character then
		local stale = player.Character:FindFirstChild("ESP_Highlight")
		if stale then
			pcall(function() stale:Destroy() end)
		end
	end
end

local function syncPlayerHighlight(player)
	if State.Destroyed or not State.ESP or not isPlayerAllowedForMode(player, State.ESPTargetMode) then
		removePlayerHighlight(player)
		return
	end

	local char = getCharacter(player)
	if not char then
		removePlayerHighlight(player)
		return
	end

	local existing = espHighlights[player]
	if existing and existing.Parent == char and existing.Adornee == char then
		existing.FillColor = State.ESPColor
		existing.FillTransparency = State.ESPFillTransparency
		existing.OutlineColor = Color3.fromRGB(255, 255, 255)
		return
	end

	removePlayerHighlight(player)

	pcall(function()
		local highlight = Instance.new("Highlight")
		highlight.Name = "ESP_Highlight"
		highlight.Adornee = char
		highlight.FillColor = State.ESPColor
		highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
		highlight.FillTransparency = State.ESPFillTransparency
		highlight.OutlineTransparency = 0.1
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = char
		espHighlights[player] = highlight
	end)
end

local function refreshAllESP()
	if State.Destroyed or not State.ESP then
		for player in pairs(espHighlights) do
			removePlayerHighlight(player)
		end
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if isPlayerAllowedForMode(player, State.ESPTargetMode) then
			syncPlayerHighlight(player)
		else
			removePlayerHighlight(player)
		end
	end
end

local function hookPlayerForESP(player)
	if not player or player == LocalPlayer then
		return
	end

	table.insert(espConnections, player:GetPropertyChangedSignal("Team"):Connect(function()
		if State.ESP and not State.Destroyed then
			syncPlayerHighlight(player)
		end
	end))

	table.insert(espConnections, player:GetPropertyChangedSignal("TeamColor"):Connect(function()
		if State.ESP and not State.Destroyed then
			syncPlayerHighlight(player)
		end
	end))

	table.insert(espConnections, player.CharacterAdded:Connect(function(newChar)
		if not State.ESP or State.Destroyed then
			return
		end
		local hum = newChar:WaitForChild("Humanoid", 5)
		if hum then
			table.insert(espConnections, hum.Died:Connect(function()
				removePlayerHighlight(player)
			end))
		end
		task.wait(0.05)
		if State.ESP and not State.Destroyed then
			syncPlayerHighlight(player)
		end
	end))

	if player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(espConnections, hum.Died:Connect(function()
				removePlayerHighlight(player)
			end))
		end
	end
end

local function setESPEnabled(enabled)
	State.ESP = enabled

	for _, conn in ipairs(espConnections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(espConnections)

	if not enabled then
		for player in pairs(espHighlights) do
			removePlayerHighlight(player)
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			removePlayerHighlight(plr)
		end
		refreshHomeStatusSummary()
		return
	end

	table.insert(espConnections, LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
		if State.ESP and not State.Destroyed then
			refreshAllESP()
		end
	end))

	table.insert(espConnections, LocalPlayer:GetPropertyChangedSignal("TeamColor"):Connect(function()
		if State.ESP and not State.Destroyed then
			refreshAllESP()
		end
	end))

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			hookPlayerForESP(player)
			syncPlayerHighlight(player)
		end
	end

	table.insert(espConnections, Players.PlayerAdded:Connect(function(player)
		if State.ESP and not State.Destroyed and player ~= LocalPlayer then
			hookPlayerForESP(player)
			syncPlayerHighlight(player)
		end
	end))

	table.insert(espConnections, Players.PlayerRemoving:Connect(function(player)
		removePlayerHighlight(player)
	end))

	refreshHomeStatusSummary()
end

local function setESPColor(newColor)
	State.ESPColor = newColor
	if State.ESP and not State.Destroyed then
		refreshAllESP()
	end
end

-- ==========================================
-- 6. منطق الاستهداف + حفظ وإعادة الشخصية الافتراضية
-- ==========================================
local refreshTargetUI = nil
local originalAvatarSnapshot = nil

local function captureOriginalAvatarSnapshot(char)
	char = char or LocalPlayer.Character
	if not char then
		return
	end

	local snap = {
		clothingAndColors = {},
		parts = {},
		accessories = {},
		description = nil,
	}

	local hum = getHumanoid(char)
	if hum then
		pcall(function()
			snap.description = hum:GetAppliedDescription()
		end)
	end

	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Shirt")
			or item:IsA("Pants")
			or item:IsA("ShirtGraphic")
			or item:IsA("BodyColors")
			or item:IsA("CharacterMesh")
		then
			local okClone, cloned = pcall(function() return item:Clone() end)
			if okClone and cloned then
				table.insert(snap.clothingAndColors, cloned)
			end
		end
	end

	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("Accoutrement") and not desc:FindFirstAncestorOfClass("Accoutrement") then
			local okClone, cloned = pcall(function() return desc:Clone() end)
			if okClone and cloned then
				table.insert(snap.accessories, cloned)
			end
		elseif desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" and not desc:FindFirstAncestorOfClass("Accoutrement") then
			local decals = {}
			for _, c in ipairs(desc:GetChildren()) do
				if c:IsA("Decal") then
					local okD, dClone = pcall(function() return c:Clone() end)
					if okD and dClone then
						table.insert(decals, dClone)
					end
				end
			end
			snap.parts[desc.Name] = {
				Color = desc.Color,
				BrickColor = desc.BrickColor,
				Material = desc.Material,
				Transparency = desc.Transparency,
				decals = decals,
			}
		end
	end

	originalAvatarSnapshot = snap
end

if LocalPlayer.Character then
	captureOriginalAvatarSnapshot(LocalPlayer.Character)
end

trackConn(LocalPlayer.CharacterAdded:Connect(function(newChar)
	table.clear(savedCollision)
	table.clear(savedPartTrans)
	table.clear(savedDecalTrans)
	savedNameDist = nil
	stopFlyPhysics()

	task.wait(0.25)
	if State.Destroyed then
		return
	end
	captureOriginalAvatarSnapshot(newChar)
	applyWalkAndJumpToChar(newChar)
	if State.FlyEnabled then
		startFlyPhysics()
	end
	if not State.NoclipEnabled then
		restoreCollisions()
	end
	if State.InvisibleEnabled then
		applyInvisibleToChar(newChar, true)
	end
end))

local function setSpectateEnabled(enabled)
	State.SpectateEnabled = enabled
	if not Camera then
		Camera = workspace.CurrentCamera
	end
	if enabled and State.SelectedTarget and State.SelectedTarget.Character then
		local hum = State.SelectedTarget.Character:FindFirstChildOfClass("Humanoid")
		if hum and Camera then
			Camera.CameraSubject = hum
		end
	else
		State.SpectateEnabled = false
		local myHum = getHumanoid(LocalPlayer.Character)
		if myHum and Camera then
			Camera.CameraSubject = myHum
		end
	end
	if refreshTargetUI then
		refreshTargetUI()
	end
	refreshHomeStatusSummary()
end

local function teleportToTarget()
	local target = State.SelectedTarget
	local tChar = target and target.Character
	local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if tRoot and myRoot and tRoot:IsA("BasePart") and myRoot:IsA("BasePart") then
		pcall(function()
			myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3.5)
		end)
	end
end

local function findAttachmentRecursive(rootObj, attName)
	if not rootObj or not attName then
		return nil
	end
	for _, d in ipairs(rootObj:GetDescendants()) do
		if d:IsA("Attachment") and d.Name == attName and d.Parent and d.Parent:IsA("BasePart") then
			return d
		end
	end
	return nil
end

local function attachAccessoryFull(acc, myChar)
	if not acc or not acc:IsA("Accoutrement") then
		return
	end
	local handle = acc:FindFirstChild("Handle", true)
	if not handle or not handle:IsA("BasePart") then
		return
	end

	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("Motor6D") or d:IsA("RigidConstraint") then
			d:Destroy()
		end
	end

	handle.Anchored = false
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true

	local myHum = getHumanoid(myChar)
	if myHum then
		pcall(function()
			myHum:AddAccessory(acc)
		end)
	end

	if acc.Parent ~= myChar then
		acc.Parent = myChar
	end

	local accAttachment = handle:FindFirstChildOfClass("Attachment") or findAttachmentRecursive(acc, nil)
	local targetAtt = accAttachment and findAttachmentRecursive(myChar, accAttachment.Name)

	if accAttachment and targetAtt and targetAtt.Parent and targetAtt.Parent:IsA("BasePart") then
		handle.CFrame = targetAtt.WorldCFrame * accAttachment.CFrame:Inverse()
		local weld = Instance.new("Weld")
		weld.Name = "TakroniAccWeld"
		weld.Part0 = targetAtt.Parent
		weld.Part1 = handle
		weld.C0 = targetAtt.CFrame
		weld.C1 = accAttachment.CFrame
		weld.Parent = handle
	else
		local anchorPart = myChar:FindFirstChild("Head") or myChar:FindFirstChild("UpperTorso") or myChar:FindFirstChild("Torso")
		if anchorPart and anchorPart:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Name = "TakroniAccWeld"
			weld.Part0 = anchorPart
			weld.Part1 = handle
			weld.Parent = handle
		end
	end
end

local PART_NAME_MAP = {
	Head = { "Head" },
	Torso = { "Torso", "UpperTorso", "LowerTorso" },
	UpperTorso = { "UpperTorso", "Torso" },
	LowerTorso = { "LowerTorso", "Torso" },
	LeftArm = { "Left Arm", "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	["Left Arm"] = { "Left Arm", "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	LeftUpperArm = { "LeftUpperArm", "Left Arm" },
	LeftLowerArm = { "LeftLowerArm", "Left Arm" },
	LeftHand = { "LeftHand", "Left Arm" },
	RightArm = { "Right Arm", "RightUpperArm", "RightLowerArm", "RightHand" },
	["Right Arm"] = { "Right Arm", "RightUpperArm", "RightLowerArm", "RightHand" },
	RightUpperArm = { "RightUpperArm", "Right Arm" },
	RightLowerArm = { "RightLowerArm", "Right Arm" },
	RightHand = { "RightHand", "Right Arm" },
	LeftLeg = { "Left Leg", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	["Left Leg"] = { "Left Leg", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	LeftUpperLeg = { "LeftUpperLeg", "Left Leg" },
	LeftLowerLeg = { "LeftLowerLeg", "Left Leg" },
	LeftFoot = { "LeftFoot", "Left Leg" },
	RightLeg = { "Right Leg", "RightUpperLeg", "RightLowerLeg", "RightFoot" },
	["Right Leg"] = { "Right Leg", "RightUpperLeg", "RightLowerLeg", "RightFoot" },
	RightUpperLeg = { "RightUpperLeg", "Right Leg" },
	RightLowerLeg = { "RightLowerLeg", "Right Leg" },
	RightFoot = { "RightFoot", "Right Leg" },
}

local function findMatchingPartsInMyChar(myChar, srcPartName)
	local results = {}
	local direct = myChar:FindFirstChild(srcPartName)
	if direct and direct:IsA("BasePart") then
		table.insert(results, direct)
	end
	local aliases = PART_NAME_MAP[srcPartName]
	if aliases then
		for _, altName in ipairs(aliases) do
			local alt = myChar:FindFirstChild(altName)
			if alt and alt:IsA("BasePart") then
				local seen = false
				for _, existing in ipairs(results) do
					if existing == alt then
						seen = true
						break
					end
				end
				if not seen then
					table.insert(results, alt)
				end
			end
		end
	end
	return results
end

local function applyAppearanceModelToMyChar(sourceModel, targetPlayer, useDescription)
	local myChar = LocalPlayer.Character
	if not myChar or not sourceModel then
		return
	end

	pcall(function()
		local myHum = getHumanoid(myChar)
		if useDescription and myHum then
			local srcHum = sourceModel:FindFirstChildOfClass("Humanoid")
			local desc = nil
			if srcHum then
				pcall(function() desc = srcHum:GetAppliedDescription() end)
			end
			if not desc and targetPlayer then
				pcall(function() desc = Players:GetHumanoidDescriptionFromUserId(targetPlayer.UserId) end)
			end
			if desc then
				pcall(function() myHum:ApplyDescription(desc) end)
			end
		end

		for _, item in ipairs(myChar:GetChildren()) do
			if item:IsA("Shirt")
				or item:IsA("Pants")
				or item:IsA("ShirtGraphic")
				or item:IsA("Accoutrement")
				or item:IsA("BodyColors")
				or item:IsA("CharacterMesh")
			then
				item:Destroy()
			end
		end

		for _, desc in ipairs(sourceModel:GetDescendants()) do
			if desc:IsA("Shirt")
				or desc:IsA("Pants")
				or desc:IsA("ShirtGraphic")
				or desc:IsA("BodyColors")
				or desc:IsA("CharacterMesh")
			then
				local okClone, clone = pcall(function() return desc:Clone() end)
				if okClone and clone then
					clone.Parent = myChar
				end
			end
		end

		for _, srcPart in ipairs(sourceModel:GetDescendants()) do
			if srcPart:IsA("BasePart") and srcPart.Name ~= "HumanoidRootPart" and not srcPart:FindFirstAncestorOfClass("Accoutrement") then
				local matchedParts = findMatchingPartsInMyChar(myChar, srcPart.Name)
				for _, targetPart in ipairs(matchedParts) do
					targetPart.Color = srcPart.Color
					targetPart.BrickColor = srcPart.BrickColor
					targetPart.Material = srcPart.Material

					if targetPart:IsA("Part") and srcPart:IsA("Part") then
						local srcMesh = srcPart:FindFirstChildOfClass("SpecialMesh")
						local dstMesh = targetPart:FindFirstChildOfClass("SpecialMesh")
						if srcMesh then
							if not dstMesh then
								dstMesh = Instance.new("SpecialMesh")
								dstMesh.Parent = targetPart
							end
							dstMesh.MeshType = srcMesh.MeshType
							dstMesh.MeshId = srcMesh.MeshId
							dstMesh.TextureId = srcMesh.TextureId
							dstMesh.Scale = srcMesh.Scale
							dstMesh.VertexColor = srcMesh.VertexColor
						end
					end

					for _, dec in ipairs(srcPart:GetChildren()) do
						if dec:IsA("Decal") then
							for _, oldDec in ipairs(targetPart:GetChildren()) do
								if oldDec:IsA("Decal") then
									oldDec:Destroy()
								end
							end
							local okDec, cloneDec = pcall(function() return dec:Clone() end)
							if okDec and cloneDec then
								cloneDec.Parent = targetPart
							end
						end
					end
				end
			end
		end

		for _, desc in ipairs(sourceModel:GetDescendants()) do
			if desc:IsA("Accoutrement") and not desc:FindFirstAncestorOfClass("Accoutrement") then
				local okAcc, cloneAcc = pcall(function() return desc:Clone() end)
				if okAcc and cloneAcc then
					attachAccessoryFull(cloneAcc, myChar)
				end
			end
		end
	end)
end

local function copyTargetSkin()
	State.StickEnabled = false
	if refreshTargetUI then
		refreshTargetUI()
	end
	refreshHomeStatusSummary()

	local target = State.SelectedTarget
	if not target or not target.Parent then
		return
	end

	if not originalAvatarSnapshot and LocalPlayer.Character then
		captureOriginalAvatarSnapshot(LocalPlayer.Character)
	end

	if State.SkinCopySource == "original" then
		task.spawn(function()
			local ok, appearanceModel = pcall(function()
				return Players:GetCharacterAppearanceAsync(target.UserId)
			end)
			if ok and appearanceModel and not State.Destroyed then
				applyAppearanceModelToMyChar(appearanceModel, target, true)
				task.wait(0.2)
				if not State.Destroyed then
					applyAppearanceModelToMyChar(appearanceModel, target, false)
				end
				appearanceModel:Destroy()
			elseif target.Character then
				applyAppearanceModelToMyChar(target.Character, target, false)
			end
		end)
	else
		if target.Character then
			local srcChar = target.Character
			applyAppearanceModelToMyChar(srcChar, target, false)
			task.spawn(function()
				task.wait(0.2)
				if not State.Destroyed and srcChar and srcChar.Parent then
					applyAppearanceModelToMyChar(srcChar, target, false)
				end
			end)
		end
	end
end

local function restoreDefaultAvatar()
	local myChar = LocalPlayer.Character
	if not myChar then
		return
	end

	if originalAvatarSnapshot then
		pcall(function()
			local myHum = getHumanoid(myChar)
			if myHum and originalAvatarSnapshot.description then
				pcall(function()
					myHum:ApplyDescription(originalAvatarSnapshot.description)
				end)
			end

			for _, item in ipairs(myChar:GetChildren()) do
				if item:IsA("Shirt")
					or item:IsA("Pants")
					or item:IsA("ShirtGraphic")
					or item:IsA("Accoutrement")
					or item:IsA("BodyColors")
					or item:IsA("CharacterMesh")
				then
					item:Destroy()
				end
			end

			for _, item in ipairs(originalAvatarSnapshot.clothingAndColors) do
				local okC, clone = pcall(function() return item:Clone() end)
				if okC and clone then
					clone.Parent = myChar
				end
			end

			for partName, pData in pairs(originalAvatarSnapshot.parts) do
				local part = myChar:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					part.Color = pData.Color
					part.BrickColor = pData.BrickColor
					part.Material = pData.Material
					part.Transparency = pData.Transparency

					for _, oldDec in ipairs(part:GetChildren()) do
						if oldDec:IsA("Decal") then
							oldDec:Destroy()
						end
					end
					for _, dClone in ipairs(pData.decals) do
						local okD, newDec = pcall(function() return dClone:Clone() end)
						if okD and newDec then
							newDec.Parent = part
						end
					end
				end
			end

			for _, acc in ipairs(originalAvatarSnapshot.accessories) do
				local okA, cloneAcc = pcall(function() return acc:Clone() end)
				if okA and cloneAcc then
					attachAccessoryFull(cloneAcc, myChar)
				end
			end
		end)
	else
		pcall(function()
			local desc = Players:GetHumanoidDescriptionFromUserId(LocalPlayer.UserId)
			local myHum = getHumanoid(myChar)
			if desc and myHum then
				myHum:ApplyDescription(desc)
			end
		end)
	end

	if State.InvisibleEnabled then
		applyInvisibleToChar(myChar, true)
	end
end

local function updateStickFollow()
	if State.Destroyed or not State.StickEnabled then
		return
	end
	local target = State.SelectedTarget
	if not target or not target.Parent then
		State.StickEnabled = false
		if refreshTargetUI then refreshTargetUI() end
		refreshHomeStatusSummary()
		return
	end
	local tChar = target.Character
	local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if tRoot and myRoot and tRoot:IsA("BasePart") and myRoot:IsA("BasePart") then
		pcall(function()
			myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 2.2)
		end)
	end
end

local function selectTargetPlayer(plr)
	if not plr or plr == LocalPlayer then
		return
	end
	State.SelectedTarget = plr
	if State.SpectateEnabled then
		setSpectateEnabled(true)
	end
	if refreshTargetUI then
		refreshTargetUI()
	end
	refreshHomeStatusSummary()
end

local function giveTargetSelectorTool()
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	local existing = backpack:FindFirstChild("أداة التحديد") or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("أداة التحديد"))
	if existing then
		existing:Destroy()
	end

	local tool = Instance.new("Tool")
	tool.Name = "أداة التحديد"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Parent = backpack

	tool.Activated:Connect(function()
		local mouse = LocalPlayer:GetMouse()
		local hitPart = mouse and mouse.Target
		if hitPart then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and plr.Character and hitPart:IsDescendantOf(plr.Character) then
					selectTargetPlayer(plr)
					selectTab("Target")
					break
				end
			end
		end
	end)
end

trackConn(Players.PlayerRemoving:Connect(function(plr)
	if State.SelectedTarget == plr then
		State.SelectedTarget = nil
		State.StickEnabled = false
		if State.SpectateEnabled then
			setSpectateEnabled(false)
		elseif refreshTargetUI then
			refreshTargetUI()
		end
		refreshHomeStatusSummary()
	end
end))

-- ==========================================
-- 7. خانات الشريط الجانبي الزجاجية المتحركة
-- ==========================================
local function createDockServiceRow(tabKey, serviceTitle, symbolText, orderIndex)
	local SlotWrap = Instance.new("Frame")
	SlotWrap.Name = "Slot_" .. tabKey
	SlotWrap.LayoutOrder = orderIndex
	SlotWrap.Size = UDim2.new(1, 0, 0, 44)
	SlotWrap.BackgroundTransparency = 1
	SlotWrap.Visible = true
	SlotWrap.ZIndex = 22
	SlotWrap.Parent = DockList

	local Btn = Instance.new("TextButton")
	Btn.Size = UDim2.fromScale(1, 1)
	Btn.BackgroundColor3 = Theme.GlassOption
	Btn.BackgroundTransparency = 0.82
	Btn.Text = ""
	Btn.AutoButtonColor = false
	Btn.Visible = true
	Btn.ZIndex = 22
	Btn.Parent = SlotWrap

	local BtnCorner = Instance.new("UICorner")
	BtnCorner.CornerRadius = UDim.new(0, 11)
	BtnCorner.Parent = Btn

	local BtnStroke, _ = attachAnimatedBorder(Btn, 1.8, orderIndex, DOCK_GLOW_GRADIENT_SEQ)

	local SymbolBox = Instance.new("Frame")
	SymbolBox.Size = UDim2.new(0, 30, 1, 0)
	SymbolBox.Position = UDim2.fromOffset(0, 0)
	SymbolBox.BackgroundTransparency = 1
	SymbolBox.ZIndex = 23
	SymbolBox.Parent = Btn

	local SymbolLbl = Instance.new("TextLabel")
	SymbolLbl.Size = UDim2.fromScale(1, 1)
	SymbolLbl.BackgroundTransparency = 1
	SymbolLbl.Text = symbolText
	SymbolLbl.TextColor3 = Theme.TextPrimary
	SymbolLbl.TextSize = 14
	SymbolLbl.Font = Enum.Font.BuilderSans
	SymbolLbl.ZIndex = 24
	SymbolLbl.Parent = SymbolBox

	local Divider = Instance.new("Frame")
	Divider.Size = UDim2.new(0, 1, 0.62, 0)
	Divider.Position = UDim2.new(0, 30, 0.19, 0)
	Divider.BackgroundColor3 = Theme.TextPrimary
	Divider.BackgroundTransparency = 0.65
	Divider.BorderSizePixel = 0
	Divider.ZIndex = 23
	Divider.Parent = Btn

	local NameLbl = Instance.new("TextLabel")
	NameLbl.Size = UDim2.new(1, -36, 1, 0)
	NameLbl.Position = UDim2.fromOffset(34, 0)
	NameLbl.BackgroundTransparency = 1
	NameLbl.Text = serviceTitle
	NameLbl.TextColor3 = Theme.TextPrimary
	NameLbl.TextSize = 12
	NameLbl.Font = Enum.Font.BuilderSans
	NameLbl.TextXAlignment = Enum.TextXAlignment.Right
	NameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	NameLbl.ZIndex = 24
	NameLbl.Parent = Btn

	dockHighlighters[tabKey] = function(active)
		local info = TweenInfo.new(0.30, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		tween(Btn, info, {
			BackgroundColor3 = active and Theme.SelectedBlackGlass or Theme.GlassOption,
			BackgroundTransparency = active and 0.36 or 0.82,
		})
		tween(BtnStroke, info, {
			Thickness = active and 2.4 or 1.7,
			Transparency = active and 0 or 0.12,
		})
		tween(Divider, info, {
			BackgroundTransparency = active and 0.35 or 0.68,
		})
	end

	Btn.MouseButton1Click:Connect(function()
		selectTab(tabKey)
	end)
end

createDockServiceRow("Home", "الرئيسية", "✦", 1)
createDockServiceRow("Player", "اللاعب", "🏃", 2)
createDockServiceRow("CombatESP", "القنص والكشف", "⌖", 3)
createDockServiceRow("Target", "الاستهداف", "🎯", 4)

-- ==========================================
-- 8. أدوات واجهة مساعدة
-- ==========================================
local function createSectionDivider(parent, sectionTitle, orderIndex)
	local Wrap = Instance.new("Frame")
	Wrap.LayoutOrder = orderIndex or 1
	Wrap.Size = UDim2.new(1, 0, 0, 22)
	Wrap.BackgroundTransparency = 1
	Wrap.Visible = true
	Wrap.ZIndex = 26
	Wrap.Parent = parent

	local LineRight = Instance.new("Frame")
	LineRight.Size = UDim2.new(0.24, 0, 0, 1)
	LineRight.Position = UDim2.new(0.76, 0, 0.5, 0)
	LineRight.BackgroundColor3 = Theme.Stroke
	LineRight.BackgroundTransparency = 0.45
	LineRight.BorderSizePixel = 0
	LineRight.ZIndex = 26
	LineRight.Parent = Wrap

	local LineLeft = Instance.new("Frame")
	LineLeft.Size = UDim2.new(0.24, 0, 0, 1)
	LineLeft.Position = UDim2.new(0, 0, 0.5, 0)
	LineLeft.BackgroundColor3 = Theme.Stroke
	LineLeft.BackgroundTransparency = 0.45
	LineLeft.BorderSizePixel = 0
	LineLeft.ZIndex = 26
	LineLeft.Parent = Wrap

	local Lbl = Instance.new("TextLabel")
	Lbl.Size = UDim2.new(0.5, 0, 1, 0)
	Lbl.Position = UDim2.new(0.25, 0, 0, 0)
	Lbl.BackgroundTransparency = 1
	Lbl.Text = sectionTitle
	Lbl.TextColor3 = Color3.fromRGB(147, 197, 253)
	Lbl.TextSize = 12
	Lbl.Font = Enum.Font.BuilderSans
	Lbl.ZIndex = 27
	Lbl.Parent = Wrap
end

local function createChoiceRow(parent, labelText, choices, getter, setter, rowHeight, btnWidth, orderIndex)
	local h = rowHeight or 46
	local w = btnWidth or 106

	local Row = Instance.new("Frame")
	Row.LayoutOrder = orderIndex or 1
	Row.Size = UDim2.new(1, 0, 0, h)
	Row.BackgroundTransparency = 1
	Row.Visible = true
	Row.ZIndex = 27
	Row.Parent = parent

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, 0, 0, 17)
	Label.Position = UDim2.fromOffset(0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.TextColor3 = Theme.TextPrimary
	Label.TextSize = 12
	Label.Font = Enum.Font.BuilderSans
	Label.TextXAlignment = Enum.TextXAlignment.Right
	Label.ZIndex = 28
	Label.Parent = Row

	local BtnRow = Instance.new("Frame")
	BtnRow.Size = UDim2.new(1, 0, 0, 27)
	BtnRow.Position = UDim2.fromOffset(0, 19)
	BtnRow.BackgroundTransparency = 1
	BtnRow.Visible = true
	BtnRow.ZIndex = 27
	BtnRow.Parent = Row

	local Layout = Instance.new("UIListLayout")
	Layout.FillDirection = Enum.FillDirection.Horizontal
	Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	Layout.Padding = UDim.new(0, 8)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Parent = BtnRow

	local buttons = {}
	local choiceInfo = TweenInfo.new(0.30, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	local function refreshBtns()
		local current = getter()
		for _, item in ipairs(buttons) do
			local selected = (item.value == current)
			if selected then
				tween(item.btn, choiceInfo, {
					BackgroundColor3 = Theme.SelectedBlackGlass,
					BackgroundTransparency = 0.25,
					TextColor3 = Theme.TextPrimary,
				})
				tween(item.stroke, choiceInfo, {
					Color = Color3.fromRGB(255, 255, 255),
					Thickness = 2.3,
					Transparency = 0,
				})
			else
				tween(item.btn, choiceInfo, {
					BackgroundColor3 = Theme.GlassOption,
					BackgroundTransparency = 0.78,
					TextColor3 = Theme.TextMuted,
				})
				tween(item.stroke, choiceInfo, {
					Color = Theme.Stroke,
					Thickness = 1.0,
					Transparency = 0.75,
				})
			end
		end
	end

	for idx, ch in ipairs(choices) do
		local b = Instance.new("TextButton")
		b.LayoutOrder = idx
		b.Size = UDim2.fromOffset(w, 27)
		b.BackgroundColor3 = Theme.GlassOption
		b.BackgroundTransparency = 0.78
		b.Text = ch.label
		b.TextColor3 = Theme.TextPrimary
		b.TextSize = 12
		b.Font = Enum.Font.BuilderSans
		b.AutoButtonColor = false
		b.Visible = true
		b.ZIndex = 28
		b.Parent = BtnRow

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = b

		local s, _ = attachAnimatedBorder(b, 2.3, idx)

		table.insert(buttons, { btn = b, stroke = s, value = ch.value })

		b.MouseButton1Click:Connect(function()
			setter(ch.value)
			triggerPanelMotionBlur(0.30, 0.26, 14)
			refreshBtns()
		end)
	end

	refreshBtns()
	return refreshBtns
end

local function createToggleCard(parent, titleText, getter, setter, orderIndex)
	local Card = Instance.new("Frame")
	Card.LayoutOrder = orderIndex or 1
	Card.Size = UDim2.new(1, 0, 0, 46)
	Card.BackgroundColor3 = Theme.BgCard
	Card.BackgroundTransparency = 0.84
	Card.Visible = true
	Card.ZIndex = 26
	Card.Parent = parent

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 12)
	Corner.Parent = Card
	local Stroke, _ = attachAnimatedBorder(Card, 1.8, orderIndex or 1)

	local Lbl = Instance.new("TextLabel")
	Lbl.Size = UDim2.new(1, -84, 1, 0)
	Lbl.Position = UDim2.fromOffset(12, 0)
	Lbl.BackgroundTransparency = 1
	Lbl.Text = titleText
	Lbl.TextColor3 = Theme.TextPrimary
	Lbl.TextSize = 13
	Lbl.Font = Enum.Font.BuilderSans
	Lbl.TextXAlignment = Enum.TextXAlignment.Right
	Lbl.ZIndex = 27
	Lbl.Parent = Card

	local SwitchBtn = Instance.new("TextButton")
	SwitchBtn.Size = UDim2.fromOffset(52, 28)
	SwitchBtn.Position = UDim2.new(0, 12, 0.5, -14)
	SwitchBtn.BackgroundColor3 = Theme.OffBg
	SwitchBtn.Text = ""
	SwitchBtn.AutoButtonColor = false
	SwitchBtn.ZIndex = 28
	SwitchBtn.Parent = Card

	local SwitchCorner = Instance.new("UICorner")
	SwitchCorner.CornerRadius = UDim.new(1, 0)
	SwitchCorner.Parent = SwitchBtn

	local Knob = Instance.new("Frame")
	Knob.Size = UDim2.fromOffset(20, 20)
	Knob.Position = UDim2.fromOffset(4, 4)
	Knob.BackgroundColor3 = Theme.OffKnob
	Knob.ZIndex = 29
	Knob.Parent = SwitchBtn

	local KnobCorner = Instance.new("UICorner")
	KnobCorner.CornerRadius = UDim.new(1, 0)
	KnobCorner.Parent = Knob

	local function sync(active)
		local info = TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		if active then
			tween(SwitchBtn, info, { BackgroundColor3 = Theme.OnBg })
			tween(Knob, info, { Position = UDim2.fromOffset(28, 4), BackgroundColor3 = Theme.OnKnob })
			tween(Stroke, info, { Color = Theme.OnBg })
		else
			tween(SwitchBtn, info, { BackgroundColor3 = Theme.OffBg })
			tween(Knob, info, { Position = UDim2.fromOffset(4, 4), BackgroundColor3 = Theme.OffKnob })
			tween(Stroke, info, { Color = Color3.fromRGB(255, 255, 255) })
		end
	end

	SwitchBtn.MouseButton1Click:Connect(function()
		local nextVal = not getter()
		setter(nextVal)
		triggerPanelMotionBlur(0.30, 0.24, 14)
		sync(nextVal)
	end)

	sync(getter())
	return sync
end

local function createNumberApplyResetRow(parent, labelText, getter, setter, defaultValue, orderIndex)
	local Card = Instance.new("Frame")
	Card.LayoutOrder = orderIndex or 1
	Card.Size = UDim2.new(1, 0, 0, 50)
	Card.BackgroundColor3 = Theme.BgCard
	Card.BackgroundTransparency = 0.84
	Card.Visible = true
	Card.ZIndex = 26
	Card.Parent = parent

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 12)
	Corner.Parent = Card
	attachAnimatedBorder(Card, 1.7, orderIndex or 1)

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -218, 1, 0)
	Label.Position = UDim2.fromOffset(10, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.TextColor3 = Theme.TextPrimary
	Label.TextSize = 12
	Label.Font = Enum.Font.BuilderSans
	Label.TextXAlignment = Enum.TextXAlignment.Right
	Label.ZIndex = 27
	Label.Parent = Card

	local Box = Instance.new("TextBox")
	Box.Size = UDim2.fromOffset(64, 28)
	Box.Position = UDim2.new(0, 144, 0.5, -14)
	Box.BackgroundColor3 = Theme.SelectedBlackGlass
	Box.BackgroundTransparency = 0.25
	Box.Text = tostring(getter())
	Box.PlaceholderText = tostring(defaultValue)
	Box.TextColor3 = Theme.TextPrimary
	Box.PlaceholderColor3 = Theme.TextMuted
	Box.TextSize = 12
	Box.Font = Enum.Font.BuilderSans
	Box.ClearTextOnFocus = false
	Box.ZIndex = 28
	Box.Parent = Card

	local BoxCorner = Instance.new("UICorner")
	BoxCorner.CornerRadius = UDim.new(0, 8)
	BoxCorner.Parent = Box
	attachAnimatedBorder(Box, 1.4, 2)

	local ApplyBtn = Instance.new("TextButton")
	ApplyBtn.Size = UDim2.fromOffset(58, 28)
	ApplyBtn.Position = UDim2.new(0, 80, 0.5, -14)
	ApplyBtn.BackgroundColor3 = Color3.fromRGB(22, 101, 52)
	ApplyBtn.BackgroundTransparency = 0.2
	ApplyBtn.Text = "موافق"
	ApplyBtn.TextColor3 = Theme.TextPrimary
	ApplyBtn.TextSize = 12
	ApplyBtn.Font = Enum.Font.BuilderSans
	ApplyBtn.AutoButtonColor = false
	ApplyBtn.ZIndex = 28
	ApplyBtn.Parent = Card

	local ApplyCorner = Instance.new("UICorner")
	ApplyCorner.CornerRadius = UDim.new(0, 8)
	ApplyCorner.Parent = ApplyBtn
	attachAnimatedBorder(ApplyBtn, 1.4, 3)

	local ResetBtn = Instance.new("TextButton")
	ResetBtn.Size = UDim2.fromOffset(62, 28)
	ResetBtn.Position = UDim2.new(0, 12, 0.5, -14)
	ResetBtn.BackgroundColor3 = Theme.GlassOption
	ResetBtn.BackgroundTransparency = 0.78
	ResetBtn.Text = "افتراضي"
	ResetBtn.TextColor3 = Theme.TextPrimary
	ResetBtn.TextSize = 12
	ResetBtn.Font = Enum.Font.BuilderSans
	ResetBtn.AutoButtonColor = false
	ResetBtn.ZIndex = 28
	ResetBtn.Parent = Card

	local ResetCorner = Instance.new("UICorner")
	ResetCorner.CornerRadius = UDim.new(0, 8)
	ResetCorner.Parent = ResetBtn
	attachAnimatedBorder(ResetBtn, 1.4, 4)

	local function applyTypedValue()
		local num = tonumber(Box.Text)
		if num and num > 0 then
			num = math.clamp(num, 1, 500)
			setter(num)
			Box.Text = tostring(num)
			triggerPanelMotionBlur(0.25, 0.20, 10)
		else
			Box.Text = tostring(getter())
		end
	end

	ApplyBtn.MouseButton1Click:Connect(applyTypedValue)
	Box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			applyTypedValue()
		else
			Box.Text = tostring(getter())
		end
	end)

	ResetBtn.MouseButton1Click:Connect(function()
		setter(defaultValue)
		Box.Text = tostring(defaultValue)
		triggerPanelMotionBlur(0.25, 0.22, 10)
	end)
end

-- ==========================================
-- 9. بناء صفحات المحتوى
-- ==========================================

-- --- صفحة اللاعب ---
do
	local _, scroll = createCleanSubPage("Player", true)

	createSectionDivider(scroll, "سرعة الجري", 1)
	createNumberApplyResetRow(
		scroll,
		"السرعة:",
		function() return State.WalkSpeedValue end,
		function(v)
			State.WalkSpeedValue = v
			applyWalkAndJumpToChar(LocalPlayer.Character)
		end,
		DEFAULT_WALKSPEED,
		2
	)

	createSectionDivider(scroll, "قوة النط", 3)
	createNumberApplyResetRow(
		scroll,
		"حجم النط:",
		function() return State.JumpPowerValue end,
		function(v)
			State.JumpPowerValue = v
			applyWalkAndJumpToChar(LocalPlayer.Character)
		end,
		DEFAULT_JUMPPOWER,
		4
	)

	createSectionDivider(scroll, "الطيران", 5)
	createToggleCard(
		scroll,
		"تشغيل الطيران:",
		function() return State.FlyEnabled end,
		function(v) setFlyEnabled(v) end,
		6
	)
	createNumberApplyResetRow(
		scroll,
		"سرعة الطيران:",
		function() return State.FlySpeedValue end,
		function(v)
			State.FlySpeedValue = v
			refreshHomeStatusSummary()
		end,
		DEFAULT_FLYSPEED,
		7
	)

	createSectionDivider(scroll, "اختراق الجدران", 8)
	createToggleCard(
		scroll,
		"اختراق الجدران:",
		function() return State.NoclipEnabled end,
		function(v) setNoclipEnabled(v) end,
		9
	)

	createSectionDivider(scroll, "الاختفاء", 10)
	createToggleCard(
		scroll,
		"إخفاء الشخصية والاسم:",
		function() return State.InvisibleEnabled end,
		function(v) setInvisibleEnabled(v) end,
		11
	)
end

-- --- صفحة القنص والكشف ---
do
	local _, scroll = createCleanSubPage("CombatESP", true)

	createSectionDivider(scroll, "القنص التلقائي", 1)
	createToggleCard(
		scroll,
		"تفعيل القنص التلقائي:",
		function() return State.Aimbot end,
		function(v)
			State.Aimbot = v
			updateFOVCircleVisual()
			refreshHomeStatusSummary()
		end,
		2
	)

	createToggleCard(
		scroll,
		"إظهار وإخفاء الدائرة:",
		function() return State.ShowFOVCircle end,
		function(v)
			State.ShowFOVCircle = v
			updateFOVCircleVisual()
		end,
		3
	)

	createChoiceRow(scroll, "مجال القنص:", {
		{ label = "180 ضيق", value = 180 },
		{ label = "320 متوسط", value = 320 },
		{ label = "520 واسع", value = 520 },
	}, function() return State.AimFOV end, function(v)
		State.AimFOV = v
		updateFOVCircleVisual()
	end, 44, 108, 4)

	createChoiceRow(scroll, "سرعة القنص:", {
		{ label = "8 ناعم", value = 8 },
		{ label = "14 متوازن", value = 14 },
		{ label = "24 سريع", value = 24 },
	}, function() return State.AimSmoothness end, function(v) State.AimSmoothness = v end, 44, 108, 5)

	createChoiceRow(scroll, "نطاق استهداف القنص:", {
		{ label = "تجنّب فريقي", value = "avoid_team" },
		{ label = "الكل", value = "all" },
	}, function() return State.AimTargetMode end, function(v) State.AimTargetMode = v end, 44, 158, 6)

	createSectionDivider(scroll, "كاشف الأماكن", 7)
	createToggleCard(
		scroll,
		"تفعيل كاشف الأماكن:",
		function() return State.ESP end,
		function(v) setESPEnabled(v) end,
		8
	)

	local ColorLabel = Instance.new("TextLabel")
	ColorLabel.LayoutOrder = 9
	ColorLabel.Size = UDim2.new(1, 0, 0, 18)
	ColorLabel.BackgroundTransparency = 1
	ColorLabel.Text = "لون التمييز:"
	ColorLabel.TextColor3 = Theme.TextPrimary
	ColorLabel.TextSize = 12
	ColorLabel.Font = Enum.Font.BuilderSans
	ColorLabel.TextXAlignment = Enum.TextXAlignment.Right
	ColorLabel.ZIndex = 28
	ColorLabel.Parent = scroll

	local SwatchRow = Instance.new("Frame")
	SwatchRow.LayoutOrder = 10
	SwatchRow.Size = UDim2.new(1, 0, 0, 26)
	SwatchRow.BackgroundTransparency = 1
	SwatchRow.Visible = true
	SwatchRow.ZIndex = 27
	SwatchRow.Parent = scroll

	local SwatchLayout = Instance.new("UIListLayout")
	SwatchLayout.FillDirection = Enum.FillDirection.Horizontal
	SwatchLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	SwatchLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	SwatchLayout.Padding = UDim.new(0, 8)
	SwatchLayout.SortOrder = Enum.SortOrder.LayoutOrder
	SwatchLayout.Parent = SwatchRow

	local swatchButtons = {}
	local swatchInfo = TweenInfo.new(0.30, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	local function updateSwatchSelection(selectedColor)
		for _, item in ipairs(swatchButtons) do
			local isSelected = (item.color == selectedColor)
			tween(item.stroke, swatchInfo, {
				Thickness = isSelected and 2.5 or 1.3,
				Color = isSelected and Theme.TextPrimary or Color3.fromRGB(255, 255, 255),
			})
			tween(item.btn, swatchInfo, {
				Size = isSelected and UDim2.fromOffset(25, 25) or UDim2.fromOffset(23, 23),
			})
		end
	end

	for idx, entry in ipairs(ESP_COLORS) do
		local SwatchBtn = Instance.new("TextButton")
		SwatchBtn.Name = "Color_" .. tostring(idx)
		SwatchBtn.LayoutOrder = idx
		SwatchBtn.Size = UDim2.fromOffset(23, 23)
		SwatchBtn.BackgroundColor3 = entry.color
		SwatchBtn.Text = ""
		SwatchBtn.AutoButtonColor = false
		SwatchBtn.Visible = true
		SwatchBtn.ZIndex = 28
		SwatchBtn.Parent = SwatchRow

		local SwatchCorner = Instance.new("UICorner")
		SwatchCorner.CornerRadius = UDim.new(1, 0)
		SwatchCorner.Parent = SwatchBtn

		local SwatchStroke, _ = attachAnimatedBorder(SwatchBtn, 1.4, idx)
		table.insert(swatchButtons, { btn = SwatchBtn, stroke = SwatchStroke, color = entry.color })

		SwatchBtn.MouseButton1Click:Connect(function()
			updateSwatchSelection(entry.color)
			setESPColor(entry.color)
			triggerPanelMotionBlur(0.26, 0.24, 12)
		end)
	end
	updateSwatchSelection(State.ESPColor)

	createChoiceRow(scroll, "شفافية التظليل:", {
		{ label = "0.25 واضح", value = 0.25 },
		{ label = "0.45 متوسط", value = 0.45 },
		{ label = "0.70 خفيف", value = 0.70 },
	}, function() return State.ESPFillTransparency end, function(v)
		State.ESPFillTransparency = v
		if State.ESP then refreshAllESP() end
	end, 44, 108, 11)

	createChoiceRow(scroll, "نطاق استهداف الكشف:", {
		{ label = "تجنّب فريقي", value = "avoid_team" },
		{ label = "الكل", value = "all" },
	}, function() return State.ESPTargetMode end, function(v)
		State.ESPTargetMode = v
		if State.ESP then refreshAllESP() end
	end, 44, 158, 12)
end

-- --- صفحة الاستهداف ---
do
	local _, scroll = createCleanSubPage("Target", true)

	local GiveToolBtn = Instance.new("TextButton")
	GiveToolBtn.LayoutOrder = 1
	GiveToolBtn.Size = UDim2.new(1, 0, 0, 34)
	GiveToolBtn.BackgroundColor3 = Theme.SelectedBlackGlass
	GiveToolBtn.BackgroundTransparency = 0.22
	GiveToolBtn.Text = "أخذ أداة تحديد اللاعب"
	GiveToolBtn.TextColor3 = Theme.TextPrimary
	GiveToolBtn.TextSize = 13
	GiveToolBtn.Font = Enum.Font.BuilderSans
	GiveToolBtn.AutoButtonColor = false
	GiveToolBtn.ZIndex = 27
	GiveToolBtn.Parent = scroll

	local ToolCorner = Instance.new("UICorner")
	ToolCorner.CornerRadius = UDim.new(0, 10)
	ToolCorner.Parent = GiveToolBtn
	attachAnimatedBorder(GiveToolBtn, 1.6, 1)

	GiveToolBtn.MouseButton1Click:Connect(function()
		giveTargetSelectorTool()
		triggerPanelMotionBlur(0.25, 0.22, 10)
	end)

	local TargetCard = Instance.new("Frame")
	TargetCard.LayoutOrder = 2
	TargetCard.Size = UDim2.new(1, 0, 0, 92)
	TargetCard.BackgroundColor3 = Theme.BgCard
	TargetCard.BackgroundTransparency = 0.84
	TargetCard.ZIndex = 26
	TargetCard.Parent = scroll

	local TCorner = Instance.new("UICorner")
	TCorner.CornerRadius = UDim.new(0, 12)
	TCorner.Parent = TargetCard
	attachAnimatedBorder(TargetCard, 1.8, 2)

	local TAvatarFrame = Instance.new("Frame")
	TAvatarFrame.Size = UDim2.fromOffset(62, 62)
	TAvatarFrame.Position = UDim2.new(1, -74, 0.5, -31)
	TAvatarFrame.BackgroundColor3 = Theme.BgTopBar
	TAvatarFrame.BackgroundTransparency = 0.2
	TAvatarFrame.ClipsDescendants = true
	TAvatarFrame.ZIndex = 27
	TAvatarFrame.Parent = TargetCard

	local TAvatarCorner = Instance.new("UICorner")
	TAvatarCorner.CornerRadius = UDim.new(1, 0)
	TAvatarCorner.Parent = TAvatarFrame
	attachAnimatedBorder(TAvatarFrame, 1.5, 3)

	local TAvatarImg = Instance.new("ImageLabel")
	TAvatarImg.Size = UDim2.fromScale(1, 1)
	TAvatarImg.BackgroundTransparency = 1
	TAvatarImg.ScaleType = Enum.ScaleType.Crop
	TAvatarImg.ZIndex = 28
	TAvatarImg.Parent = TAvatarFrame

	local TNameLbl = Instance.new("TextLabel")
	TNameLbl.Size = UDim2.new(1, -92, 0, 20)
	TNameLbl.Position = UDim2.fromOffset(10, 10)
	TNameLbl.BackgroundTransparency = 1
	TNameLbl.Text = "لم يتم تحديد لاعب"
	TNameLbl.TextColor3 = Theme.TextPrimary
	TNameLbl.TextSize = 14
	TNameLbl.Font = Enum.Font.BuilderSans
	TNameLbl.TextXAlignment = Enum.TextXAlignment.Right
	TNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	TNameLbl.ZIndex = 28
	TNameLbl.Parent = TargetCard

	local TUserLbl = Instance.new("TextLabel")
	TUserLbl.Size = UDim2.new(1, -92, 0, 18)
	TUserLbl.Position = UDim2.fromOffset(10, 32)
	TUserLbl.BackgroundTransparency = 1
	TUserLbl.Text = "@---  |  ID: ---"
	TUserLbl.TextColor3 = Theme.TextMuted
	TUserLbl.TextSize = 12
	TUserLbl.Font = Enum.Font.BuilderSans
	TUserLbl.TextXAlignment = Enum.TextXAlignment.Right
	TUserLbl.TextTruncate = Enum.TextTruncate.AtEnd
	TUserLbl.ZIndex = 28
	TUserLbl.Parent = TargetCard

	local TAgeLbl = Instance.new("TextLabel")
	TAgeLbl.Size = UDim2.new(1, -92, 0, 18)
	TAgeLbl.Position = UDim2.fromOffset(10, 52)
	TAgeLbl.BackgroundTransparency = 1
	TAgeLbl.Text = "عمر الحساب: --- يوم"
	TAgeLbl.TextColor3 = Color3.fromRGB(134, 239, 172)
	TAgeLbl.TextSize = 12
	TAgeLbl.Font = Enum.Font.BuilderSans
	TAgeLbl.TextXAlignment = Enum.TextXAlignment.Right
	TAgeLbl.ZIndex = 28
	TAgeLbl.Parent = TargetCard

	local ActionsGrid = Instance.new("Frame")
	ActionsGrid.LayoutOrder = 3
	ActionsGrid.Size = UDim2.new(1, 0, 0, 72)
	ActionsGrid.BackgroundTransparency = 1
	ActionsGrid.ZIndex = 26
	ActionsGrid.Parent = scroll

	local function makeActionBtn(text, posScaleX, posScaleY, wOffset, hOffset, offX, offY)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.5, wOffset, 0, hOffset)
		btn.Position = UDim2.new(posScaleX, offX, posScaleY, offY)
		btn.BackgroundColor3 = Theme.BgCard
		btn.BackgroundTransparency = 0.22
		btn.Text = text
		btn.TextColor3 = Theme.TextPrimary
		btn.TextSize = 12
		btn.Font = Enum.Font.BuilderSans
		btn.AutoButtonColor = false
		btn.ZIndex = 28
		btn.Parent = ActionsGrid

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 9)
		c.Parent = btn
		local s, _ = attachAnimatedBorder(btn, 1.5, 4)
		return btn, s
	end

	-- الصف 1: مشاهدة | تنقل إليه
	local SpectateBtn, SpectateStroke = makeActionBtn("مشاهدة: إيقاف", 0.5, 0, -4, 33, 4, 0)
	local TpBtn, _ = makeActionBtn("تنقل إليه", 0, 0, -4, 33, 0, 0)
	-- الصف 2: نسخ السكن | التصاق
	local CopyBtn, _ = makeActionBtn("نسخ السكن", 0.5, 0, -4, 33, 4, 39)
	local StickBtn, StickStroke = makeActionBtn("التصاق: إيقاف", 0, 0, -4, 33, 0, 39)

	-- الفاصل السفلي: مصدر نسخ السكن + زر إرجاع السكن الافتراضي تحته مباشرة
	createSectionDivider(scroll, "مصدر نسخ السكن", 4)

	createChoiceRow(scroll, "اختر المصدر:", {
		{ label = "سكن الماب / السيرفر", value = "map" },
		{ label = "السكن الأصلي", value = "original" },
	}, function() return State.SkinCopySource end, function(v) State.SkinCopySource = v end, 44, 158, 5)

	local ResetAvatarBtn = Instance.new("TextButton")
	ResetAvatarBtn.LayoutOrder = 6
	ResetAvatarBtn.Size = UDim2.new(1, 0, 0, 34)
	ResetAvatarBtn.BackgroundColor3 = Theme.SelectedBlackGlass
	ResetAvatarBtn.BackgroundTransparency = 0.22
	ResetAvatarBtn.Text = "إرجاع السكن الافتراضي"
	ResetAvatarBtn.TextColor3 = Theme.TextPrimary
	ResetAvatarBtn.TextSize = 12
	ResetAvatarBtn.Font = Enum.Font.BuilderSans
	ResetAvatarBtn.AutoButtonColor = false
	ResetAvatarBtn.ZIndex = 28
	ResetAvatarBtn.Parent = scroll

	local ResetAvatarCorner = Instance.new("UICorner")
	ResetAvatarCorner.CornerRadius = UDim.new(0, 9)
	ResetAvatarCorner.Parent = ResetAvatarBtn
	attachAnimatedBorder(ResetAvatarBtn, 1.5, 6)

	refreshTargetUI = function()
		if State.Destroyed then
			return
		end
		local plr = State.SelectedTarget
		if plr and plr.Parent then
			TNameLbl.Text = plr.DisplayName
			TUserLbl.Text = "@" .. plr.Name .. "  |  ID: " .. tostring(plr.UserId)
			TAgeLbl.Text = "عمر الحساب: " .. tostring(plr.AccountAge or 0) .. " يوم"
			task.spawn(function()
				local ok, img = pcall(function()
					return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size150x150)
				end)
				if ok and img and State.SelectedTarget == plr and TAvatarImg and TAvatarImg.Parent then
					TAvatarImg.Image = img
				end
			end)
		else
			TNameLbl.Text = "لم يتم تحديد لاعب"
			TUserLbl.Text = "@---  |  ID: ---"
			TAgeLbl.Text = "عمر الحساب: --- يوم"
			TAvatarImg.Image = ""
		end

		SpectateBtn.Text = State.SpectateEnabled and "مشاهدة: مفعّل" or "مشاهدة: إيقاف"
		SpectateStroke.Color = State.SpectateEnabled and Theme.OnBg or Color3.fromRGB(255, 255, 255)

		StickBtn.Text = State.StickEnabled and "التصاق: مفعّل" or "التصاق: إيقاف"
		StickStroke.Color = State.StickEnabled and Theme.OnBg or Color3.fromRGB(255, 255, 255)
	end

	SpectateBtn.MouseButton1Click:Connect(function()
		if not State.SelectedTarget then
			return
		end
		setSpectateEnabled(not State.SpectateEnabled)
	end)

	TpBtn.MouseButton1Click:Connect(function()
		teleportToTarget()
	end)

	CopyBtn.MouseButton1Click:Connect(function()
		copyTargetSkin()
		triggerPanelMotionBlur(0.28, 0.22, 12)
	end)

	ResetAvatarBtn.MouseButton1Click:Connect(function()
		restoreDefaultAvatar()
		triggerPanelMotionBlur(0.28, 0.22, 12)
	end)

	StickBtn.MouseButton1Click:Connect(function()
		if not State.SelectedTarget then
			return
		end
		State.StickEnabled = not State.StickEnabled
		refreshTargetUI()
		refreshHomeStatusSummary()
	end)

	refreshTargetUI()
end

-- تفعيل الرئيسية وتحديد أول خانة
do
	for key, fn in pairs(dockHighlighters) do
		fn(key == "Home")
	end
	showPageCleanly("Home")
	updateFOVCircleVisual()
end

-- ==========================================
-- 10. إغلاق السكربت بالكامل + حلقات التحديث
-- ==========================================
local function destroyScriptCompletely()
	if State.Destroyed then
		return
	end
	State.Destroyed = true
	State.Aimbot = false
	State.ShowFOVCircle = false
	State.ESP = false
	State.FlyEnabled = false
	State.NoclipEnabled = false
	State.InvisibleEnabled = false
	State.SpectateEnabled = false
	State.StickEnabled = false

	updateFOVCircleVisual()
	stopFlyPhysics()
	setESPEnabled(false)
	restoreCollisions()
	applyInvisibleToChar(LocalPlayer.Character, false)

	local myHum = getHumanoid(LocalPlayer.Character)
	if myHum and workspace.CurrentCamera then
		pcall(function()
			workspace.CurrentCamera.CameraSubject = myHum
		end)
	end

	for _, conn in ipairs(allConnections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(allConnections)
	table.clear(animatedBorderGradients)

	if ScreenGui then
		pcall(function() ScreenGui:Destroy() end)
	end
end

CloseScriptBtn.MouseButton1Click:Connect(function()
	destroyScriptCompletely()
end)

trackConn(RunService.RenderStepped:Connect(function(dt)
	if State.Destroyed then
		return
	end
	for _, grad in ipairs(animatedBorderGradients) do
		if grad and grad.Parent then
			grad.Rotation = (grad.Rotation + (dt * 165)) % 360
		end
	end

	if State.Aimbot then
		updateAimbot(dt)
	end
	if State.FlyEnabled then
		updateFly(dt)
	end
	if State.StickEnabled then
		updateStickFollow()
	end
end))

trackConn(RunService.Stepped:Connect(function(now)
	if State.Destroyed then
		return
	end
	if State.NoclipEnabled then
		updateNoclip()
	end
	if State.InvisibleEnabled then
		applyInvisibleToChar(LocalPlayer.Character, true)
	end
	if State.ESP and (now - lastESPSync) >= 0.35 then
		lastESPSync = now
		refreshAllESP()
	end
end))
