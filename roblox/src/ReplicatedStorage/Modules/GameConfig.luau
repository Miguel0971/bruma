--!strict
--[[
	GameConfig — ReplicatedStorage/Modules/GameConfig (ModuleScript)

	Fonte única de verdade para TODAS as constantes do jogo, lida pelo servidor
	e pelo cliente. Nada aqui muda em tempo de execução (as tabelas são
	congeladas com table.freeze).

	Escala: 1 stud ≈ 0,28 m. O protótipo web (Three.js) usava gravidade de
	22 m/s², que equivale a ≈ 78,5 studs/s²; o servidor aplica esse valor em
	Workspace.Gravity para manter o "game feel" original.
]]

export type MistTypeId = "Bruma" | "Territa" | "AguaMarinha" | "Volcanita"
export type MistState = "Solid" | "Dispersed" | "Condensed"

export type MistTypeDef = {
	Id: MistTypeId,
	DisplayName: string,
	Description: string,
	Key: Enum.KeyCode, -- tecla de troca (1–4)
	CoreColor: Color3, -- cor do núcleo
	GlowColor: Color3, -- luz, rastro e brilho
	ParticleColor: ColorSequence,
	LightBrightness: number,
	-- multiplicadores físicos
	SpeedMul: number,
	JumpMul: number,
	DensityMul: number, -- aplicado a todos os estados
	CondensedDensityMul: number, -- "massa máxima" extra no estado Condensado (Territa)
	GravityMul: number, -- 1 = normal
	MaxHeightMul: number, -- multiplica o teto de altura do estado Disperso
	WaterThrust: number, -- 0 = sem propulsão aquática; >0 = nada em 3D (Água Marinha)
	WaterDrag: number, -- arrasto extra dentro da água
	HeatShimmer: boolean, -- partículas de brasa (Volcanita)
	UnlockedByDefault: boolean,
}

export type MistStateDef = {
	Id: MistState,
	DisplayName: string,
	Diameter: number, -- studs (tamanho físico do núcleo)
	Density: number, -- g/cm³ do Roblox (0,01–100)
	Friction: number,
	Elasticity: number,
	GravityScale: number, -- fração da gravidade sentida (o resto é cancelado pelo VectorForce)
	SpeedMul: number,
	AirControlMul: number,
	CoreTransparency: number,
	ParticleRate: number,
	ParticleSize: NumberRange, -- tamanho mín./máx. das partículas
	ParticleSpread: number, -- graus
	OrbitRadius: number, -- raio das esferas orbitais (studs)
	OrbitSpeed: number, -- rad/s
	LightRange: number,
}

local function freezeDeep<T>(t: T): T
	if type(t) == "table" and not table.isfrozen(t :: any) then
		for _, v in pairs(t :: any) do
			freezeDeep(v)
		end
		table.freeze(t :: any)
	end
	return t
end

local function seq(a: Color3, b: Color3): ColorSequence
	return ColorSequence.new(a, b)
end

local GameConfig = {}

-- Ordem das brumas (teclas 1, 2, 3, 4 e ciclo)
GameConfig.MistOrder = { "Bruma", "Territa", "AguaMarinha", "Volcanita" } :: { MistTypeId }

GameConfig.MistTypes = {
	Bruma = {
		Id = "Bruma",
		DisplayName = "Bruma",
		Description = "Equilibrada. Fina o bastante para atravessar grades no estado Disperso.",
		Key = Enum.KeyCode.One,
		CoreColor = Color3.fromRGB(42, 46, 55),
		GlowColor = Color3.fromRGB(70, 140, 255),
		ParticleColor = seq(Color3.fromRGB(150, 165, 190), Color3.fromRGB(60, 70, 90)),
		LightBrightness = 1.6,
		SpeedMul = 1,
		JumpMul = 1,
		DensityMul = 1,
		CondensedDensityMul = 1,
		GravityMul = 1,
		MaxHeightMul = 1,
		WaterThrust = 0,
		WaterDrag = 0.6,
		HeatShimmer = false,
		UnlockedByDefault = true,
	},
	Territa = {
		Id = "Territa",
		DisplayName = "Territa",
		Description = "Terrosa e pesada: massa máxima maior ao condensar, escala paredes.",
		Key = Enum.KeyCode.Two,
		CoreColor = Color3.fromRGB(92, 66, 40),
		GlowColor = Color3.fromRGB(255, 160, 60),
		ParticleColor = seq(Color3.fromRGB(196, 150, 96), Color3.fromRGB(90, 66, 44)),
		LightBrightness = 1.3,
		SpeedMul = 0.92,
		JumpMul = 0.95,
		DensityMul = 1.25,
		CondensedDensityMul = 1.6, -- "Territa aumenta a massa máxima"
		GravityMul = 1.1,
		MaxHeightMul = 0.8,
		WaterThrust = 0,
		WaterDrag = 0.8,
		HeatShimmer = false,
		UnlockedByDefault = true,
	},
	AguaMarinha = {
		Id = "AguaMarinha",
		DisplayName = "Água Marinha",
		Description = "Fluida: nada em 3D com propulsão extra dentro da água do Terrain.",
		Key = Enum.KeyCode.Three,
		CoreColor = Color3.fromRGB(24, 70, 84),
		GlowColor = Color3.fromRGB(60, 240, 255),
		ParticleColor = seq(Color3.fromRGB(140, 235, 255), Color3.fromRGB(30, 110, 140)),
		LightBrightness = 1.8,
		SpeedMul = 1.05,
		JumpMul = 1,
		DensityMul = 0.9,
		CondensedDensityMul = 1,
		GravityMul = 1,
		MaxHeightMul = 1,
		WaterThrust = 1, -- propulsão aquática
		WaterDrag = 0.15,
		HeatShimmer = false,
		UnlockedByDefault = true,
	},
	Volcanita = {
		Id = "Volcanita",
		DisplayName = "Volcanita",
		Description = "Ígnea: leve e quente, sobe mais alto no estado Disperso.",
		Key = Enum.KeyCode.Four,
		CoreColor = Color3.fromRGB(70, 24, 14),
		GlowColor = Color3.fromRGB(255, 90, 20),
		ParticleColor = seq(Color3.fromRGB(255, 150, 60), Color3.fromRGB(60, 20, 14)),
		LightBrightness = 2.2,
		SpeedMul = 1.08,
		JumpMul = 1.1,
		DensityMul = 0.85,
		CondensedDensityMul = 1,
		GravityMul = 0.95,
		MaxHeightMul = 1.35,
		WaterThrust = 0,
		WaterDrag = 1.2,
		HeatShimmer = true,
		UnlockedByDefault = true,
	},
} :: { [MistTypeId]: MistTypeDef }

GameConfig.States = {
	Solid = {
		Id = "Solid",
		DisplayName = "Sólido",
		Diameter = 4,
		Density = 0.7,
		Friction = 0.4,
		Elasticity = 0.05,
		GravityScale = 1,
		SpeedMul = 1,
		AirControlMul = 1,
		CoreTransparency = 0.35,
		ParticleRate = 45,
		ParticleSize = NumberRange.new(1.2, 2.4),
		ParticleSpread = 180,
		OrbitRadius = 3.2,
		OrbitSpeed = 1.6,
		LightRange = 14,
	},
	Dispersed = {
		Id = "Dispersed",
		DisplayName = "Disperso",
		Diameter = 6.5,
		Density = 0.05,
		Friction = 0.05,
		Elasticity = 0,
		GravityScale = 0.25, -- o VectorForce cancela 75% da gravidade
		SpeedMul = 0.85,
		AirControlMul = 1.6,
		CoreTransparency = 0.8,
		ParticleRate = 110,
		ParticleSize = NumberRange.new(2.5, 5),
		ParticleSpread = 180,
		OrbitRadius = 5.5,
		OrbitSpeed = 0.9,
		LightRange = 18,
	},
	Condensed = {
		Id = "Condensed",
		DisplayName = "Condensado",
		Diameter = 3,
		Density = 20, -- ≈ 12× a massa do Sólido
		Friction = 0.8,
		Elasticity = 0,
		GravityScale = 1.15,
		SpeedMul = 0.7,
		AirControlMul = 0.5,
		CoreTransparency = 0.1,
		ParticleRate = 18,
		ParticleSize = NumberRange.new(0.6, 1.2),
		ParticleSpread = 60,
		OrbitRadius = 2.2,
		OrbitSpeed = 2.6,
		LightRange = 10,
	},
} :: { [MistState]: MistStateDef }

GameConfig.World = {
	Gravity = 78.5, -- studs/s² (≈ 22 m/s² do protótipo)
	FallRespawnY = -150, -- abaixo disso o corpo é recriado
	DefaultSpawn = Vector3.new(0, 25, 0),
}

GameConfig.Movement = {
	WalkSpeed = 28, -- studs/s no estado Sólido
	GlideSpeed = 24, -- studs/s no estado Disperso (antes do SpeedMul do estado)
	GroundAccel = 220, -- studs/s² (MaxForce do LinearVelocity = massa × aceleração)
	AirAccel = 70,
	AirBrake = 12, -- frenagem suave no ar sem input (preserva o embalo)
	JumpVelocity = 34, -- studs/s (≈ 6,5 studs de altura com g = 78,5)
	DispersedBurstVelocity = 20,
	DispersedBurstCooldown = 0.35,
	CoyoteTime = 0.12,
	JumpBuffer = 0.12,
	GroundProbe = 0.8, -- studs além do raio para considerar "no chão"
	TurnResponsiveness = 18, -- AlignOrientation
}

GameConfig.Height = {
	MaxDispersedHeight = 20, -- studs acima do chão (ou da água)
	CeilingStiffness = 0.35, -- × g por stud acima do teto
	CeilingDamping = 3, -- amortece a subida acima do teto
	ProbeLength = 400,
}

GameConfig.Water = {
	SampleInterval = 0.1, -- s entre leituras de voxels
	SwimAccel = 140, -- studs/s² (× WaterThrust da bruma)
	SwimMaxSpeed = 40,
	SwimVertical = 0.8, -- fração da propulsão para Espaço (sobe)
}

GameConfig.Camera = {
	Distance = 14,
	DistanceDispersed = 19,
	DistanceCondensed = 12,
	FocusHeight = 2.5,
	Sensitivity = 0.0035, -- rad por pixel
	GamepadSensitivity = 3.2, -- rad/s
	PitchMin = -1.3,
	PitchMax = 1.1,
	SpringFrequency = 9, -- Hz angular da mola de seguimento
	FovBase = 70,
	FovSpeedBonus = 20, -- graus extras em alta velocidade no ar
	FovSpeedStart = 30, -- studs/s
	FovSpeedFull = 110,
	CollisionPadding = 0.8,
}

GameConfig.Orbitals = {
	Count = 6,
	Diameter = 1.1,
	Density = 0.1,
	Responsiveness = 16, -- AlignPosition: baixo = atraso orgânico
	MaxForce = 4000,
	MaxVelocity = 160,
	Transparency = 0.45,
	ParticleRate = 5,
}

-- Valores das próximas etapas (R2+), já centralizados aqui
GameConfig.Alomancy = {
	Range = 115, -- studs (≈ 32 m do protótipo)
	Force = 26000, -- unidades de força do Roblox
	RampTime = 0.12,
	MinFalloff = 0.2,
	ImpulseCooldown = 0.05,
	MaxImpulse = 6000,
}

GameConfig.Tendrils = {
	Count = 4,
	Reach = 28,
	MaxForce = 9000,
	ActionCooldown = 0.08,
}

GameConfig.Network = {
	SwitchCooldown = 0.25,
	StateCooldown = 0.05,
	MaxStateEventsPerSecond = 20,
}

GameConfig.Respawn = {
	Delay = 1.5,
}

GameConfig.Attributes = {
	MistType = "MistType",
	MistState = "MistState",
}

return freezeDeep(GameConfig)
