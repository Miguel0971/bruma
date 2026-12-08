--!strict
--[[
	MistVisuals — ReplicatedStorage/Modules/MistVisuals (ModuleScript)

	Aplica o "visual + física" de um tipo de bruma e de um estado ao corpo de
	um jogador. É chamado:
	  • no SERVIDOR (autoridade): replica para todos os clientes;
	  • no CLIENTE dono (previsão): a troca aparece no mesmo quadro, sem
	    esperar a ida e volta da rede. Quando a mudança do servidor chega,
	    os valores são os mesmos, então não há salto.

	Também define os nomes de todas as peças do corpo (usados pelo
	CharacterManager e pelo MistController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- espera o módulo existir (segurança em tempo de execução) e o requer por caminho
-- estático (assim o analisador --!strict enxerga os tipos exportados)
ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig")
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)

type MistTypeId = GameConfig.MistTypeId
type MistState = GameConfig.MistState

local MistVisuals = {}

MistVisuals.Names = table.freeze({
	Core = "HumanoidRootPart", -- nome padrão: câmera, ferramentas e plugins o reconhecem
	CoreAttachment = "CoreAttachment",
	TrailTop = "TrailTop",
	TrailBottom = "TrailBottom",
	Particles = "MistParticles",
	Embers = "MistEmbers",
	Light = "MistLight",
	Trail = "MistTrail",
	MoveVelocity = "MoveVelocity", -- LinearVelocity (plano XZ)
	MistForce = "MistForce", -- VectorForce (antigravidade, teto, natação)
	Align = "MistAlign", -- AlignOrientation (sem rolar; vira para a direção)
	Orbitals = "Orbitals", -- pasta com as esferas orbitais
	OrbitPrefix = "Orbit", -- attachments-alvo no núcleo: Orbit1..N
	OrbPrefix = "Orb", -- esferas: Orb1..N
	OrbAttachment = "OrbAttachment",
	OrbAlign = "OrbAlign",
	OrbParticles = "OrbParticles",
})

export type BodyParts = {
	Model: Model,
	Core: Part,
	CoreAttachment: Attachment,
	Particles: ParticleEmitter,
	Embers: ParticleEmitter,
	Light: PointLight,
	Trail: Trail,
	TrailTop: Attachment,
	TrailBottom: Attachment,
	MoveVelocity: LinearVelocity,
	MistForce: VectorForce,
	Align: AlignOrientation,
	Orbs: { Part },
	OrbitAttachments: { Attachment },
}

local N = MistVisuals.Names

-- Busca todas as peças do corpo (nil se o corpo ainda não estiver completo)
function MistVisuals.getParts(model: Model): BodyParts?
	local core = model:FindFirstChild(N.Core)
	if not core or not core:IsA("Part") then
		return nil
	end
	local att = core:FindFirstChild(N.CoreAttachment)
	local particles = core:FindFirstChild(N.Particles)
	local embers = core:FindFirstChild(N.Embers)
	local light = core:FindFirstChild(N.Light)
	local trail = core:FindFirstChild(N.Trail)
	local top = core:FindFirstChild(N.TrailTop)
	local bottom = core:FindFirstChild(N.TrailBottom)
	local mv = core:FindFirstChild(N.MoveVelocity)
	local vf = core:FindFirstChild(N.MistForce)
	local al = core:FindFirstChild(N.Align)
	if
		not (att and att:IsA("Attachment"))
		or not (particles and particles:IsA("ParticleEmitter"))
		or not (embers and embers:IsA("ParticleEmitter"))
		or not (light and light:IsA("PointLight"))
		or not (trail and trail:IsA("Trail"))
		or not (top and top:IsA("Attachment"))
		or not (bottom and bottom:IsA("Attachment"))
		or not (mv and mv:IsA("LinearVelocity"))
		or not (vf and vf:IsA("VectorForce"))
		or not (al and al:IsA("AlignOrientation"))
	then
		return nil
	end
	local orbs: { Part } = {}
	local orbits: { Attachment } = {}
	local folder = model:FindFirstChild(N.Orbitals)
	for i = 1, GameConfig.Orbitals.Count do
		local orb = folder and folder:FindFirstChild(N.OrbPrefix .. i)
		local target = core:FindFirstChild(N.OrbitPrefix .. i)
		if orb and orb:IsA("Part") and target and target:IsA("Attachment") then
			table.insert(orbs, orb :: Part)
			table.insert(orbits, target :: Attachment)
		end
	end
	return {
		-- casts explícitos: os IsA acima já garantiram as classes
		Model = model,
		Core = core :: Part,
		CoreAttachment = att :: Attachment,
		Particles = particles :: ParticleEmitter,
		Embers = embers :: ParticleEmitter,
		Light = light :: PointLight,
		Trail = trail :: Trail,
		TrailTop = top :: Attachment,
		TrailBottom = bottom :: Attachment,
		MoveVelocity = mv :: LinearVelocity,
		MistForce = vf :: VectorForce,
		Align = al :: AlignOrientation,
		Orbs = orbs,
		OrbitAttachments = orbits,
	}
end

-- Densidade final (respeita o limite do Roblox: 0,01–100)
function MistVisuals.densityFor(mistType: MistTypeId, state: MistState): number
	local M = GameConfig.MistTypes[mistType]
	local S = GameConfig.States[state]
	local d = S.Density * M.DensityMul
	if state == "Condensed" then
		d *= M.CondensedDensityMul
	end
	return math.clamp(d, 0.01, 100)
end

local function physicalFor(mistType: MistTypeId, state: MistState): PhysicalProperties
	local S = GameConfig.States[state]
	-- FrictionWeight/ElasticityWeight altos: o núcleo dita o contato
	return PhysicalProperties.new(MistVisuals.densityFor(mistType, state), S.Friction, S.Elasticity, 100, 1)
end

--[[
	Aplica bruma + estado.
	adjustPosition = true só no cliente dono: ao crescer, sobe o núcleo pela
	diferença de raio para não afundar no chão. (O servidor nunca move uma
	peça cuja física pertence ao cliente.)
]]
function MistVisuals.apply(model: Model, mistType: MistTypeId, state: MistState, adjustPosition: boolean)
	local P = MistVisuals.getParts(model)
	if not P then
		return
	end
	local M = GameConfig.MistTypes[mistType]
	local S = GameConfig.States[state]
	if not M or not S then
		return
	end

	-- núcleo: tamanho, densidade e aparência
	local core = P.Core
	local oldD = core.Size.X
	local newD = S.Diameter
	if math.abs(oldD - newD) > 1e-3 then
		local cf = core.CFrame
		core.Size = Vector3.new(newD, newD, newD)
		if adjustPosition and newD > oldD then
			core.CFrame = cf + Vector3.new(0, (newD - oldD) / 2, 0)
		end
		local r = newD / 2
		P.TrailTop.Position = Vector3.new(0, r * 0.6, 0)
		P.TrailBottom.Position = Vector3.new(0, -r * 0.6, 0)
	end
	core.CustomPhysicalProperties = physicalFor(mistType, state)
	core.Color = M.CoreColor
	core.Transparency = S.CoreTransparency

	-- partículas densas
	local pe = P.Particles
	pe.Color = M.ParticleColor
	pe.Rate = S.ParticleRate
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, S.ParticleSize.Min),
		NumberSequenceKeypoint.new(0.5, S.ParticleSize.Max),
		NumberSequenceKeypoint.new(1, S.ParticleSize.Max * 1.2),
	})
	pe.SpreadAngle = Vector2.new(S.ParticleSpread, S.ParticleSpread)
	pe.Speed = NumberRange.new(state == "Dispersed" and 3 or 1, state == "Dispersed" and 7 or 3)
	pe.LightEmission = M.HeatShimmer and 0.45 or 0.15

	-- brasas (só Volcanita)
	P.Embers.Enabled = M.HeatShimmer
	P.Embers.Color = ColorSequence.new(M.GlowColor, Color3.fromRGB(255, 220, 120))

	-- luz e rastro
	P.Light.Color = M.GlowColor
	P.Light.Range = S.LightRange
	P.Light.Brightness = M.LightBrightness
	P.Trail.Color = ColorSequence.new(M.GlowColor, M.CoreColor)
	P.Trail.Enabled = state ~= "Condensed"

	-- esferas orbitais
	for _, orb in P.Orbs do
		orb.Color = M.CoreColor:Lerp(M.GlowColor, 0.25)
		orb.Transparency = state == "Dispersed" and 0.7 or GameConfig.Orbitals.Transparency
		local ope = orb:FindFirstChild(N.OrbParticles)
		if ope and ope:IsA("ParticleEmitter") then
			ope.Color = M.ParticleColor
		end
	end
end

return MistVisuals
