--!strict
--[[
	CharacterManager — ServerScriptService/CharacterManager (Script)

	• Desliga o avatar padrão (Players.CharacterAutoLoads = false).
	• Cria, para cada jogador, um corpo de Bruma:
	    - núcleo esférico "HumanoidRootPart" com CustomPhysicalProperties
	      dinâmicas (densidade muda entre Sólido, Disperso e Condensado);
	    - ParticleEmitter denso, brasas (Volcanita), PointLight e Trail;
	    - LinearVelocity (movimento no plano), VectorForce (antigravidade,
	      teto de altura, natação) e AlignOrientation (sem rolar);
	    - esferas orbitais ligadas por AlignPosition, com atraso proposital
	      para um movimento orgânico e amorfo.
	• Dono da rede = jogador: o cliente simula o próprio corpo (resposta
	  imediata), o servidor valida as trocas de bruma e de estado.
	• Garante a pasta ReplicatedStorage/Remotes (caso não venha do Rojo).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig")
ReplicatedStorage.Modules:WaitForChild("MistVisuals")
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local MistVisuals = require(ReplicatedStorage.Modules.MistVisuals)

type MistTypeId = GameConfig.MistTypeId
type MistState = GameConfig.MistState

local N = MistVisuals.Names
local ATTR = GameConfig.Attributes

-- ---------------------------------------------------------------------------
-- Configuração global
-- ---------------------------------------------------------------------------
Players.CharacterAutoLoads = false
Workspace.Gravity = GameConfig.World.Gravity

-- ---------------------------------------------------------------------------
-- RemoteEvents (idempotente: usa os do Rojo se já existirem)
-- ---------------------------------------------------------------------------
local REMOTE_NAMES = { "SwitchMistType", "AlomancyImpulse", "TendrilAction", "MistStateChanged" }

local function ensureRemotes(): Folder
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		folder = f
	end
	for _, name in REMOTE_NAMES do
		if not (folder :: Instance):FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	return folder :: Folder
end

local Remotes = ensureRemotes()
local SwitchMistType = Remotes:WaitForChild("SwitchMistType") :: RemoteEvent
local AlomancyImpulse = Remotes:WaitForChild("AlomancyImpulse") :: RemoteEvent
local TendrilAction = Remotes:WaitForChild("TendrilAction") :: RemoteEvent
local MistStateChanged = Remotes:WaitForChild("MistStateChanged") :: RemoteEvent

-- ---------------------------------------------------------------------------
-- Estado por jogador
-- ---------------------------------------------------------------------------
type PlayerData = {
	Model: Model?,
	MistType: MistTypeId,
	State: MistState,
	LastSwitch: number,
	LastState: number,
	StateWindowStart: number,
	StateWindowCount: number,
	Respawning: boolean,
	Connections: { RBXScriptConnection },
}

local data: { [Player]: PlayerData } = {}

local function isMistType(v: unknown): boolean
	return type(v) == "string" and GameConfig.MistTypes[v :: any] ~= nil
end

local function isMistState(v: unknown): boolean
	return type(v) == "string" and GameConfig.States[v :: any] ~= nil
end

-- Desbloqueio (R1: tudo liberado por padrão; etapas futuras usam atributos/DataStore)
local function canEquip(player: Player, mistType: MistTypeId): boolean
	local def = GameConfig.MistTypes[mistType]
	if def.UnlockedByDefault then
		return true
	end
	return player:GetAttribute("Unlocked_" .. mistType) == true
end

-- ---------------------------------------------------------------------------
-- Construção do corpo
-- ---------------------------------------------------------------------------
local DEFAULT_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local DEFAULT_SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function spawnPosition(): Vector3
	local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return (spawn :: SpawnLocation).Position + Vector3.new(0, 6, 0)
	end
	return GameConfig.World.DefaultSpawn
end

local function makeAttachment(parent: Instance, name: string, position: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = position
	a.Parent = parent
	return a
end

local function buildBody(player: Player, mistType: MistTypeId): Model
	local S = GameConfig.States.Solid
	local d = S.Diameter
	local model = Instance.new("Model")
	model.Name = player.Name

	-- núcleo
	local core = Instance.new("Part")
	core.Name = N.Core
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(d, d, d)
	core.Material = Enum.Material.Glass
	core.Transparency = S.CoreTransparency
	core.CastShadow = false
	core.TopSurface = Enum.SurfaceType.Smooth
	core.BottomSurface = Enum.SurfaceType.Smooth
	core.CFrame = CFrame.new(spawnPosition())
	core.CustomPhysicalProperties = PhysicalProperties.new(MistVisuals.densityFor(mistType, "Solid"), S.Friction, S.Elasticity, 100, 1)
	core.Parent = model
	model.PrimaryPart = core

	local att = makeAttachment(core, N.CoreAttachment, Vector3.zero)
	local top = makeAttachment(core, N.TrailTop, Vector3.new(0, d * 0.3, 0))
	local bottom = makeAttachment(core, N.TrailBottom, Vector3.new(0, -d * 0.3, 0))

	-- partículas densas (fumaça)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = N.Particles
	pe.Texture = DEFAULT_SMOKE
	pe.Lifetime = NumberRange.new(0.6, 1.3)
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-40, 40)
	pe.Drag = 2
	pe.Acceleration = Vector3.new(0, 2, 0)
	pe.LockedToPart = false
	pe.Parent = att

	-- brasas (habilitadas só na Volcanita)
	local embers = Instance.new("ParticleEmitter")
	embers.Name = N.Embers
	embers.Texture = DEFAULT_SPARK
	embers.Rate = 14
	embers.Lifetime = NumberRange.new(0.5, 1)
	embers.Speed = NumberRange.new(2, 6)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Size = NumberSequence.new(0.35, 0)
	embers.LightEmission = 1
	embers.Acceleration = Vector3.new(0, 8, 0)
	embers.Enabled = false
	embers.Parent = att

	-- luz
	local light = Instance.new("PointLight")
	light.Name = N.Light
	light.Shadows = false
	light.Parent = core

	-- rastro
	local trail = Instance.new("Trail")
	trail.Name = N.Trail
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.45
	trail.MinLength = 0.1
	trail.FaceCamera = true
	trail.LightEmission = 0.6
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.Parent = core

	-- movimento: velocidade no plano XZ (o eixo Y fica livre para gravidade/saltos)
	local lv = Instance.new("LinearVelocity")
	lv.Name = N.MoveVelocity
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.zero
	lv.ForceLimitsEnabled = true
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 0
	lv.Parent = core

	-- forças contínuas: antigravidade (Disperso), teto de altura, natação
	local vf = Instance.new("VectorForce")
	vf.Name = N.MistForce
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Parent = core

	-- orientação: impede o núcleo de rolar e o vira para a direção do movimento
	local ao = Instance.new("AlignOrientation")
	ao.Name = N.Align
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = false
	ao.MaxTorque = 1e7
	ao.Responsiveness = GameConfig.Movement.TurnResponsiveness
	ao.CFrame = CFrame.identity
	ao.Parent = core

	-- esferas orbitais (AlignPosition sem reação: puxam a esfera, não o núcleo)
	local O = GameConfig.Orbitals
	local folder = Instance.new("Folder")
	folder.Name = N.Orbitals
	folder.Parent = model
	for i = 1, O.Count do
		local a = (i / O.Count) * math.pi * 2
		local offset = Vector3.new(math.cos(a) * S.OrbitRadius, math.sin(a * 2) * 0.8, math.sin(a) * S.OrbitRadius)
		local target = makeAttachment(core, N.OrbitPrefix .. i, offset)

		local orb = Instance.new("Part")
		orb.Name = N.OrbPrefix .. i
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.one * O.Diameter * (0.8 + 0.4 * ((i % 3) / 2))
		orb.Material = Enum.Material.SmoothPlastic
		orb.Transparency = O.Transparency
		orb.CanCollide = false
		orb.CanQuery = false
		orb.CanTouch = false
		orb.CastShadow = false
		orb.CustomPhysicalProperties = PhysicalProperties.new(O.Density, 0, 0, 1, 1)
		orb.CFrame = core.CFrame + offset
		orb.Parent = folder

		local oa = makeAttachment(orb, N.OrbAttachment, Vector3.zero)
		local ap = Instance.new("AlignPosition")
		ap.Name = N.OrbAlign
		ap.Attachment0 = oa
		ap.Attachment1 = target
		ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
		ap.ApplyAtCenterOfMass = true
		ap.ReactionForceEnabled = false
		ap.RigidityEnabled = false
		ap.MaxForce = O.MaxForce
		ap.MaxVelocity = O.MaxVelocity
		ap.Responsiveness = O.Responsiveness * (0.75 + 0.5 * (i % 2))
		ap.Parent = orb

		local ope = Instance.new("ParticleEmitter")
		ope.Name = N.OrbParticles
		ope.Texture = DEFAULT_SMOKE
		ope.Rate = O.ParticleRate
		ope.Lifetime = NumberRange.new(0.4, 0.8)
		ope.Speed = NumberRange.new(0.5, 1.5)
		ope.Size = NumberSequence.new(0.8, 1.6)
		ope.Transparency = NumberSequence.new(0.6, 1)
		ope.Parent = oa
	end

	model:SetAttribute(ATTR.MistType, mistType)
	model:SetAttribute(ATTR.MistState, "Solid")
	return model
end

-- ---------------------------------------------------------------------------
-- Ciclo de vida do corpo
-- ---------------------------------------------------------------------------
local function setOwner(model: Model, player: Player)
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			local part = inst :: BasePart
			if part:CanSetNetworkOwnership() then
				part:SetNetworkOwner(player)
			end
		end
	end
end

local spawnBody: (Player) -> ()

local function scheduleRespawn(player: Player)
	local pd = data[player]
	if not pd or pd.Respawning then
		return
	end
	pd.Respawning = true
	task.delay(GameConfig.Respawn.Delay, function()
		if data[player] == pd and player.Parent == Players then
			pd.Respawning = false
			spawnBody(player)
		end
	end)
end

spawnBody = function(player: Player)
	local pd = data[player]
	if not pd then
		return
	end
	for _, c in pd.Connections do
		c:Disconnect()
	end
	table.clear(pd.Connections)
	if pd.Model then
		pd.Model:Destroy()
		pd.Model = nil
	end

	pd.State = "Solid"
	local model = buildBody(player, pd.MistType)
	model.Parent = Workspace
	MistVisuals.apply(model, pd.MistType, "Solid", false)
	setOwner(model, player)
	player.Character = model
	pd.Model = model

	-- corpo destruído (queda no vazio, script externo...): recria
	table.insert(
		pd.Connections,
		model.AncestryChanged:Connect(function(_, parent)
			if parent == nil and pd.Model == model then
				pd.Model = nil
				scheduleRespawn(player)
			end
		end)
	)
end

-- Queda abaixo do limite → recria (verificação barata, 4 Hz)
task.spawn(function()
	while true do
		task.wait(0.25)
		for player, pd in data do
			local model = pd.Model
			if model and not pd.Respawning then
				local core = model.PrimaryPart
				if not core or core.Position.Y < GameConfig.World.FallRespawnY then
					model:Destroy() -- AncestryChanged agenda o respawn
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Remotes (servidor = autoridade)
-- ---------------------------------------------------------------------------
SwitchMistType.OnServerEvent:Connect(function(player: Player, mistType: unknown)
	local pd = data[player]
	if not pd or not isMistType(mistType) then
		return
	end
	local id = mistType :: MistTypeId
	local now = os.clock()
	if now - pd.LastSwitch < GameConfig.Network.SwitchCooldown or id == pd.MistType or not canEquip(player, id) then
		-- recusa: reenvia o valor oficial (o cliente reverte a previsão)
		if pd.Model then
			pd.Model:SetAttribute(ATTR.MistType, pd.MistType)
		end
		return
	end
	pd.LastSwitch = now
	pd.MistType = id
	player:SetAttribute(ATTR.MistType, id)
	if pd.Model then
		pd.Model:SetAttribute(ATTR.MistType, id)
		MistVisuals.apply(pd.Model, id, pd.State, false)
	end
end)

MistStateChanged.OnServerEvent:Connect(function(player: Player, state: unknown)
	local pd = data[player]
	if not pd or not pd.Model or not isMistState(state) then
		return
	end
	local now = os.clock()
	-- limite de taxa (janela de 1 s) + intervalo mínimo
	if now - pd.StateWindowStart > 1 then
		pd.StateWindowStart = now
		pd.StateWindowCount = 0
	end
	pd.StateWindowCount += 1
	if pd.StateWindowCount > GameConfig.Network.MaxStateEventsPerSecond or now - pd.LastState < GameConfig.Network.StateCooldown then
		return
	end
	pd.LastState = now
	local s = state :: MistState
	if s == pd.State then
		return
	end
	pd.State = s
	pd.Model:SetAttribute(ATTR.MistState, s)
	MistVisuals.apply(pd.Model, pd.MistType, s, false)
end)

-- Etapas R2/R3: só validação de tipos e taxa por enquanto
local lastImpulse: { [Player]: number } = {}
AlomancyImpulse.OnServerEvent:Connect(function(player: Player, target: unknown, direction: unknown)
	local now = os.clock()
	if now - (lastImpulse[player] or 0) < GameConfig.Alomancy.ImpulseCooldown then
		return
	end
	lastImpulse[player] = now
	if typeof(target) ~= "Instance" or typeof(direction) ~= "number" then
		return
	end
	-- TODO R2: validar alcance/linha de visão e aplicar o impulso no metal do servidor
	if RunService:IsStudio() then
		print(`[R1] AlomancyImpulse de {player.Name}: {(target :: Instance):GetFullName()} dir={direction}`)
	end
end)

local lastTendril: { [Player]: number } = {}
TendrilAction.OnServerEvent:Connect(function(player: Player, action: unknown, point: unknown)
	local now = os.clock()
	if now - (lastTendril[player] or 0) < GameConfig.Tendrils.ActionCooldown then
		return
	end
	lastTendril[player] = now
	if type(action) ~= "string" or typeof(point) ~= "Vector3" then
		return
	end
	-- TODO R3: tentáculos (agarrar/soltar/escalar)
	if RunService:IsStudio() then
		print(`[R1] TendrilAction de {player.Name}: {action} @ {point}`)
	end
end)

-- ---------------------------------------------------------------------------
-- Entrada e saída de jogadores
-- ---------------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local saved = player:GetAttribute(ATTR.MistType)
	local mistType: MistTypeId = if isMistType(saved) then saved :: MistTypeId else "Bruma"
	data[player] = {
		Model = nil,
		MistType = mistType,
		State = "Solid",
		LastSwitch = 0,
		LastState = 0,
		StateWindowStart = 0,
		StateWindowCount = 0,
		Respawning = false,
		Connections = {},
	}
	player:SetAttribute(ATTR.MistType, mistType)
	spawnBody(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local pd = data[player]
	data[player] = nil
	lastImpulse[player] = nil
	lastTendril[player] = nil
	if pd then
		for _, c in pd.Connections do
			c:Disconnect()
		end
		if pd.Model then
			pd.Model:Destroy()
		end
	end
end)
