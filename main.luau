--!optimize 2
--> made by @newguy

local Players: any = game:GetService("Players")
local RunService: any = game:GetService("RunService")

type DrawingWrapper = {
	_kind: string,
	_visible: boolean,
	_props: { [string]: any },
	_segments: { Instance },
	_container: Instance,
	_gui: Instance?,
	Remove: (self: any) -> ()
}

local DrawingGuiWrapper: { [string]: any } = {}
DrawingGuiWrapper.__index = DrawingGuiWrapper

local function getRootGui(): Instance
	local player = Players.LocalPlayer
	if player then
		local pg = player:FindFirstChild("PlayerGui")
		if pg then
			return pg
		end
	end
	return workspace
end

local root: Instance = getRootGui()
local screenGui: Instance = root:FindFirstChild("__DrawingWrapper_SG")
if not screenGui then
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "__DrawingWrapper_SG"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = root
end

local function toVector2(v: any): Vector2
	local t = typeof(v)
	if t == "Vector2" then
		return v
	end
	if t == "Vector3" then
		return Vector2.new(v.X, v.Y)
	end
	if t == "table" then
		if v.X and v.Y then
			return Vector2.new(v.X, v.Y)
		end
		if #v >= 2 then
			return Vector2.new(v[1], v[2])
		end
	end
	if type(v) == "number" then
		return Vector2.new(v, v)
	end
	return Vector2.new(0, 0)
end

local function vec2ToUDim2Pos(vec2: any): UDim2
	local v = toVector2(vec2)
	return UDim2.new(0, math.floor(v.X), 0, math.floor(v.Y))
end

local function vec2ToUDim2Size(vec2: any): UDim2
	local v = toVector2(vec2)
	return UDim2.new(0, math.max(0, math.floor(v.X)), 0, math.max(0, math.floor(v.Y)))
end

local function clamp01(v: any): number
	return math.max(0, math.min(1, v or 0))
end

local function newSegment(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(2, 2)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function linePoints(a: Vector2, b: Vector2, step: number?): { Vector2 }
	step = step or 2
	local dx = b.X - a.X
	local dy = b.Y - a.Y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist == 0 then
		return { a }
	end
	local n = math.max(1, math.floor(dist / step))
	local pts: { Vector2 } = {}
	for i = 0, n do
		local t = i / n
		table.insert(pts, Vector2.new(a.X + dx * t, a.Y + dy * t))
	end
	return pts
end

local function mapFont(num: any): Enum.Font
	num = tonumber(num) or 1
	local map = {
		[0] = Enum.Font.Code, [1] = Enum.Font.Code, [2] = Enum.Font.Code, [3] = Enum.Font.Code,
		[4] = Enum.Font.Code, [5] = Enum.Font.Code, [6] = Enum.Font.Code, [7] = Enum.Font.Code
	}
	return map[num] or Enum.Font.Code
end

local function createDrawing(kind: string): DrawingWrapper
	local kindLower = tostring(kind):lower()
	local wrapper: DrawingWrapper = {}
	wrapper._kind = kind
	wrapper._visible = true
	wrapper._props = {}
	wrapper._segments = {}

	local container = Instance.new("Frame")
	container.Name = "__drawing_obj"
	container.AnchorPoint = Vector2.new(0, 0)
	container.BackgroundTransparency = 1
	container.Size = UDim2.fromOffset(0, 0)
	container.Parent = screenGui
	wrapper._container = container

	local guiElem: Instance? = nil

	if kindLower == "square" then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(100, 100)
		f.Position = UDim2.fromOffset(0, 0)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 0
		f.Parent = container
		guiElem = f

	elseif kindLower == "text" then
		local tl = Instance.new("TextLabel")
		tl.Size = UDim2.fromOffset(100, 20)
		tl.Position = UDim2.fromOffset(0, 0)
		tl.BackgroundTransparency = 1
		tl.Text = ""
		tl.TextColor3 = Color3.new(1, 1, 1)
		tl.TextStrokeTransparency = 1
		tl.TextWrapped = false
		tl.TextScaled = false
		tl.TextSize = 13
		tl.Font = Enum.Font.SourceSans
		tl.Parent = container
		guiElem = tl

	elseif kindLower == "image" then
		local im = Instance.new("ImageLabel")
		im.Size = UDim2.fromOffset(24, 24)
		im.Position = UDim2.fromOffset(0, 0)
		im.BackgroundTransparency = 1
		im.Image = ""
		im.Parent = container
		guiElem = im

	elseif kindLower == "circle" then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(100, 100)
		f.Position = UDim2.fromOffset(0, 0)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 0, 0)
		f.BackgroundTransparency = 0
		local uc = Instance.new("UICorner", f)
		uc.CornerRadius = UDim.new(1, 0)
		f.Parent = container
		guiElem = f

	elseif kindLower == "line" then
		guiElem = nil

	elseif kindLower == "triangle" or kindLower == "quad" then
		guiElem = nil

	else
		error("DrawingGuiWrapper: unknown type '" .. tostring(kind) .. "'", 2)
	end

	wrapper._gui = guiElem

	local function applyVisible(v: any)
		wrapper._visible = not not v
		if wrapper._gui then
			pcall(function()
				wrapper._gui.Visible = wrapper._visible
			end)
		end
		if not wrapper._visible then
			for _, seg in ipairs(wrapper._segments) do
				if seg and seg.Parent then
					seg.Visible = false
				end
			end
		else
			for _, seg in ipairs(wrapper._segments) do
				if seg and seg.Parent then
					seg.Visible = true
				end
			end
		end
	end

	local function clearSegments()
		for _, s in ipairs(wrapper._segments) do
			if s then
				pcall(function()
					s:Destroy()
				end)
			end
		end
		wrapper._segments = {}
	end

	local function updateSquareProp(prop: string, value: any)
		if prop == "Size" and wrapper._gui then
			wrapper._gui.Size = vec2ToUDim2Size(value)
		elseif prop == "Position" and wrapper._gui then
			wrapper._gui.Position = vec2ToUDim2Pos(value)
		elseif prop == "Color" and wrapper._gui then
			wrapper._gui.BackgroundColor3 = value
		elseif prop == "Transparency" and wrapper._gui then
			wrapper._gui.BackgroundTransparency = clamp01(value)
		elseif prop == "Filled" then
			if wrapper._gui then
				if value then
					local s = wrapper._gui:FindFirstChildOfClass("UIStroke")
					if s then
						s:Destroy()
					end
				else
					local s = wrapper._gui:FindFirstChildOfClass("UIStroke")
					if not s then
						s = Instance.new("UIStroke")
						s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						s.Parent = wrapper._gui
					end
					s.Thickness = wrapper._props.Thickness or 1
					s.Transparency = clamp01(wrapper._props.Transparency or 0)
					s.Color = wrapper._props.Color or Color3.new(1, 1, 1)
				end
			end
		end
	end

	local function updateTextProp(prop: string, value: any)
		if not wrapper._gui then
			return
		end
		if prop == "Text" then
			wrapper._gui.Text = tostring(value)
		end
		if prop == "Position" then
			wrapper._gui.Position = vec2ToUDim2Pos(value)
		end
		if prop == "Size" then
			wrapper._gui.Size = vec2ToUDim2Size(value)
		end
		if prop == "Color" then
			wrapper._gui.TextColor3 = value
		end
		if prop == "Transparency" then
			wrapper._gui.TextTransparency = clamp01(value)
		end
		if prop == "TextSize" then
			wrapper._gui.TextSize = tonumber(value) or wrapper._gui.TextSize
		end
		if prop == "Font" then
			wrapper._gui.Font = mapFont(value)
		end
		if prop == "Center" then
			if value then
				wrapper._gui.TextXAlignment = Enum.TextXAlignment.Center
				wrapper._gui.TextYAlignment = Enum.TextYAlignment.Center
			else
				wrapper._gui.TextXAlignment = Enum.TextXAlignment.Left
				wrapper._gui.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
		if prop == "Outline" then
			wrapper._gui.TextStrokeTransparency = value and 0 or 1
		end
	end

	local function updateImageProp(prop: string, value: any)
		if not wrapper._gui then
			return
		end
		if prop == "Image" then
			wrapper._gui.Image = tostring(value)
		end
		if prop == "Data" then
			wrapper._gui.Image = tostring(value)
		end
		if prop == "Size" then
			wrapper._gui.Size = vec2ToUDim2Size(value)
		end
		if prop == "Position" then
			wrapper._gui.Position = vec2ToUDim2Pos(value)
		end
		if prop == "Transparency" then
			wrapper._gui.ImageTransparency = clamp01(value)
		end
	end

	local function updateCircleProp(prop: string, value: any)
		if not wrapper._gui then
			return
		end
		if prop == "Radius" then
			local r = tonumber(value) or 0
			wrapper._gui.Size = UDim2.fromOffset(r * 2, r * 2)
			if wrapper._props.Position then
				local pos = wrapper._props.Position
				wrapper._gui.Position = UDim2.fromOffset(math.floor(pos.X - r), math.floor(pos.Y - r))
			end
		elseif prop == "Position" then
			local r = tonumber(wrapper._props.Radius) or (wrapper._gui.Size.X.Offset / 2)
			wrapper._gui.Position = UDim2.fromOffset(math.floor(value.X - r), math.floor(value.Y - r))
		elseif prop == "Color" then
			wrapper._gui.BackgroundColor3 = value
		end
		if prop == "Transparency" then
			wrapper._gui.BackgroundTransparency = clamp01(value)
		end
	end

	local function updateLineSegments(from: Vector2?, to: Vector2?, thickness: number?, color: Color3?, transparency: number?)
		clearSegments()
		if not (from and to) then
			return
		end
		local pts = linePoints(from, to, math.max(2, (thickness or 1)))
		for i, p in ipairs(pts) do
			local s = newSegment(container)
			s.Size = UDim2.fromOffset(math.max(1, thickness or 1), math.max(1, thickness or 1))
			s.Position = UDim2.fromOffset(math.floor(p.X), math.floor(p.Y))
			s.AnchorPoint = Vector2.new(0.5, 0.5)
			s.BackgroundColor3 = color or Color3.new(1, 1, 1)
			s.BorderSizePixel = 0
			s.Visible = wrapper._visible
			s.BackgroundTransparency = clamp01(transparency or 0)
			table.insert(wrapper._segments, s)
		end
	end

	local function updatePolyOutline(points: { Vector2 }?, thickness: number?, color: Color3?, transparency: number?)
		clearSegments()
		if not points or #points < 2 then
			return
		end
		for i = 1, #points do
			local a = points[i]
			local b = points[i % #points + 1]
			local pts = linePoints(a, b, math.max(2, (thickness or 1)))
			for _, p in ipairs(pts) do
				local s = newSegment(container)
				s.Size = UDim2.fromOffset(math.max(1, thickness or 1), math.max(1, thickness or 1))
				s.Position = UDim2.fromOffset(math.floor(p.X), math.floor(p.Y))
				s.AnchorPoint = Vector2.new(0.5, 0.5)
				s.BackgroundColor3 = color or Color3.new(1, 1, 1)
				s.BorderSizePixel = 0
				s.Visible = wrapper._visible
				s.BackgroundTransparency = clamp01(transparency or 0)
				table.insert(wrapper._segments, s)
			end
		end
	end

	local function applyProp(k: string, v: any)
		wrapper._props[k] = v
		if k == "Visible" then
			applyVisible(v)
			return
		end
		if wrapper._kind == "Square" then
			updateSquareProp(k, v)
		end
		if wrapper._kind == "Text" then
			updateTextProp(k, v)
		end
		if wrapper._kind == "Image" then
			updateImageProp(k, v)
		end
		if wrapper._kind == "Circle" then
			updateCircleProp(k, v)
		end
		if wrapper._gui then
			if k == "ZIndex" then
				if wrapper._gui then
					wrapper._gui.ZIndex = v
				end
			end
			if k == "Color" and wrapper._gui and wrapper._kind ~= "Circle" and wrapper._kind ~= "Square" and wrapper._kind ~= "Text" then
			end
		end
		if wrapper._kind == "Line" then
			local from = wrapper._props.From
			local to = wrapper._props.To
			local thickness = wrapper._props.Thickness or 1
			local color = wrapper._props.Color or Color3.new(1, 1, 1)
			local transparency = wrapper._props.Transparency or 0
			updateLineSegments(from, to, thickness, color, transparency)
		end
		if wrapper._kind == "Triangle" or wrapper._kind == "Quad" then
			local pts = wrapper._props.Points
			local thickness = wrapper._props.Thickness or 1
			local color = wrapper._props.Color or Color3.new(1, 1, 1)
			local transparency = wrapper._props.Transparency or 0
			if pts and #pts >= (wrapper._kind == "Triangle" and 3 or 4) then
				updatePolyOutline(pts, thickness, color, transparency)
			end
		end
	end

	function wrapper:Remove()
		clearSegments()
		if wrapper._gui then
			pcall(function()
				wrapper._gui:Destroy()
			end)
		end
		pcall(function()
			container:Destroy()
		end)
	end

	local mt: { [string]: any } = {}
	local TextService: any = game:GetService("TextService")

	local function getUnderlyingGui(maybeWrapper: any): Instance?
		if typeof(maybeWrapper) == "Instance" then
			return maybeWrapper
		end
		if type(maybeWrapper) == "table" then
			local realGui = rawget(maybeWrapper, "_gui")
			if typeof(realGui) == "Instance" then
				return realGui
			end
			local container = rawget(maybeWrapper, "_container")
			if typeof(container) == "Instance" then
				return container
			end
		end
		return nil
	end

	local function guiAbsolutePosSize(gui: any): (Vector2, Vector2)
		local realGui = getUnderlyingGui(gui)
		if not realGui then
			return Vector2.new(0, 0), Vector2.new(0, 0)
		end
		local ok1, apos = pcall(function() return realGui.AbsolutePosition end)
		local ok2, asz = pcall(function() return realGui.AbsoluteSize end)
		if ok1 and ok2 and apos and asz then
			return Vector2.new(apos.X or 0, apos.Y or 0), Vector2.new(asz.X or 0, asz.Y or 0)
		end
		local posX = 0
		local posY = 0
		local sizeX = 0
		local sizeY = 0
		local ok3, pos = pcall(function() return realGui.Position end)
		local ok4, size = pcall(function() return realGui.Size end)
		if ok3 and typeof(pos) == "UDim2" then
			posX = pos.X.Offset or 0
			posY = pos.Y.Offset or 0
		end
		if ok4 and typeof(size) == "UDim2" then
			sizeX = size.X.Offset or 0
			sizeY = size.Y.Offset or 0
		end
		return Vector2.new(posX, posY), Vector2.new(sizeX, sizeY)
	end

	local function computeTextBoundsForGui(gui: any): Vector2
		local realGui = getUnderlyingGui(gui)
		if not realGui then
			return Vector2.new(0, 0)
		end
		local okText, textVal = pcall(function() return realGui.Text end)
		local okSize, sizeVal = pcall(function() return realGui.TextSize end)
		local okFont, fontVal = pcall(function() return realGui.Font end)
		local text = tostring((okText and textVal) or "")
		local sizeNumber = tonumber((okSize and sizeVal) or 13)
		local fontEnum = (okFont and fontVal) or mapFont((theme and theme.font) or 2)
		if text == "" then
			return Vector2.new(0, 0)
		end
		local ok, res = pcall(function()
			return TextService:GetTextSize(text, sizeNumber, fontEnum, Vector2.new(2000, 2000))
		end)
		if ok and res then
			return Vector2.new(math.ceil(res.X), math.ceil(res.Y))
		end
		return Vector2.new(0, 0)
	end

	mt.__index = function(_, key: string)
		if key == "Remove" then
			return function()
				wrapper:Remove()
			end
		end
		local props = rawget(wrapper, "_props") or {}
		if props[key] ~= nil then
			return props[key]
		end
		local gui = rawget(wrapper, "_gui")
		if gui then
			if key == "Position" then
				local apos, _ = guiAbsolutePosSize(gui)
				return apos
			end
			if key == "Size" then
				local _, asz = guiAbsolutePosSize(gui)
				return asz
			end
			if key == "AbsolutePosition" then
				local apos, _ = guiAbsolutePosSize(gui)
				return apos
			end
			if key == "AbsoluteSize" then
				local _, asz = guiAbsolutePosSize(gui)
				return asz
			end
			if key == "Visible" then
				local ok, v = pcall(function() return gui.Visible end)
				if ok then
					return v
				end
			end
			if key == "ZIndex" then
				local ok, v = pcall(function() return gui.ZIndex end)
				if ok then
					return v
				end
			end
			if wrapper._kind == "Text" then
				if key == "Text" then
					local ok, v = pcall(function() return gui.Text end)
					if ok then
						return v
					end
				end
				if key == "TextSize" then
					local ok, v = pcall(function() return gui.TextSize end)
					if ok then
						return v
					end
				end
				if key == "Font" then
					local ok, v = pcall(function() return gui.Font end)
					if ok then
						return v
					end
				end
				if key == "TextBounds" then
					local tb = props.TextBounds
					if tb then
						return tb
					end
					tb = computeTextBoundsForGui(gui)
					props.TextBounds = tb
					rawset(wrapper, "_props", props)
					return tb
				end
			end
			if key == "Color" then
				if wrapper._kind == "Square" or wrapper._kind == "Circle" then
					local ok, v = pcall(function() return gui.BackgroundColor3 end)
					if ok then
						return v
					end
				elseif wrapper._kind == "Text" then
					local ok, v = pcall(function() return gui.TextColor3 end)
					if ok then
						return v
					end
				elseif wrapper._kind == "Image" then
					local ok, v = pcall(function() return gui.ImageColor3 end)
					if ok and v then
						return v
					end
					return Color3.new(1, 1, 1)
				end
			end
			local ok, val = pcall(function() return gui[key] end)
			if ok then
				return val
			end
		end
		return props[key]
	end

	mt.__newindex = function(_, key: string, value: any)
		applyProp(key, value)
	end

	setmetatable(wrapper, mt)

	wrapper.Visible = true
	if wrapper._gui then
		wrapper._gui.Visible = true
	end

	return wrapper
end

local API: { [string]: any } = {}
API.new = function(kind: string)
	return createDrawing(kind)
end

return API
