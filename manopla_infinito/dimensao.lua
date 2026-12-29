-- A Dimensão Astral: ilhas sem fim muito acima do mundo normal.
local M = manopla_infinito
M.dimensao = {}
local D = M.dimensao

local CHAO = 8008
local BAIXO, ALTO = 7968, 8047 -- faixa onde o terreno é criado
local LIMITE_BAIXO, LIMITE_ALTO = 7940, 8250
local CASA = "manopla_infinito:casa"
local PORTAL = "manopla_infinito:portal"
local MAX_CRIATURAS = 9

local sons
if core.global_exists("mcl_sounds") then
	sons = mcl_sounds.node_sound_stone_defaults()
elseif core.global_exists("default") then
	sons = default.node_sound_stone_defaults()
end

local function bloco(id, nome, texturas, mais)
	local def = {
		description = nome,
		tiles = texturas,
		is_ground_content = false,
		groups = { cracky = 3, crumbly = 2, choppy = 3, handy = 1, pickaxey = 1, building_block = 1 },
		sounds = sons,
		_mcl_hardness = 0.8,
		_mcl_blast_resistance = 2,
	}
	for i, textura in ipairs(texturas) do
		def.tiles[i] = "manopla_infinito_astral_" .. textura .. ".png"
	end
	for campo, valor in pairs(mais or {}) do
		def[campo] = valor
	end
	core.register_node("manopla_infinito:astral_" .. id, def)
end

bloco("grama", "Grama Astral", { "grama", "terra", "grama_lado" }, { paramtype = "light", light_source = 3 })
bloco("terra", "Terra Astral", { "terra" })
bloco("pedra", "Pedra Astral", { "pedra" })
bloco("tronco", "Tronco Astral", { "tronco_topo", "tronco_topo", "tronco" }, { paramtype = "light", light_source = 3 })
bloco("folhas", "Folhas Astrais", { "folhas" }, {
	drawtype = "allfaces_optional",
	paramtype = "light",
	light_source = 6,
	groups = { snappy = 3, handy = 1, leaves = 1, building_block = 1 },
	_mcl_hardness = 0.2,
})
for _, c in ipairs({ { "roxo", "Cristal Roxo" }, { "ciano", "Cristal Ciano" }, { "rosa", "Cristal Rosa" } }) do
	bloco("cristal_" .. c[1], c[2], { "cristal_" .. c[1] }, { paramtype = "light", light_source = 11 })
end
bloco("flor", "Flor Astral", { "flor" }, {
	drawtype = "plantlike",
	inventory_image = "manopla_infinito_astral_flor.png",
	wield_image = "manopla_infinito_astral_flor.png",
	paramtype = "light",
	light_source = 7,
	sunlight_propagates = true,
	walkable = false,
	buildable_to = true,
	groups = { snappy = 3, dig_immediate = 3, handy = 1, deco_block = 1, attached_node = 1 },
	selection_box = { type = "fixed", fixed = { -0.3, -0.5, -0.3, 0.3, 0.2, 0.3 } },
	_mcl_hardness = 0,
})

local function id_de(nome)
	return core.get_content_id("manopla_infinito:astral_" .. nome)
end

local function ruido(deslocamento, escala, tamanho, semente, oitavas)
	return {
		offset = deslocamento,
		scale = escala,
		spread = { x = tamanho, y = tamanho, z = tamanho },
		seed = semente,
		octaves = oitavas,
		persist = 0.5,
	}
end

local RELEVO = ruido(0, 9, 70, 5101, 3)
local MASSA = ruido(0.3, 1, 90, 5102, 3)
local FUNDO = ruido(0, 5, 14, 5103, 2)
local ILHOTAS = ruido(0, 1, 38, 5104, 2)

local function mapa(params, minp, tamanho)
	return core.get_perlin_map(params, { x = tamanho, y = tamanho, z = 1 }):get_2d_map_flat({ x = minp.x, y = minp.z })
end

core.register_on_generated(function(minp, maxp, semente)
	if maxp.y < BAIXO or minp.y > ALTO then
		return
	end
	local vm, emin, emax = core.get_mapgen_object("voxelmanip")
	local dados = vm:get_data()
	local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
	local ar = core.CONTENT_AIR
	local grama, terra, pedra = id_de("grama"), id_de("terra"), id_de("pedra")
	local tronco, folhas, flor = id_de("tronco"), id_de("folhas"), id_de("flor")
	local cristais = { id_de("cristal_roxo"), id_de("cristal_ciano"), id_de("cristal_rosa") }
	local sorte = PcgRandom(semente)

	local function por(x, y, z, id, so_ar)
		if area:contains(x, y, z) then
			local i = area:index(x, y, z)
			if not so_ar or dados[i] == ar then
				dados[i] = id
			end
		end
	end

	local function arvore(x, y, z)
		local altura = sorte:next(5, 9)
		for dy = 1, altura do
			por(x, y + dy, z, tronco)
		end
		for dx = -3, 3 do
			for dz = -3, 3 do
				for dy = -1, 2 do
					local d = dx * dx + dz * dz + dy * dy * 3
					if d <= 11 and not (d > 7 and sorte:next(1, 3) == 1) then
						por(x + dx, y + altura + dy, z + dz, folhas, true)
					end
				end
				-- Folhas que pendem da copa.
				if dx * dx + dz * dz >= 5 and dx * dx + dz * dz <= 9 and sorte:next(1, 3) == 1 then
					for dy = 2, sorte:next(2, 4) do
						por(x + dx, y + altura - dy, z + dz, folhas, true)
					end
				end
			end
		end
	end

	local function agulha(x, y, z)
		local altura, cor = sorte:next(5, 13), cristais[sorte:next(1, 3)]
		local ix, iz = sorte:next(-3, 3) / 10, sorte:next(-3, 3) / 10
		for dy = -1, altura do
			local r = 1.7 * (1 - dy / altura)
			for dx = -2, 2 do
				for dz = -2, 2 do
					if dx * dx + dz * dz <= r * r + 0.2 then
						por(math.floor(x + dx + ix * dy + 0.5), y + dy, math.floor(z + dz + iz * dy + 0.5), cor)
					end
				end
			end
		end
	end

	local lado = maxp.x - minp.x + 1
	local relevo, massa = mapa(RELEVO, minp, lado), mapa(MASSA, minp, lado)
	local fundo, ilhotas = mapa(FUNDO, minp, lado), mapa(ILHOTAS, minp, lado)
	local enfeites = {}

	local function coluna(x, z, topo, base)
		for y = math.max(base, minp.y), math.min(topo, maxp.y) do
			local id = y == topo and grama or y > topo - 3 and terra or pedra
			dados[area:index(x, y, z)] = id
		end
		if topo >= minp.y and topo <= maxp.y then
			enfeites[#enfeites + 1] = { x, topo, z }
		end
	end

	local n = 0
	for z = minp.z, maxp.z do
		for x = minp.x, maxp.x do
			n = n + 1
			-- A chegada, no centro, é sempre uma ilha grande e plana.
			local dist = math.sqrt(x * x + z * z)
			local espessura = (massa[n] + 1.4 * math.max(0, 1 - dist / 45)) * 18
			local topo = math.floor(CHAO + relevo[n] * math.min(1, dist / 30))
			if espessura > 0 then
				local base = topo - espessura - math.abs(fundo[n]) * math.min(1, espessura / 5)
				coluna(x, z, topo, math.max(BAIXO, math.floor(base)))
			end
			if ilhotas[n] > 0.72 and dist > 20 then
				local alto = CHAO + 25
				coluna(x, z, alto, math.floor(alto - (ilhotas[n] - 0.72) * 26))
			end
		end
	end
	for _, e in ipairs(enfeites) do
		local x, y, z = e[1], e[2], e[3]
		local dado = sorte:next(1, 1000)
		local longe = x * x + z * z > 12 * 12
		if dado <= 5 and longe then
			arvore(x, y, z)
		elseif dado <= 7 and longe then
			agulha(x, y, z)
		elseif dado <= 75 then
			por(x, y + 1, z, flor, true)
		end
	end
	vm:set_data(dados)
	vm:calc_lighting()
	vm:write_to_map()
end)

function D.dentro(pos)
	return pos.y > LIMITE_BAIXO and pos.y < LIMITE_ALTO
end

-- Primeiro lugar livre para ficar em pé nessa coluna.
local function chegada(x, z)
	for y = CHAO + 20, BAIXO, -1 do
		local def = core.registered_nodes[core.get_node(vector.new(x, y, z)).name]
		if def and def.walkable then
			return vector.new(x, y + 1, z)
		end
	end
	return vector.new(x, CHAO + 1, z)
end

local viajou = {} -- quando cada jogador atravessou o último portal

local function levar(jogador, pos)
	viajou[jogador:get_player_name()] = core.get_us_time()
	jogador:add_velocity(-jogador:get_velocity())
	jogador:set_pos(pos)
	M.som("espaco", pos)
end

-- Quem acabou de viajar não se machuca com a queda que vinha antes.
core.register_on_player_hpchange(function(jogador, mudanca, motivo)
	local antes = viajou[jogador:get_player_name()]
	if mudanca < 0 and motivo.type == "fall" and antes and core.get_us_time() - antes < 4e6 then
		return 0
	end
	return mudanca
end, true)

local function preparar(centro, ao_fim)
	local a, b = vector.offset(centro, -40, -30, -40), vector.offset(centro, 40, 40, 40)
	core.emerge_area(a, b, function(_, _, restam)
		if restam == 0 then
			ao_fim()
		end
	end)
end

function D.ir(jogador)
	local nome = jogador:get_player_name()
	if not D.dentro(jogador:get_pos()) then
		jogador:get_meta():set_string(CASA, core.pos_to_string(vector.round(jogador:get_pos())))
	end
	preparar(vector.new(0, CHAO, 0), function()
		local j = core.get_player_by_name(nome)
		if j then
			core.load_area(vector.new(-16, BAIXO, -16), vector.new(16, ALTO, 16))
			levar(j, chegada(0, 0))
			j:set_look_horizontal(0)
			local branco = M.tela_branca(nome)
			branco(0.6)
		end
	end)
end

function D.voltar(jogador)
	local nome = jogador:get_player_name()
	local casa = core.string_to_pos(jogador:get_meta():get_string(CASA))
	if not casa or not D.dentro(jogador:get_pos()) then
		return false
	end
	preparar(casa, function()
		local j = core.get_player_by_name(nome)
		if j then
			levar(j, casa)
			local branco = M.tela_branca(nome)
			branco(0.6)
		end
	end)
	return true
end

core.register_entity(PORTAL, {
	initial_properties = {
		visual = "upright_sprite",
		visual_size = { x = 3.4, y = 3.4 },
		textures = { "manopla_infinito_portal.png", "manopla_infinito_portal.png" },
		spritediv = { x = 1, y = 8 },
		initial_sprite_basepos = { x = 0, y = 0 },
		use_texture_alpha = true,
		glow = 14,
		physical = false,
		pointable = false,
		static_save = false,
	},
	idade = 0,
	busca = 0,
	on_activate = function(self)
		self.object:set_sprite({ x = 0, y = 0 }, 8, 0.09, false)
		core.add_particlespawner({
			amount = 60,
			time = 0,
			attached = self.object,
			pos = { min = vector.new(-1.6, -1.6, 0), max = vector.new(1.6, 1.6, 0) },
			vel = { min = vector.new(-1, -0.5, -1), max = vector.new(1, 2, 1) },
			exptime = { min = 0.3, max = 0.9 },
			size = { min = 1, max = 2.5 },
			texture = "manopla_infinito_brilho.png^[multiply:#ffb347",
			glow = 14,
		})
	end,
	on_step = function(self, dt)
		self.idade = self.idade + dt
		self.busca = self.busca - dt
		if self.dura and self.idade > self.dura then
			self.object:remove()
			return
		end
		if self.busca > 0 then
			return
		end
		self.busca = 0.1
		local pos = self.object:get_pos()
		for _, jogador in ipairs(core.get_connected_players()) do
			local antes = viajou[jogador:get_player_name()] or 0
			local d = vector.offset(jogador:get_pos(), 0, 1, 0) - pos
			if math.abs(d.y) < 2 and math.hypot(d.x, d.z) < 1.4 and core.get_us_time() - antes > 4e6 then
				viajou[jogador:get_player_name()] = core.get_us_time()
				if D.dentro(pos) then
					D.voltar(jogador)
				else
					D.ir(jogador)
				end
			end
		end
	end,
})

-- Abre um portal no mundo normal. Devolve a função que fecha.
function D.abrir_portal(pos, yaw)
	local portal
	local fechado = false
	preparar(vector.new(0, CHAO, 0), function()
		if fechado then
			return
		end
		portal = core.add_entity(vector.offset(pos, 0, 1.7, 0), PORTAL)
		if portal then
			portal:set_yaw(yaw)
			portal:get_luaentity().dura = 120
			M.som("espaco", pos)
			M.explosao_de_luz(portal:get_pos(), "#ffb347", 80, 5)
		end
	end)
	return function()
		fechado = true
		if portal and portal:is_valid() then
			portal:remove()
		end
	end
end

-- Céu, criaturas e portal de volta, enquanto houver alguém na dimensão.
local visitantes = {}

local function nascer_criatura(jogador)
	local pos = jogador:get_pos()
	local perto = 0
	for _, obj in ipairs(core.get_objects_inside_radius(pos, 60)) do
		local ent = obj:get_luaentity()
		if ent and table.indexof(M.criaturas, ent.name) > 0 then
			perto = perto + 1
		end
	end
	if perto >= MAX_CRIATURAS then
		return
	end
	local angulo, dist = math.random() * 2 * math.pi, math.random(14, 34)
	local x = math.floor(pos.x + math.sin(angulo) * dist)
	local z = math.floor(pos.z + math.cos(angulo) * dist)
	-- A chegada é um lugar seguro: lá só nascem criaturas mansas.
	local mansas = math.hypot(x, z) < 18
	local dado = math.random(mansas and 5 or 1, 10)
	local id = dado <= 2 and "golem" or dado <= 4 and "rastejante" or dado <= 7 and "medusa" or "saltitante"
	for y = math.floor(pos.y) + 12, math.floor(pos.y) - 14, -1 do
		local aqui = vector.new(x, y, z)
		if core.get_node(aqui).name == "manopla_infinito:astral_grama" then
			if core.get_node(vector.offset(aqui, 0, 2, 0)).name == "air" then
				core.add_entity(vector.offset(aqui, 0, id == "medusa" and 3 or 0.6, 0), "manopla_infinito:" .. id)
			end
			return
		end
	end
end

local function garantir_portal()
	local centro = vector.new(0, CHAO, -7)
	for _, obj in ipairs(core.get_objects_inside_radius(centro, 12)) do
		local ent = obj:get_luaentity()
		if ent and ent.name == PORTAL then
			return
		end
	end
	if core.get_node(centro).name ~= "ignore" then
		core.add_entity(vector.offset(chegada(0, -7), 0, 1.2, 0), PORTAL)
	end
end

local relogio, nascimento = 0, 0
core.register_globalstep(function(dt)
	relogio = relogio + dt
	nascimento = nascimento + dt
	if relogio < 0.5 then
		return
	end
	relogio = 0
	local nascer = nascimento > 2
	if nascer then
		nascimento = 0
	end
	for _, jogador in ipairs(core.get_connected_players()) do
		local nome, pos = jogador:get_player_name(), jogador:get_pos()
		if D.dentro(pos) then
			if not visitantes[nome] then
				visitantes[nome] = true
				M.efeitos.ceu(jogador, {
					cor = "#1c1046",
					estrelas = { visible = true, day_opacity = 1, count = 2500, scale = 1.3, star_color = "#e6d8ffff" },
					luz = 0.55,
				})
			end
			if nascer then
				nascer_criatura(jogador)
			end
			if math.hypot(pos.x, pos.z) < 60 then
				garantir_portal()
			end
		elseif visitantes[nome] then
			if pos.y > LIMITE_BAIXO - 1000 and pos.y < LIMITE_BAIXO then
				M.avisar(jogador, "O vazio devolveu você.")
				levar(jogador, chegada(0, 0))
			else
				visitantes[nome] = nil
				M.efeitos.desligar(nome, "ceu")
			end
		end
	end
end)

core.register_on_leaveplayer(function(jogador)
	visitantes[jogador:get_player_name()] = nil
	viajou[jogador:get_player_name()] = nil
end)
