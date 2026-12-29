-- As seis joias e o estalo.
-- Cada função usar(jogador) devolve true se o poder foi mesmo gasto.
local M = manopla_infinito

M.joias = {}
M.ordem = { "poder", "espaco", "realidade", "mente", "tempo", "alma" }

-- PODER: raio que explode.
local function quebrar_blocos(pos, jogador)
	local nome = jogador:get_player_name()
	local centro = vector.round(pos)
	for p in M.cubo(centro, 1) do
		local no = core.get_node(p)
		if no.name ~= "air" and no.name ~= "ignore" and not core.is_protected(p, nome) then
			core.node_dig(p, no, jogador)
		end
	end
end

M.joias.poder = {
	nome = "Joia do Poder",
	cor = "#b44cff",
	espera = 1.5,
	resumo = "Dispara um raio que explode e fere tudo em volta.",
	usar = function(jogador)
		local ponto, alvo = M.mirar(jogador, 40)
		M.raio(M.mao(jogador), ponto, "#b44cff")
		M.explosao_de_luz(ponto, "#b44cff", 90, 6)
		M.som("disparo", ponto)
		if alvo then
			M.ferir(alvo, jogador, 14)
		end
		for _, obj in ipairs(M.alvos_perto(ponto, 3.5, jogador)) do
			if obj ~= alvo then
				M.ferir(obj, jogador, 7)
			end
		end
		if core.settings:get_bool("manopla_infinito_quebrar_blocos", false) then
			quebrar_blocos(ponto, jogador)
		end
		return true
	end,
}

-- ESPAÇO: teleporte para onde está olhando.
local function livre(pos)
	local def = core.registered_nodes[core.get_node(pos).name]
	return def and not def.walkable and (def.damage_per_second or 0) <= 0
end

local function achar_vaga(pos)
	for _, dy in ipairs({ 0, -1, 1 }) do
		local p = vector.offset(pos, 0, dy, 0)
		if livre(p) and livre(vector.offset(p, 0, 1, 0)) then
			return vector.offset(p, 0, -0.5, 0)
		end
	end
end

M.joias.espaco = {
	nome = "Joia do Espaço",
	cor = "#3d8bff",
	espera = 2,
	resumo = "Teleporta você para o bloco que está mirando (até 60 blocos).",
	usar = function(jogador)
		local _, _, bloco = M.mirar(jogador, 60, true)
		local destino = bloco and achar_vaga(bloco.above)
		if not destino then
			M.avisar(jogador, "Mire num bloco com espaço livre para se teleportar.")
			return false
		end
		local origem = jogador:get_pos()
		M.explosao_de_luz(vector.offset(origem, 0, 1, 0), "#3d8bff", 50, 2)
		jogador:add_velocity(-jogador:get_velocity())
		jogador:set_pos(destino)
		M.explosao_de_luz(vector.offset(destino, 0, 1, 0), "#3d8bff", 50, 2)
		M.som("teleporte", destino)
		return true
	end,
}

-- REALIDADE: blocos sólidos viram ilusão por alguns segundos.
-- O bloco original fica guardado no próprio mapa, então volta mesmo se o jogo fechar.
local DURACAO_ILUSAO = 8
local ILUSAO = "manopla_infinito:ilusao"

core.register_node(ILUSAO, {
	description = "Ilusão",
	drawtype = "glasslike",
	tiles = { "manopla_infinito_ilusao.png" },
	use_texture_alpha = "blend",
	paramtype = "light",
	sunlight_propagates = true,
	light_source = 5,
	walkable = false,
	pointable = false,
	diggable = false,
	drop = "",
	groups = { not_in_creative_inventory = 1, unmovable_by_piston = 1 },
	on_blast = function() end,
	on_timer = function(pos)
		-- Não prende quem ainda está passando.
		for _, obj in ipairs(core.get_objects_inside_radius(pos, 1.6)) do
			if obj:is_player() then
				core.get_node_timer(pos):start(1)
				return
			end
		end
		local meta = core.get_meta(pos)
		local original = meta:get_string("original")
		local param2 = meta:get_int("param2")
		meta:from_table(nil)
		core.swap_node(pos, { name = original ~= "" and original or "air", param2 = param2 })
	end,
})

local function pode_virar_ilusao(pos, nome_jogador)
	local no = core.get_node(pos)
	local def = core.registered_nodes[no.name]
	if not def or not def.walkable or def.diggable == false or def.on_construct or def.on_timer then
		return false
	end
	if core.get_item_group(no.name, "unbreakable") > 0 or (def._mcl_hardness or 0) < 0 then
		return false
	end
	if core.is_protected(pos, nome_jogador) then
		return false
	end
	-- Baús, fornalhas e placas guardam dados: não mexe neles.
	local dados = core.get_meta(pos):to_table()
	return not dados or (next(dados.fields) == nil and next(dados.inventory) == nil), no
end

M.joias.realidade = {
	nome = "Joia da Realidade",
	cor = "#ff3b3b",
	espera = 5,
	resumo = "Transforma a parede em ilusão por 8 segundos. Dá para atravessar!",
	usar = function(jogador)
		local ponto, _, bloco = M.mirar(jogador, 12, true)
		if not bloco then
			M.avisar(jogador, "Mire numa parede ou no chão, de perto.")
			return false
		end
		local nome = jogador:get_player_name()
		local dir = jogador:get_look_dir()
		-- Olhando quase reto, abre uma porta 3x3 na altura dos pés.
		local pes = math.floor(jogador:get_pos().y + 0.6)
		if math.abs(dir.y) < 0.5 and ponto.y > pes - 0.5 and ponto.y < pes + 2.5 then
			ponto = vector.new(ponto.x, pes + 1, ponto.z)
			dir = vector.normalize(vector.new(dir.x, 0, dir.z))
		end
		local mudou = 0
		for passo = 0, 6 do
			local centro = vector.round(ponto + dir * passo)
			for p in M.cubo(centro, 1) do
				local pode, no = pode_virar_ilusao(p, nome)
				if pode then
					core.swap_node(p, { name = ILUSAO })
					local meta = core.get_meta(p)
					meta:set_string("original", no.name)
					meta:set_int("param2", no.param2)
					core.get_node_timer(p):start(DURACAO_ILUSAO)
					mudou = mudou + 1
				end
			end
		end
		if mudou == 0 then
			M.avisar(jogador, "Esse bloco resiste à Joia da Realidade.")
			return false
		end
		M.explosao_de_luz(ponto, "#ff3b3b", 50, 3)
		M.som("teleporte", ponto)
		return true
	end,
}

-- MENTE: agarra uma criatura no ar; usar de novo arremessa.
local agarrado = {}

local function arremessar(jogador, obj)
	local dir = jogador:get_look_dir()
	M.explosao_de_luz(obj:get_pos(), "#ffd21f", 30, 3)
	M.ferir(obj, jogador, 8)
	-- O golpe pode ter derrotado a criatura.
	if obj:is_valid() then
		M.lancar(obj, dir * 24 + vector.new(0, 4, 0))
	end
	M.som("disparo", jogador:get_pos())
end

M.joias.mente = {
	nome = "Joia da Mente",
	cor = "#ffd21f",
	espera = 1,
	resumo = "Levanta uma criatura com a mente. Use de novo para arremessar.",
	usar = function(jogador)
		local nome = jogador:get_player_name()
		local preso = agarrado[nome]
		agarrado[nome] = nil
		if preso and preso:is_valid() then
			arremessar(jogador, preso)
			return true
		end
		local ponto, alvo = M.mirar(jogador, 25)
		if not alvo or alvo:is_player() then
			M.avisar(jogador, "Mire numa criatura.")
			return false
		end
		agarrado[nome] = alvo
		M.paralisar(alvo, 10, function(obj)
			local dono = core.get_player_by_name(nome)
			if not dono or agarrado[nome] ~= obj then
				return nil
			end
			local destino = M.olhos(dono) + dono:get_look_dir() * 5
			return (destino - obj:get_pos()) * 6
		end)
		M.raio(M.mao(jogador), ponto, "#ffd21f")
		M.som("teleporte", ponto)
		return true
	end,
}

-- TEMPO: para tudo em volta (veja tempo.lua).
M.joias.tempo = {
	nome = "Joia do Tempo",
	cor = "#35e06a",
	espera = 20,
	resumo = "Para o tempo por 8 segundos. Tudo em volta congela, menos você.",
	usar = function(jogador)
		local pos = jogador:get_pos()
		M.parar_tempo(pos, jogador:get_player_name())
		M.explosao_de_luz(vector.offset(pos, 0, 1, 0), "#35e06a", 120, 12)
		M.som("teleporte", pos)
		M.avisar(jogador, "O tempo parou!")
		return true
	end,
}

-- ALMA: rouba vida.
M.joias.alma = {
	nome = "Joia da Alma",
	cor = "#ff8a1f",
	espera = 4,
	resumo = "Rouba a vida das criaturas próximas e cura você.",
	usar = function(jogador)
		local pos = vector.offset(jogador:get_pos(), 0, 1, 0)
		local alvos = M.alvos_perto(pos, 8, jogador)
		if #alvos == 0 then
			M.avisar(jogador, "Chegue mais perto de uma criatura.")
			return false
		end
		for _, obj in ipairs(alvos) do
			M.raio(vector.offset(obj:get_pos(), 0, 0.5, 0), pos, "#ff8a1f")
			M.ferir(obj, jogador, 5)
		end
		local vida = jogador:get_hp()
		if vida > 0 then
			local maxima = jogador:get_properties().hp_max
			jogador:set_hp(math.min(maxima, vida + 3 * #alvos))
		end
		M.som("disparo", pos)
		return true
	end,
}

-- ESTALO: metade das criaturas em volta vira pó. Nunca atinge jogadores.
M.estalo = {
	nome = "ESTALO",
	cor = "#ffffff",
	espera = 60,
	resumo = "Metade das criaturas em volta vira pó. Custa 4 de vida.",
	usar = function(jogador)
		local pos = jogador:get_pos()
		local alvos = M.alvos_perto(pos, 40, jogador, true)
		if #alvos == 0 then
			M.avisar(jogador, "Não há criaturas por perto.")
			return false
		end
		table.shuffle(alvos)
		local metade = math.ceil(#alvos / 2)
		for i = 1, metade do
			local obj = alvos[i]
			M.soltar(obj)
			core.add_particlespawner({
				amount = 80,
				time = 0.6,
				pos = { min = vector.offset(obj:get_pos(), -0.5, -0.5, -0.5), max = vector.offset(obj:get_pos(), 0.5, 1.5, 0.5) },
				vel = { min = vector.new(0.5, 0.3, -0.5), max = vector.new(2, 1.5, 0.5) },
				exptime = { min = 1, max = 2.5 },
				size = { min = 1, max = 3 },
				texture = "manopla_infinito_brilho.png^[multiply:#6b5a4a",
			})
			obj:remove()
		end
		local vida = jogador:get_hp()
		if vida > 1 then
			jogador:set_hp(math.max(1, vida - 4))
		end
		M.som("estalo", pos)
		M.avisar(jogador, metade .. " de " .. #alvos .. " criatura(s) viraram pó.")
		return true
	end,
}

core.register_on_leaveplayer(function(jogador)
	agarrado[jogador:get_player_name()] = nil
end)
