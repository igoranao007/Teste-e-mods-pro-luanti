-- As seis joias e o estalo.
-- Cada função usar(jogador) devolve true se o poder foi mesmo gasto.
local M = manopla_infinito

M.joias = {}
M.ordem = { "poder", "espaco", "realidade", "mente", "tempo", "alma" }

-- PODER: energia pura. Raio que explode e joga todos para longe.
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
	resumo = "Raio de energia que explode e joga todos para longe.",
	usar = function(jogador)
		local ponto, alvo = M.mirar(jogador, 40)
		M.raio(M.mao(jogador), ponto, "#b44cff")
		if alvo then
			M.ferir(alvo, jogador, 7)
		end
		M.explodir(jogador, ponto, 7, 4, "#b44cff")
		if core.settings:get_bool("manopla_infinito_quebrar_blocos", false) then
			quebrar_blocos(ponto, jogador)
		end
		return true
	end,
}

-- ESPAÇO: mirando num bloco, teleporta. Mirando numa criatura, agarra; de novo, arremessa.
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

local agarrado = {}

local function arremessar(jogador, obj)
	M.explosao_de_luz(obj:get_pos(), "#3d8bff", 30, 3)
	M.som("espaco", jogador:get_pos())
	M.ferir(obj, jogador, 8)
	-- O golpe pode ter derrotado a criatura.
	if M.vivo(obj) then
		M.lancar(obj, jogador:get_look_dir() * 24 + vector.new(0, 4, 0))
	end
end

local function agarrar(jogador, obj)
	local nome = jogador:get_player_name()
	agarrado[nome] = obj
	M.paralisar(obj, 10, {
		imune = true,
		controlador = function()
			local dono = core.get_player_by_name(nome)
			if not dono or agarrado[nome] ~= obj then
				return nil
			end
			return (M.olhos(dono) + dono:get_look_dir() * 5 - obj:get_pos()) * 6
		end,
		ao_soltar = function()
			if agarrado[nome] == obj then
				agarrado[nome] = nil
			end
		end,
	})
end

M.joias.espaco = {
	nome = "Joia do Espaço",
	cor = "#3d8bff",
	espera = 1,
	resumo = "Num bloco: teleporta. Numa criatura: agarra no ar, e de novo arremessa.",
	usar = function(jogador)
		local nome = jogador:get_player_name()
		local preso = agarrado[nome]
		agarrado[nome] = nil
		if preso and preso:is_valid() then
			arremessar(jogador, preso)
			return true
		end
		local ponto, alvo, bloco = M.mirar(jogador, 60)
		if alvo and not alvo:is_player() then
			agarrar(jogador, alvo)
			M.raio(M.mao(jogador), ponto, "#3d8bff")
			M.som("espaco", ponto)
			return true
		end
		local destino = bloco and achar_vaga(bloco.above)
		if not destino then
			M.avisar(jogador, "Mire numa criatura ou num bloco com espaço livre.")
			return false
		end
		M.explosao_de_luz(vector.offset(jogador:get_pos(), 0, 1, 0), "#3d8bff", 50, 2)
		jogador:add_velocity(-jogador:get_velocity())
		jogador:set_pos(destino)
		M.explosao_de_luz(vector.offset(destino, 0, 1, 0), "#3d8bff", 50, 2)
		M.som("espaco", destino)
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

local function virar_blocos(jogador, alvo)
	M.soltar(alvo)
	local desfazer = M.disfarcar(alvo, "blocos")
	M.paralisar(alvo, 8, { ao_soltar = desfazer })
	M.explosao_de_luz(alvo:get_pos(), "#ff3b3b", 40, 3)
	M.raio(M.mao(jogador), alvo:get_pos(), "#ff3b3b")
	M.som("realidade", alvo:get_pos())
end

local function abrir_passagem(jogador, ponto)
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
	M.som("realidade", ponto)
	return true
end

M.joias.realidade = {
	nome = "Joia da Realidade",
	cor = "#ff3b3b",
	espera = 5,
	resumo = "Numa parede: abre uma passagem. Numa criatura: vira uma pilha de blocos.",
	usar = function(jogador)
		local _, alvo = M.mirar(jogador, 25)
		if alvo and not alvo:is_player() then
			virar_blocos(jogador, alvo)
			return true
		end
		local ponto, _, bloco = M.mirar(jogador, 12, true)
		if not bloco then
			M.avisar(jogador, "Mire numa criatura, ou numa parede de perto.")
			return false
		end
		return abrir_passagem(jogador, ponto)
	end,
}

-- MENTE: a criatura passa a lutar por você.
local DURACAO_MENTE = 20

local function inimigo_mais_perto(obj)
	local pos = obj:get_pos()
	local melhor, menor
	for _, outro in ipairs(core.get_objects_inside_radius(pos, 16)) do
		local ent = outro ~= obj and not M.aliados[outro] and outro:get_luaentity()
		if ent and ent.type == "monster" and (ent.is_mob or ent._cmi_is_mob) and M.vivo(outro) then
			local dist = vector.distance(pos, outro:get_pos())
			if not menor or dist < menor then
				melhor, menor = outro, dist
			end
		end
	end
	return melhor
end

local function animar(obj, estado, nome)
	if estado.anim == nome then
		return
	end
	estado.anim = nome
	local ent = obj:get_luaentity()
	local quadros = type(ent.animation) == "table" and ent.animation
	if quadros and quadros[nome .. "_start"] and quadros[nome .. "_end"] then
		obj:set_animation({ x = quadros[nome .. "_start"], y = quadros[nome .. "_end"] }, quadros.speed_normal or 25, 0.1)
	end
end

local function lutar_por(nome)
	local estado = { busca = 0, golpe = 0 }
	return function(obj, dt)
		local dono = core.get_player_by_name(nome)
		if not dono or not M.vivo(obj) then
			return nil
		end
		estado.busca = estado.busca - dt
		estado.golpe = estado.golpe - dt
		if estado.busca <= 0 or (estado.alvo and not M.vivo(estado.alvo)) then
			estado.busca = 0.5
			estado.alvo = inimigo_mais_perto(obj)
		end
		local destino = estado.alvo and estado.alvo:get_pos() or dono:get_pos()
		local rumo = destino - obj:get_pos()
		rumo.y = 0
		local dist = rumo:length()
		if dist > (estado.alvo and 1.8 or 4) then
			animar(obj, estado, "walk")
			return M.andar(obj, rumo / dist, 4.5, dt, estado)
		end
		if estado.alvo then
			animar(obj, estado, "punch")
			if estado.golpe <= 0 then
				estado.golpe = 0.8
				M.ferir(estado.alvo, obj, 5)
				M.explosao_de_luz(destino, "#ffd21f", 8, 2)
			end
		else
			animar(obj, estado, "stand")
		end
		return M.andar(obj, nil, 0, dt, estado)
	end
end

-- Faz a criatura lutar pelo jogador durante um tempo.
function M.dominar(alvo, jogador, segundos)
	local nome = jogador:get_player_name()
	M.paralisar(alvo, segundos, {
		controlador = lutar_por(nome),
		ao_soltar = function(obj)
			M.aliados[obj] = nil
		end,
	})
	M.aliados[alvo] = nome
	local topo = alvo:get_properties().collisionbox[5]
	core.add_particlespawner({
		amount = segundos * 12,
		time = segundos,
		attached = alvo,
		pos = { min = vector.new(-0.4, topo + 0.2, -0.4), max = vector.new(0.4, topo + 0.6, 0.4) },
		vel = { min = vector.new(-0.2, 0.2, -0.2), max = vector.new(0.2, 0.7, 0.2) },
		exptime = 0.7,
		size = { min = 1.5, max = 3 },
		texture = "manopla_infinito_brilho.png^[multiply:#ffd21f",
		glow = 14,
	})
end

M.joias.mente = {
	nome = "Joia da Mente",
	cor = "#ffd21f",
	espera = 6,
	resumo = "Controla uma criatura por 20 segundos. Ela luta por você!",
	usar = function(jogador)
		local ponto, alvo = M.mirar(jogador, 30)
		if not alvo or alvo:is_player() then
			M.avisar(jogador, "Mire numa criatura.")
			return false
		end
		M.dominar(alvo, jogador, DURACAO_MENTE)
		M.raio(M.mao(jogador), ponto, "#ffd21f")
		M.som("mente", ponto)
		M.avisar(jogador, "Essa criatura agora luta por você.")
		return true
	end,
}

-- TEMPO: para tudo em volta (veja tempo.lua). Usar de novo volta no tempo.
local parando = {}

M.joias.tempo = {
	nome = "Joia do Tempo",
	cor = "#35e06a",
	espera = 20,
	resumo = "Para tudo por 8 segundos. Use de novo para voltar 6 segundos no tempo.",
	usar = function(jogador)
		local nome = jogador:get_player_name()
		local pos = jogador:get_pos()
		if parando[nome] then
			if parando[nome] == "voltou" or not M.voltar_no_tempo(jogador) then
				return false
			end
			parando[nome] = "voltou"
			M.som("tempo", jogador:get_pos())
			M.avisar(jogador, "Você voltou no tempo!")
			return false
		end
		parando[nome] = "parou"
		M.parar_tempo(pos, nome, function()
			parando[nome] = nil
			M.iniciar_recarga(nome, "tempo", M.joias.tempo.espera)
		end)
		M.explosao_de_luz(vector.offset(pos, 0, 1, 0), "#35e06a", 120, 12)
		M.som("tempo", pos)
		M.avisar(jogador, "O tempo parou! Use de novo para voltar no tempo.")
		return false
	end,
}

-- ALMA: arranca a alma aos poucos, em quatro pulsos.
local function pulso_da_alma(nome, alvos, restam)
	local jogador = core.get_player_by_name(nome)
	if not jogador or jogador:get_hp() <= 0 then
		return
	end
	local peito = vector.offset(jogador:get_pos(), 0, 1, 0)
	local cura = 0
	for _, obj in ipairs(alvos) do
		if M.eh_alvo(obj, jogador) and vector.distance(peito, obj:get_pos()) < 14 then
			local corpo = vector.offset(obj:get_pos(), 0, 0.5, 0)
			M.raio(corpo, M.mao(jogador), "#ff8a1f", 0.45)
			M.explosao_de_luz(corpo, "#ff8a1f", 10, 1)
			M.ferir(obj, jogador, 3)
			cura = cura + 1
		end
	end
	if cura == 0 then
		return
	end
	jogador:set_hp(math.min(jogador:get_properties().hp_max, jogador:get_hp() + math.min(cura, 3)))
	if restam > 1 then
		core.after(0.6, pulso_da_alma, nome, alvos, restam - 1)
	end
end

M.joias.alma = {
	nome = "Joia da Alma",
	cor = "#ff8a1f",
	espera = 6,
	resumo = "Puxa a alma das criaturas próximas e cura você aos poucos.",
	usar = function(jogador)
		local pos = vector.offset(jogador:get_pos(), 0, 1, 0)
		local alvos = M.alvos_perto(pos, 10, jogador)
		if #alvos == 0 then
			M.avisar(jogador, "Chegue mais perto de uma criatura.")
			return false
		end
		M.som("alma", pos)
		pulso_da_alma(jogador:get_player_name(), alvos, 4)
		return true
	end,
}

-- ESTALO: metade das criaturas em volta vira pó, uma por uma. Nunca atinge jogadores.
local function clarao(nome)
	local jogador = core.get_player_by_name(nome)
	if not jogador then
		return
	end
	local function imagem(opacidade)
		return "manopla_infinito_branco.png^[opacity:" .. opacidade
	end
	local id = jogador:hud_add({
		type = "image",
		position = { x = 0.5, y = 0.5 },
		scale = { x = -100, y = -100 },
		text = imagem(255),
		z_index = 900,
	})
	local passos = 8
	for i = 1, passos do
		core.after(0.1 + i * 0.07, function()
			local j = core.get_player_by_name(nome)
			if not j then
				return
			end
			if i == passos then
				j:hud_remove(id)
			else
				j:hud_change(id, "text", imagem(math.floor(255 * (1 - i / passos))))
			end
		end)
	end
end

function M.virar_po(obj)
	if not obj:is_valid() then
		return
	end
	local pos = obj:get_pos()
	local caixa = obj:get_properties().collisionbox
	core.add_particlespawner({
		amount = 140,
		time = 0.9,
		pos = {
			min = vector.offset(pos, caixa[1], caixa[2], caixa[3]),
			max = vector.offset(pos, caixa[4], caixa[5], caixa[6]),
		},
		vel = { min = vector.new(0.4, 0.4, -0.5), max = vector.new(2.2, 1.8, 0.5) },
		exptime = { min = 1, max = 2.8 },
		size = { min = 1, max = 3 },
		texture = "manopla_infinito_brilho.png^[multiply:#6b5a4a",
	})
	core.after(0.5, function()
		if obj:is_valid() then
			M.soltar(obj)
			obj:remove()
		end
	end)
end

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
		local nome = jogador:get_player_name()
		M.som("estalo", pos)
		core.after(0.25, clarao, nome)
		table.shuffle(alvos)
		local metade = math.ceil(#alvos / 2)
		for i = 1, metade do
			M.paralisar(alvos[i], 6)
			core.after(1 + 2.2 * (i - 1) / metade, M.virar_po, alvos[i])
		end
		-- Usar todas as joias de uma vez machuca, mas nunca derrota você.
		local vida = jogador:get_hp()
		if vida > 1 then
			jogador:set_hp(math.max(1, vida - 4))
		end
		M.avisar(jogador, metade .. " de " .. #alvos .. " criatura(s) viraram pó.")
		return true
	end,
}

-- Poderes que precisam das seis joias.
M.especiais = {
	estalo = M.estalo,
	desejo = {
		nome = "DESEJO",
		cor = "#ffd45e",
		espera = 0,
		resumo = "Escreva o que você quer, e o mundo obedece.",
		usar = function(jogador)
			M.abrir_desejo(jogador)
			return false
		end,
	},
}

core.register_on_leaveplayer(function(jogador)
	agarrado[jogador:get_player_name()] = nil
end)
