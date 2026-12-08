--!strict
--[[
	MistController — StarterPlayer/StarterPlayerScripts/MistController (LocalScript)

	Controla o corpo de Bruma do jogador local (o cliente é o dono da física):
	  • Movimento fluido: LinearVelocity no plano XZ (aceleração limitada pela
	    massa, embalo preservado no ar) + VectorForce para as forças contínuas.
	  • Salto com coyote time e buffer; no estado Disperso, Espaço dá um
	    impulso de bruma.
	  • Estados: segurar LeftShift = Disperso (leve, gravidade reduzida, teto de
	    20 studs medido por Raycast); segurar Q = Condensado (denso e menor);
	    nada = Sólido.
	  • Teclas 1–4: troca de bruma (previsão local + RemoteEvent para o servidor).
	  • Água Marinha: propulsão 3D dentro da água do Terrain.
	  • Câmera em 3ª pessoa com mola, colisão e FOV dinâmico.
	  • Esferas orbitais animadas (alvos dos AlignPosition).
	Controle: teclado + mouse e gamepad. LeftControl libera/prende o cursor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig")
ReplicatedStorage.Modules:WaitForChild("MistVisuals")
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local MistVisuals = require(ReplicatedStorage.Modules.MistVisuals)

type MistTypeId = GameConfig.MistTypeId
type MistState = GameConfig.MistState
type BodyParts = MistVisuals.BodyParts

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera :: Camera
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SwitchMistType = Remotes:WaitForChild("SwitchMistType") :: RemoteEvent
local MistStateChanged = Remotes:WaitForChild("MistStateChanged") :: RemoteEvent

local ATTR = GameConfig.Attributes
local MOVE = GameConfig.Movement
local HEIGHT = GameConfig.Height
local WATER = GameConfig.Water
local CAM = GameConfig.Camera

-- ---------------------------------------------------------------------------
-- Controles padrão do Roblox desligados (o corpo não tem Humanoid)
-- ---------------------------------------------------------------------------
task.spawn(function()
	local ok, err = pcall(function()
		local playerScripts = player:WaitForChild("PlayerScripts")
		local playerModule = require(playerScripts:WaitForChild("PlayerModule") :: ModuleScript) :: any
		playerModule:GetControls():Disable()
	end)
	if not ok then
		warn("[MistController] não foi possível desligar os controles padrão:", err)
	end
end)

-- ---------------------------------------------------------------------------
-- HUD mínimo (bruma + estado) para testes
-- ---------------------------------------------------------------------------
local hud = Instance.new("ScreenGui")
hud.Name = "MistHud"
hud.ResetOnSpawn = false
hud.IgnoreGuiInset = true
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 1)
label.Position = UDim2.new(0.5, 0, 1, -24)
label.Size = UDim2.fromOffset(420, 30)
label.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
label.BackgroundTransparency = 0.35
label.TextColor3 = Color3.fromRGB(225, 235, 255)
label.Font = Enum.Font.GothamMedium
label.TextSize = 15
label.Parent = hud
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = label
hud.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Entrada
-- ---------------------------------------------------------------------------
local jumpPressedAt = -math.huge
local mouseFree = false
local gamepadMove = Vector2.zero
local gamepadLook = Vector2.zero
local camYaw, camPitch = 0, -0.25

local KEY_TO_MIST: { [Enum.KeyCode]: MistTypeId } = {}
for _, id in GameConfig.MistOrder do
	KEY_TO_MIST[GameConfig.MistTypes[id].Key] = id
end
local DPAD_TO_MIST: { [Enum.KeyCode]: MistTypeId } = {
	[Enum.KeyCode.DPadUp] = "Bruma",
	[Enum.KeyCode.DPadRight] = "Territa",
	[Enum.KeyCode.DPadDown] = "AguaMarinha",
	[Enum.KeyCode.DPadLeft] = "Volcanita",
}

local function typing(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil
end

local function keyDown(k: Enum.KeyCode): boolean
	return not typing() and UserInputService:IsKeyDown(k)
end

local function gamepadDown(k: Enum.KeyCode): boolean
	return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, k)
end

-- ---------------------------------------------------------------------------
-- Contexto do corpo atual
-- ---------------------------------------------------------------------------
type Context = {
	Model: Model,
	Parts: BodyParts,
	MistType: MistTypeId, -- previsto localmente
	State: MistState,
	LastGrounded: number,
	LastBurst: number,
	Grounded: boolean,
	Altitude: number,
	InWater: boolean,
	WaterSampleT: number,
	Focus: Vector3,
	FocusVel: Vector3,
	CamDist: number,
	Facing: number,
	OrbitPhase: { number },
	Connections: { RBXScriptConnection },
}

local ctx: Context? = nil

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
local altitudeParams = RaycastParams.new()
altitudeParams.FilterType = Enum.RaycastFilterType.Exclude
altitudeParams.IgnoreWater = false -- a superfície da água conta como "chão" para o teto
local camParams = RaycastParams.new()
camParams.FilterType = Enum.RaycastFilterType.Exclude
camParams.IgnoreWater = true
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude

local function setFilters(model: Model)
	groundParams.FilterDescendantsInstances = { model }
	altitudeParams.FilterDescendantsInstances = { model }
	camParams.FilterDescendantsInstances = { model }
	overlapParams.FilterDescendantsInstances = { model }
end

local function updateHud()
	local c = ctx
	if not c then
		label.Text = ""
		return
	end
	local M = GameConfig.MistTypes[c.MistType]
	local S = GameConfig.States[c.State]
	label.Text = `{M.DisplayName} · {S.DisplayName} · {math.floor(c.Parts.Core.AssemblyMass + 0.5)} u. de massa`
	label.TextColor3 = M.GlowColor:Lerp(Color3.new(1, 1, 1), 0.5)
end

-- ---------------------------------------------------------------------------
-- Troca de bruma (previsão local + pedido ao servidor)
-- ---------------------------------------------------------------------------
local function requestMist(id: MistTypeId)
	local c = ctx
	if not c or c.MistType == id then
		return
	end
	c.MistType = id
	MistVisuals.apply(c.Model, id, c.State, true)
	SwitchMistType:FireServer(id)
	updateHud()
end

local function cycleMist(dir: number)
	local c = ctx
	if not c then
		return
	end
	local order = GameConfig.MistOrder
	local idx = table.find(order, c.MistType) or 1
	requestMist(order[((idx - 1 + dir) % #order) + 1])
end

-- ---------------------------------------------------------------------------
-- Estados (Sólido / Disperso / Condensado)
-- ---------------------------------------------------------------------------
-- há espaço para o núcleo com este diâmetro (subindo o necessário)?
local function canFit(core: Part, newDiameter: number): boolean
	local lift = math.max(0, (newDiameter - core.Size.X) / 2)
	local center = core.Position + Vector3.new(0, lift, 0)
	local hits = Workspace:GetPartBoundsInRadius(center, newDiameter / 2 * 0.92, overlapParams)
	for _, p in hits do
		if p.CanCollide then
			return false
		end
	end
	return true
end

local function setState(state: MistState)
	local c = ctx
	if not c or c.State == state then
		return
	end
	local newD = GameConfig.States[state].Diameter
	if newD > c.Parts.Core.Size.X and not canFit(c.Parts.Core, newD) then
		return -- sem espaço para expandir: mantém o estado atual
	end
	c.State = state
	MistVisuals.apply(c.Model, c.MistType, state, true)
	MistStateChanged:FireServer(state)
	updateHud()
end

local function desiredState(): MistState
	if keyDown(Enum.KeyCode.LeftShift) or gamepadDown(Enum.KeyCode.ButtonL2) then
		return "Dispersed"
	elseif keyDown(Enum.KeyCode.Q) or gamepadDown(Enum.KeyCode.ButtonB) then
		return "Condensed"
	end
	return "Solid"
end

-- ---------------------------------------------------------------------------
-- Física por passo (antes da simulação)
-- ---------------------------------------------------------------------------
local function moveInput(): Vector3
	local x, z = 0, 0
	if keyDown(Enum.KeyCode.W) then z -= 1 end
	if keyDown(Enum.KeyCode.S) then z += 1 end
	if keyDown(Enum.KeyCode.A) then x -= 1 end
	if keyDown(Enum.KeyCode.D) then x += 1 end
	if gamepadMove.Magnitude > 0.15 then
		x += gamepadMove.X
		z -= gamepadMove.Y
	end
	local v = Vector3.new(x, 0, z)
	if v.Magnitude > 1 then
		v = v.Unit
	end
	-- relativo à câmera (yaw)
	return CFrame.Angles(0, camYaw, 0):VectorToWorldSpace(v)
end

local function sampleWater(c: Context, now: number)
	if now - c.WaterSampleT < WATER.SampleInterval then
		return
	end
	c.WaterSampleT = now
	local p = c.Parts.Core.Position
	local region = Region3.new(p - Vector3.new(2, 2, 2), p + Vector3.new(2, 2, 2)):ExpandToGrid(4)
	local ok, materials, occupancy = pcall(function()
		return Workspace.Terrain:ReadVoxels(region, 4)
	end)
	c.InWater = false
	if not ok then
		return
	end
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancy[x][y][z] > 0.5 then
					c.InWater = true
					return
				end
			end
		end
	end
end

local function physicsStep(_dt: number)
	local c = ctx
	if not c or not c.Parts.Core.Parent then
		return
	end
	local P = c.Parts
	local core = P.Core
	local now = os.clock()

	-- estado pedido pelas teclas
	setState(desiredState())
	local S = GameConfig.States[c.State]
	local M = GameConfig.MistTypes[c.MistType]
	local mass = core.AssemblyMass
	local g = Workspace.Gravity
	local vel = core.AssemblyLinearVelocity
	local radius = core.Size.X / 2

	-- chão e altitude (Raycast para baixo)
	local downHit = Workspace:Raycast(core.Position, Vector3.new(0, -(radius + MOVE.GroundProbe), 0), groundParams)
	c.Grounded = downHit ~= nil and downHit.Normal.Y > 0.55
	if c.Grounded then
		c.LastGrounded = now
	end
	local altHit = Workspace:Raycast(core.Position, Vector3.new(0, -HEIGHT.ProbeLength, 0), altitudeParams)
	c.Altitude = if altHit then altHit.Distance - radius else math.huge
	sampleWater(c, now)

	-- movimento no plano (aceleração limitada pela massa = sensação de peso)
	local wish = moveInput()
	local baseSpeed = if c.State == "Dispersed" then MOVE.GlideSpeed else MOVE.WalkSpeed
	local speed = baseSpeed * S.SpeedMul * M.SpeedMul
	local planar = Vector2.new(vel.X, vel.Z)
	local lv = P.MoveVelocity
	if wish.Magnitude > 0.01 then
		local w2 = Vector2.new(wish.X, wish.Z)
		-- no ar, não freia quem já está mais rápido na direção desejada (embalo)
		local along = planar:Dot(w2.Unit)
		local target = if c.Grounded then speed else math.max(speed, along)
		lv.PlaneVelocity = w2 * target
		lv.MaxForce = mass * (if c.Grounded then MOVE.GroundAccel else MOVE.AirAccel * S.AirControlMul)
		c.Facing = math.atan2(-wish.X, -wish.Z)
	else
		lv.PlaneVelocity = Vector2.zero
		lv.MaxForce = mass * (if c.Grounded then MOVE.GroundAccel else MOVE.AirBrake)
	end

	-- salto (coyote + buffer) ou impulso de bruma no Disperso
	if now - jumpPressedAt < MOVE.JumpBuffer then
		if c.State ~= "Dispersed" and now - c.LastGrounded < MOVE.CoyoteTime and not c.InWater then
			core.AssemblyLinearVelocity = Vector3.new(vel.X, MOVE.JumpVelocity * M.JumpMul, vel.Z)
			jumpPressedAt = -math.huge
			c.LastGrounded = -math.huge
		elseif c.State == "Dispersed" and now - c.LastBurst > MOVE.DispersedBurstCooldown then
			core.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 0) + MOVE.DispersedBurstVelocity, vel.Z)
			jumpPressedAt = -math.huge
			c.LastBurst = now
		end
	end

	-- forças contínuas
	local gScale = S.GravityScale * M.GravityMul
	local force = Vector3.new(0, mass * g * (1 - gScale), 0) -- cancela parte da gravidade

	-- teto de altura do Disperso: mola suave + amortecimento ao subir
	if c.State == "Dispersed" then
		local ceiling = HEIGHT.MaxDispersedHeight * M.MaxHeightMul
		local over = c.Altitude - ceiling
		if over > 0 then
			force -= Vector3.new(0, mass * g * HEIGHT.CeilingStiffness * over, 0)
			if vel.Y > 0 then
				force -= Vector3.new(0, mass * vel.Y * HEIGHT.CeilingDamping, 0)
			end
		end
	end

	-- água: arrasto para todos; propulsão 3D para a Água Marinha
	if c.InWater then
		force -= vel * mass * M.WaterDrag
		if M.WaterThrust > 0 then
			local look = camera.CFrame.LookVector
			local thrust = Vector3.zero
			if wish.Magnitude > 0.01 then
				-- segue a câmera (inclui subir/descer olhando)
				local fwd = (keyDown(Enum.KeyCode.W) or gamepadMove.Y > 0.15) and look or wish
				thrust += fwd.Unit
			end
			if keyDown(Enum.KeyCode.Space) or gamepadDown(Enum.KeyCode.ButtonA) then
				thrust += Vector3.yAxis * WATER.SwimVertical
			end
			if thrust.Magnitude > 0 and vel.Magnitude < WATER.SwimMaxSpeed then
				force += thrust.Unit * mass * WATER.SwimAccel * M.WaterThrust
			end
			force += Vector3.new(0, mass * g * gScale * 0.9, 0) -- quase neutra: flutua no lugar
			lv.MaxForce = mass * MOVE.GroundAccel -- controle total nadando
		end
	end
	P.MistForce.Force = force

	-- orientação: vira suavemente para a direção do movimento (sem rolar)
	P.Align.CFrame = CFrame.Angles(0, c.Facing, 0)
end

-- ---------------------------------------------------------------------------
-- Visual por quadro: órbitas orgânicas e câmera
-- ---------------------------------------------------------------------------
local function animateOrbits(c: Context, t: number)
	local S = GameConfig.States[c.State]
	for i, att in c.Parts.OrbitAttachments do
		local ph = c.OrbitPhase[i]
		local a = t * S.OrbitSpeed * (0.8 + 0.08 * i) + ph
		local tilt = 0.6 + 0.5 * math.sin(ph * 2.3)
		local r = S.OrbitRadius * (1 + 0.15 * math.sin(t * 2.1 + ph))
		local x, z = math.cos(a) * r, math.sin(a) * r
		local y = math.sin(a + ph) * r * 0.35 * tilt + math.sin(t * 1.7 + ph) * 0.4
		att.Position = Vector3.new(x, y, z)
	end
end

local function updateCamera(c: Context, dt: number)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	-- giro: gamepad (o mouse é tratado em InputChanged)
	if gamepadLook.Magnitude > 0.15 then
		camYaw -= gamepadLook.X * CAM.GamepadSensitivity * dt
		camPitch = math.clamp(camPitch + gamepadLook.Y * CAM.GamepadSensitivity * dt, CAM.PitchMin, CAM.PitchMax)
	end
	local core = c.Parts.Core
	-- mola criticamente amortecida: segue o núcleo sem trancos
	local target = core.Position + Vector3.new(0, CAM.FocusHeight, 0)
	local w = CAM.SpringFrequency
	local h = dt / 2
	for _ = 1, 2 do
		local acc = (target - c.Focus) * (w * w) - c.FocusVel * (2 * w)
		c.FocusVel += acc * h
		c.Focus += c.FocusVel * h
	end
	if (c.Focus - target).Magnitude > 60 then -- teleporte/respawn: encaixa
		c.Focus = target
		c.FocusVel = Vector3.zero
	end
	local want = if c.State == "Dispersed" then CAM.DistanceDispersed elseif c.State == "Condensed" then CAM.DistanceCondensed else CAM.Distance
	local rot = CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
	local back = rot:VectorToWorldSpace(Vector3.new(0, 0, 1))
	-- colisão: aproxima rápido, afasta devagar
	local hit = Workspace:Raycast(c.Focus, back * (want + CAM.CollisionPadding), camParams)
	local limit = if hit then math.max(1.5, hit.Distance - CAM.CollisionPadding) else want
	if limit < c.CamDist then
		c.CamDist += (limit - c.CamDist) * math.min(1, 20 * dt)
		c.CamDist = math.min(c.CamDist, limit + 0.3)
	else
		c.CamDist += (limit - c.CamDist) * math.min(1, 3 * dt)
	end
	camera.CFrame = CFrame.new(c.Focus + back * c.CamDist) * rot
	-- FOV abre com a velocidade no ar
	local sp = core.AssemblyLinearVelocity.Magnitude
	local k = if c.Grounded then 0.3 else 1
	local fov = CAM.FovBase + CAM.FovSpeedBonus * k * math.clamp((sp - CAM.FovSpeedStart) / (CAM.FovSpeedFull - CAM.FovSpeedStart), 0, 1)
	camera.FieldOfView += (fov - camera.FieldOfView) * math.min(1, 4 * dt)
end

local function setMouseLock(free: boolean)
	mouseFree = free
	UserInputService.MouseBehavior = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = free
end

-- ---------------------------------------------------------------------------
-- Ciclo de vida do personagem
-- ---------------------------------------------------------------------------
local function cleanup()
	local c = ctx
	ctx = nil
	if c then
		for _, conn in c.Connections do
			conn:Disconnect()
		end
	end
	updateHud()
end

local function onCharacterAdded(model: Model)
	cleanup()
	-- espera o corpo completo chegar do servidor
	local parts: BodyParts? = nil
	local t0 = os.clock()
	while not parts and os.clock() - t0 < 10 and model.Parent do
		parts = MistVisuals.getParts(model)
		if not parts then
			task.wait(0.1)
		end
	end
	if not parts or player.Character ~= model then
		return
	end
	local typeAttr = model:GetAttribute(ATTR.MistType)
	local mistType: MistTypeId = if type(typeAttr) == "string" and GameConfig.MistTypes[typeAttr :: any] then typeAttr :: MistTypeId else "Bruma"
	local phases: { number } = {}
	for i = 1, #parts.OrbitAttachments do
		phases[i] = (i / #parts.OrbitAttachments) * math.pi * 2 + math.random() * 0.5
	end
	local c: Context = {
		Model = model,
		Parts = parts,
		MistType = mistType,
		State = "Solid",
		LastGrounded = -math.huge,
		LastBurst = -math.huge,
		Grounded = false,
		Altitude = math.huge,
		InWater = false,
		WaterSampleT = 0,
		Focus = parts.Core.Position + Vector3.new(0, CAM.FocusHeight, 0),
		FocusVel = Vector3.zero,
		CamDist = CAM.Distance,
		Facing = camYaw,
		OrbitPhase = phases,
		Connections = {},
	}
	ctx = c
	setFilters(model)
	camera.CameraSubject = parts.Core
	camera.CameraType = Enum.CameraType.Scriptable
	setMouseLock(false)
	MistVisuals.apply(model, mistType, "Solid", false)

	-- reconcilia com o servidor (recusa da troca → reverte a previsão)
	table.insert(
		c.Connections,
		model:GetAttributeChangedSignal(ATTR.MistType):Connect(function()
			local v = model:GetAttribute(ATTR.MistType)
			if type(v) == "string" and GameConfig.MistTypes[v :: any] and v ~= c.MistType then
				c.MistType = v :: MistTypeId
				MistVisuals.apply(model, c.MistType, c.State, false)
				updateHud()
			end
		end)
	)
	table.insert(c.Connections, model.AncestryChanged:Connect(function(_, parent)
		if parent == nil and ctx == c then
			cleanup()
		end
	end))
	updateHud()
end

player.CharacterAdded:Connect(onCharacterAdded)
player.CharacterRemoving:Connect(function(model: Model)
	if ctx and ctx.Model == model then
		cleanup()
	end
end)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

-- ---------------------------------------------------------------------------
-- Eventos de entrada
-- ---------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonA then
		jumpPressedAt = os.clock()
	elseif k == Enum.KeyCode.LeftControl then
		setMouseLock(not mouseFree)
	elseif KEY_TO_MIST[k] then
		requestMist(KEY_TO_MIST[k])
	elseif DPAD_TO_MIST[k] then
		requestMist(DPAD_TO_MIST[k])
	elseif k == Enum.KeyCode.ButtonR1 then
		cycleMist(1)
	elseif k == Enum.KeyCode.ButtonL1 then
		cycleMist(-1)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and mouseFree then
		setMouseLock(false) -- clicar no jogo prende o cursor de novo
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if not mouseFree then
			local d = input.Delta
			camYaw -= d.X * CAM.Sensitivity
			camPitch = math.clamp(camPitch - d.Y * CAM.Sensitivity, CAM.PitchMin, CAM.PitchMax)
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
		gamepadMove = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		gamepadLook = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		cycleMist(if input.Position.Z > 0 then -1 else 1)
	end
end)

-- ---------------------------------------------------------------------------
-- Laços
-- ---------------------------------------------------------------------------
RunService.PreSimulation:Connect(physicsStep)

RunService:BindToRenderStep("MistCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local c = ctx
	if not c or not c.Parts.Core.Parent then
		return
	end
	animateOrbits(c, os.clock())
	updateCamera(c, dt)
end)
