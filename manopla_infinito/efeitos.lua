-- Efeitos no jogador e no céu que duram até serem desfeitos.
local M = manopla_infinito
M.efeitos = {}
local F = M.efeitos

-- ativos[nome][id] = { reverter = função, manter = função opcional }
local ativos = {}

function F.ligar(jogador, id, efeito)
	local nome = jogador:get_player_name()
	F.desligar(nome, id)
	ativos[nome] = ativos[nome] or {}
	ativos[nome][id] = efeito
end

function F.desligar(nome, id)
	local efeito = ativos[nome] and ativos[nome][id]
	if not efeito then
		return false
	end
	ativos[nome][id] = nil
	local jogador = core.get_player_by_name(nome)
	if jogador then
		efeito.reverter(jogador)
	end
	return true
end

function F.desligar_todos(nome)
	local algum = false
	for _, id in ipairs({ "tamanho", "andar", "gravidade", "ceu", "voar", "invencivel" }) do
		algum = F.desligar(nome, id) or algum
	end
	return algum
end

-- O VoxeLibre controla a física do jogador por conta própria.
local function fisica(jogador, id, valores)
	local fixa = core.global_exists("playerphysics") and playerphysics
	if fixa then
		for campo, valor in pairs(valores) do
			fixa.add_physics_factor(jogador, campo, "manopla_infinito:" .. id, valor)
		end
	else
		jogador:set_physics_override(valores)
	end
	return function(j)
		for campo in pairs(valores) do
			if fixa then
				fixa.remove_physics_factor(j, campo, "manopla_infinito:" .. id)
			else
				j:set_physics_override({ [campo] = 1 })
			end
		end
	end
end

function F.andar(jogador, valores)
	F.ligar(jogador, "andar", { reverter = fisica(jogador, "andar", valores) })
end

function F.gravidade(jogador, valor)
	F.ligar(jogador, "gravidade", { reverter = fisica(jogador, "gravidade", { gravity = valor }) })
end

function F.tamanho(jogador, escala)
	F.desligar(jogador:get_player_name(), "tamanho")
	local antes = jogador:get_properties()
	local caixa = {}
	for i, v in ipairs(antes.collisionbox) do
		caixa[i] = v * escala
	end
	local novo = {
		visual_size = vector.multiply(antes.visual_size, escala),
		collisionbox = caixa,
		eye_height = antes.eye_height * escala,
		stepheight = math.max(0.6, antes.stepheight * escala),
	}
	local soltar_fisica = fisica(jogador, "tamanho", { speed = escala > 1 and 2 or 0.7, jump = escala > 1 and 1.7 or 0.8 })
	jogador:set_properties(novo)
	F.ligar(jogador, "tamanho", {
		-- Outros mods mexem no tamanho ao agachar ou nadar.
		manter = function(j)
			if math.abs(j:get_properties().eye_height - novo.eye_height) > 0.01 then
				j:set_properties(novo)
			end
		end,
		reverter = function(j)
			j:set_properties({
				visual_size = antes.visual_size,
				collisionbox = antes.collisionbox,
				eye_height = antes.eye_height,
				stepheight = antes.stepheight,
			})
			soltar_fisica(j)
		end,
	})
end

local function liso(cor)
	return { type = "plain", base_color = cor, clouds = false }
end

if core.global_exists("mcl_weather") then
	table.insert(mcl_weather.skycolor.filters, function(jogador, dados)
		local meus = ativos[jogador:get_player_name()]
		local opcoes = meus and meus.ceu and meus.ceu.opcoes
		if opcoes then
			dados.sky = opcoes.cor and liso(opcoes.cor) or dados.sky
			dados.sun = opcoes.sol or dados.sun
			dados.moon = opcoes.lua or dados.moon
			dados.stars = opcoes.estrelas or dados.stars
			dados.day_night_ratio = opcoes.luz or dados.day_night_ratio
		end
	end)
end

function F.ceu(jogador, opcoes)
	F.desligar(jogador:get_player_name(), "ceu")
	local ceu, sol = jogador:get_sky(true), jogador:get_sun()
	local lua, estrelas, nuvens = jogador:get_moon(), jogador:get_stars(), jogador:get_clouds()
	if opcoes.sem_nuvens then
		jogador:set_clouds({ density = 0 })
	end
	-- O VoxeLibre repinta o céu sozinho: lá quem pinta é o filtro mais abaixo.
	if core.global_exists("mcl_weather") then
		F.ligar(jogador, "ceu", {
			opcoes = opcoes,
			reverter = function(j)
				j:set_sun(sol)
				j:set_moon(lua)
				j:set_stars(estrelas)
				j:set_clouds(nuvens)
				mcl_weather.skycolor.update_sky_color({ j })
			end,
		})
		mcl_weather.skycolor.update_sky_color({ jogador })
		return
	end
	local function pintar(j)
		if opcoes.cor then
			j:set_sky(liso(opcoes.cor))
		end
		if opcoes.sol then
			j:set_sun(opcoes.sol)
		end
		if opcoes.lua then
			j:set_moon(opcoes.lua)
		end
		if opcoes.estrelas then
			j:set_stars(opcoes.estrelas)
		end
		if opcoes.luz then
			j:override_day_night_ratio(opcoes.luz)
		end
	end
	pintar(jogador)
	F.ligar(jogador, "ceu", {
		reverter = function(j)
			j:set_sky(ceu)
			j:set_sun(sol)
			j:set_moon(lua)
			j:set_stars(estrelas)
			j:set_clouds(nuvens)
			if opcoes.luz then
				j:override_day_night_ratio(nil)
			end
		end,
	})
end

-- O privilégio de voar é devolvido no fim, a não ser que o jogador já tivesse.
local MARCA_VOAR = "manopla_infinito:voar"

local function tirar_voo(jogador)
	if jogador:get_meta():get_int(MARCA_VOAR) == 1 then
		jogador:get_meta():set_int(MARCA_VOAR, 0)
		core.change_player_privs(jogador:get_player_name(), { fly = false })
	end
end

function F.voar(jogador)
	local nome = jogador:get_player_name()
	F.desligar(nome, "voar")
	if not core.check_player_privs(nome, "fly") then
		core.change_player_privs(nome, { fly = true })
		jogador:get_meta():set_int(MARCA_VOAR, 1)
	end
	F.ligar(jogador, "voar", { reverter = tirar_voo })
end

function F.invencivel(jogador)
	F.ligar(jogador, "invencivel", { reverter = function() end })
end

core.register_on_player_hpchange(function(jogador, mudanca, motivo)
	local meus = ativos[jogador:get_player_name()]
	if mudanca < 0 and meus then
		-- Com a gravidade fraca, cair não machuca.
		if meus.invencivel or (meus.gravidade and motivo.type == "fall") then
			return 0
		end
	end
	return mudanca
end, true)

core.register_globalstep(function()
	for nome, meus in pairs(ativos) do
		local jogador = core.get_player_by_name(nome)
		for _, efeito in pairs(jogador and meus or {}) do
			if efeito.manter then
				efeito.manter(jogador)
			end
		end
	end
end)

core.register_on_joinplayer(tirar_voo)
core.register_on_leaveplayer(function(jogador)
	local nome = jogador:get_player_name()
	F.desligar_todos(nome)
	ativos[nome] = nil
end)
