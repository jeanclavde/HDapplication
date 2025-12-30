-- Time Rewind System
-- Rewinds entire game back to its state 15 seconds ago.(Tenet inspired)
-- link to portfolio: jean-clavde.vercel.app

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Config = {
	CycleTime = 15,          
	RewindSpeed = 1.0,       
	RecordRate = 30,          
	--rewind sound from creator store
	SoundID = "rbxassetid://6733223788", 
	Volume = 0.8,
	Pitch = 0.9,
	Purple = Color3.fromRGB(103, 23, 150),
	Cyan = Color3.fromRGB(116, 179, 255),
	DarkTint = Color3.fromRGB(56, 35, 60),
	White = Color3.fromRGB(255, 255, 255)
}
-- calcualtes max amount of frame
local MAX_FRAMES = math.ceil((Config.CycleTime + 2) * Config.RecordRate)


--Handles saving the data for parts
local Recorder = {}
Recorder.__index = Recorder

function Recorder.new(part)
	local self = setmetatable({}, Recorder)
	self.Part = part
	self.History = table.create(MAX_FRAMES)
	self.Head = 1 
	self.Max = MAX_FRAMES
	self.IsFull = false

	return self
end

-- saves the position
function Recorder:SaveFrame(cf, vel, rot)
	self.History[self.Head] = {
		CF = cf,
		Vel = vel,
		Rot = rot
	}
	self.Head = (self.Head % self.Max) + 1

	if self.Head == 1 then
		self.IsFull =  true
	end
end

-- gets a frame from the past
function Recorder:GetFrame(framesAgo)
	if framesAgo >= self.Max then return nil end

	-- math to find the right index
	local index = self.Head - 1 - framesAgo

	if index  < 1 then
		if self.IsFull then
			index = self.Max + index
		else
			-- if not enogh has been recorded
			return nil 
		end
	end
	return self.History[index]
end


-- Vfx
local Visuals = {
	CC = nil,
	Bloom = nil,
	Highlight = nil,
	Sound = nil
}

function Visuals:Setup()
	-- setup lighting effects
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "RewindCC"
	cc.Parent = Lighting
	self.CC = cc
	local bloom =  Instance.new("BloomEffect")
	bloom.Name = "RewindBloom"
	bloom.Intensity = 0
	bloom.Parent = Lighting
	self.Bloom = bloom

	local hl = Instance.new("Highlight")
	hl.Name = "RewindFX"
	hl.FillColor = Config.Purple
	hl.OutlineColor = Config.Cyan
	hl.FillTransparency = 1 
	hl.OutlineTransparency = 1
	self.Highlight = hl

	-- sound implementation
	local sfx = Instance.new("Sound")
	sfx.Name = "RewindSFX"
	sfx.SoundId = Config.SoundID
	sfx.Volume = Config.Volume
	sfx.Looped = true
	sfx.Parent  = SoundService
	self.Sound = sfx
end

function Visuals:Toggle(on)
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	--values for when rewind is ongoing
	local sat = on and 0.5 or 0
	local cont = on and 0.4 or 0
	local tint = on and Config.DarkTint or Config.White
	local bloom =  on and 1.5 or 0

	TweenService:Create(self.CC, info, {Saturation = sat, Contrast = cont, TintColor = tint}):Play()
	TweenService:Create(self.Bloom, info, {Intensity = bloom}):Play()

	--highlight activation
	if self.Highlight then
		self.Highlight.Parent = on and workspace or nil

		if on then
			self.Highlight.FillTransparency = 0.5
			self.Highlight.OutlineTransparency = 0
		else
			self.Highlight.FillTransparency = 1
			self.Highlight.OutlineTransparency = 1
		end
	end

	-- play sound
	if self.Sound then
		if on then
			self.Sound.PlaybackSpeed = Config.Pitch
			self.Sound:Play()
			TweenService:Create(self.Sound, info, {Volume = Config.Volume}):Play()
		else
			--sound fade away
			local fade = TweenService:Create(self.Sound, TweenInfo.new(0.5), {Volume = 0})
			fade:Play()
			task.delay(0.5, function()
				if not self.Sound.Playing then return end
				self.Sound:Stop()
			end)
		end
	end
end



local TimeManager = {
	Objects = {},
	State = "RECORDING",
	Timer  = 0,
	Playback = 0,
	LastTick = 0
}

function TimeManager:AddPart(part)
	if not part:IsA("BasePart") then return end


	-- neglects the baspart
	if part.Name == "Baseplate" or part.Name == "Floor" or part.Name == "Terrain" then 
		return 
	end
	-- prevent duplicates
	for _, rec in ipairs(self.Objects) do
		if rec.Part == part then return end
	end

	local newRec = Recorder.new(part)
	table.insert(self.Objects, newRec)

	part.Anchored = false
end

function TimeManager:Scan()
	print("scanning map... waiting 3s")
	task.wait(3)

	local count = 0
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and not obj:HasTag("Rewindable") then
			if obj.Name ~= "Baseplate" and obj.Name ~= "Floor" and obj.Name ~= "Terrain" then
				CollectionService:AddTag(obj, "Rewindable")
				self:AddPart(obj)
				count = count + 1
			end
		end
	end
	print(count .. " Objects are being tracked")
end

function TimeManager:StartRewind()
	if self.State == "REWINDING" then return end
	self.State = "REWINDING"
	self.Playback = 0

	Visuals:Toggle(true)
	-- freeze parts
	for _, rec in ipairs(self.Objects) do
		local p = rec.Part
		if p then
			p.Anchored = true
			p.CanCollide = false

			-- add highlight effect
			if Visuals.Highlight then
				local clone = Visuals.Highlight:Clone()
				clone.Adornee = p
				clone.Parent = p
			end
		end
	end
end

function TimeManager:StopRewind()
	if self.State == "RECORDING" then return end
	self.State = "RECORDING"
	self.Timer  = 0
	Visuals:Toggle(false)

	-- unfreezes everything
	for _, rec in ipairs(self.Objects) do
		local p = rec.Part
		if p then
			p.Anchored = false
			p.CanCollide = true

			-- keeps momentum/inertia 
			local lastFrame = rec:GetFrame(math.floor(self.Playback))
			if lastFrame then
				p.AssemblyLinearVelocity = lastFrame.Vel
				p.AssemblyAngularVelocity = lastFrame.Rot
			end
			if p:FindFirstChild("RewindFX") then
				p.RewindFX:Destroy()
			end
		end
	end
end


-- UI display
local function MakeUI()
	local sc = Instance.new("ScreenGui")
	sc.Name = "RewindUI"
	sc.ResetOnSpawn = false

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Status"
	lbl.Size = UDim2.new(0, 200, 0, 50)
	lbl.Position = UDim2.new(0.5, -100, 0.1, 0)
	lbl.BackgroundTransparency = 0.5
	lbl.BackgroundColor3 = Color3.new(0,0,0)
	lbl.TextColor3 = Color3.new(1,1,1)
	lbl.Font = Enum.Font.SourceSansBold
	lbl.TextSize = 30
	lbl.Text = "..."
	lbl.Parent = sc

	local function Give(p)
		local pg = p:WaitForChild("PlayerGui", 5)
		if pg and not pg:FindFirstChild("RewindUI") then
			sc:Clone().Parent = pg
		end
	end

	Players.PlayerAdded:Connect(Give)
	for _, p in ipairs(Players:GetPlayers()) do Give(p) end

	RunService.Heartbeat:Connect(function()
		local txt = ""
		local col = Config.White

		if TimeManager.State == "RECORDING" then
			local t = math.ceil(Config.CycleTime - TimeManager.Timer)
			txt = tostring(t)
		else
			txt = "REWIND"
			col = Config.Cyan
		end

		for _, p in ipairs(Players:GetPlayers()) do
			local pg = p:FindFirstChild("PlayerGui")
			if pg then
				local ui = pg:FindFirstChild("RewindUI")
				if ui then
					ui.Status.Text = txt
					ui.Status.TextColor3 = col
				end
			end
		end
	end)
end


function TimeManager:Update(dt)
	if self.State == "RECORDING" then
		self.Timer = self.Timer + dt

		-- check if its time to rewind
		if self.Timer >=  Config.CycleTime then
			self:StartRewind()
			return
		end

		-- captures at 30 frames per second
		if (os.clock() - self.LastTick) >= (1 / Config.RecordRate) then
			self.LastTick = os.clock()

			for _, rec in ipairs(self.Objects) do
				if rec.Part and rec.Part.Parent then
					rec:SaveFrame(
						rec.Part.CFrame,
						rec.Part.AssemblyLinearVelocity,
						rec.Part.AssemblyAngularVelocity
					)
				end
			end
		end

	elseif self.State == "REWINDING" then
		-- move playback time 
		self.Playback = self.Playback + (Config.RecordRate * dt * Config.RewindSpeed)

		local index = math.floor(self.Playback)
		local alpha = self.Playback - index -- for smoothness

		local active = 0

		for _, rec in ipairs(self.Objects) do
			local f1 = rec:GetFrame(index)
			local f2 = rec:GetFrame(index + 1)

			if f1 and f2 then
				active = active + 1
				-- Lerp smoothens out
				rec.Part.CFrame = f1.CF:Lerp(f2.CF, alpha)

			elseif f1 then
				rec.Part.CFrame = f1.CF
			end
		end

		if active == 0 then
			self:StopRewind()
		end
	end
end


-- excecuter
print("starting time system...")
Visuals:Setup()
MakeUI()
TimeManager:Scan()

workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("BasePart") then
		if obj.Name ~= "Baseplate" and obj.Name ~= "Floor" and obj.Name ~= "Terrain" then
			if not obj:HasTag("Rewindable") then
				-- puts the "Rewindable" tag on the parts in wrkspace
				CollectionService:AddTag(obj, "Rewindable")
				TimeManager:AddPart(obj)
			end
		end
	end
end)
RunService.Heartbeat:Connect(function(dt)
	TimeManager:Update(dt)
end)