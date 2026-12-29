-- Dois jeitos de acabar com o mundo e começar outro: a incursão e o recomeço do universo.
local M = manopla_infinito
M.finais = {}

local TERRA = "manopla_infinito:terra"
local ocupado = {} -- quem já está vivendo um fim do mundo

core.register_entity(TERRA, {
	initial_properties = {
		visual = "mesh",
		mesh = "manopla_infinito_terra.obj",
		textures = { "manopla_infinito_terra.png" },
		visual_size = { x = 60, y = 60, z = 60 },
		glow = 10,
		physical = false,
		pointable = false,
		static_save = false,
		automatic_rotate = 0.12,
		backface_culling = false,
	},
	idade = 0,
	-- Se a cena for interrompida, ela não fica para sempre no céu.
	on_step = function(self, dt)
		self.idade = self.idade + dt
		if self.idade > 60 then
			self.object:remove()
		end
	end,
})

local function criaturas_soltas(pos, raio)
	local lista = {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, raio)) do
		local ent = obj:get_luaentity()
		if ent and (ent.is_mob or ent._cmi_is_mob) and not ent.tamed then
			lista[#lista + 1] = obj
		end
	end
	return lista
end

local function varrer(pos, raio)
	for _, obj in ipairs(criaturas_soltas(pos, raio)) do
		obj:remove()
	end
	for _, obj in ipairs(core.get_objects_inside_radius(pos, raio)) do
		local ent = obj:get_luaentity()
		if ent and ent.name == "__builtin:item" then
			obj:remove()
		end
	end
end

-- O terreno novo pode ter um morro onde o jogador estava.
local function pousar(jogador, pos)
	local function livre(p)
		local def = core.registered_nodes[core.get_node(p).name]
		return def and not def.walkable and def.liquidtype == "none"
	end
	local topo
	for dy = 60, -40, -1 do
		local p = vector.offset(pos, 0, dy, 0)
		if not livre(vector.offset(p, 0, -1, 0)) and livre(p) and livre(vector.offset(p, 0, 1, 0)) then
			topo = p
			break
		end
	end
	jogador:add_velocity(-jogador:get_velocity())
	jogador:set_pos(topo or pos)
end

-- A parte comum: guarda o mundo, faz a cena, apaga, recria e mostra o mundo novo.
-- cena(obra, agora) devolve false se o jogador saiu no meio.
local function acabar_com_o_mundo(jogador, cena, depois)
	local nome = jogador:get_player_name()
	if ocupado[nome] then
		return false
	end
	ocupado[nome] = true
	local centro = vector.round(jogador:get_pos())
	local hora = core.get_timeofday()
	local copia, apagar
	local limpezas = {}

	local function limpar()
		for _, f in ipairs(limpezas) do
			f()
		end
		limpezas = {}
		ocupado[nome] = nil
	end
	local function agora()
		return core.get_player_by_name(nome)
	end

	local feita = M.mundo.obra(nome, function(obra)
		obra.carregar(centro, 56, 72)
		local partes
		copia, partes = M.recomeco.guardar(obra, nome, centro)
		if not copia then
			if agora() then
				M.avisar(agora(), "Não consegui guardar uma cópia do mundo, então não mexi em nada.")
			end
			limpar()
			return
		end
		local bichos = {}
		for _, obj in ipairs(criaturas_soltas(centro, 60)) do
			bichos[#bichos + 1] = { nome = obj:get_luaentity().name, pos = obj:get_pos() }
		end
		cena(obra, agora, centro, limpezas)
		if not agora() then
			-- Saiu no meio: o mundo ainda está inteiro, então a cópia não serve mais.
			M.recomeco.esquecer(copia)
			limpar()
			return
		end
		apagar = M.tela_branca(nome)
		varrer(centro, 70)
		-- O jogo precisa de um instante para esquecer as criaturas antes de o terreno sumir.
		obra.esperar(0.5)
		M.recomeco.refazer(obra, centro, partes)
		obra.esperar(1.5)
		limpar()
		local j = agora()
		if j then
			pousar(j, centro)
			M.som("renascer", centro)
			apagar(2)
			apagar = nil
			depois(j, centro, bichos)
		end
	end)
	feita.reverter = function()
		limpar()
		core.set_timeofday(hora)
		if apagar then
			apagar(0.5)
		end
		if copia then
			M.recomeco.restaurar(nome, copia)
		end
		local j = agora()
		if j and vector.distance(j:get_pos(), centro) < 70 then
			-- O mundo antigo tinha esse lugar livre.
			j:set_pos(centro)
		end
	end
	return true
end

-- INCURSÃO: outra Terra ocupa o mesmo lugar que a nossa.
local DURA_INCURSAO = 15

function M.finais.incursao(jogador)
	return acabar_com_o_mundo(jogador, function(obra, agora, centro, limpezas)
		local j = agora()
		if not j then
			return
		end
		local dir = j:get_look_dir()
		dir = vector.normalize(vector.new(dir.x, 0, dir.z + 0.001))
		M.efeitos.ceu(j, { cor = "#4a0b10", luz = 0.45 })
		M.letreiro(j, "INCURSÃO", "#ff5040", 4)
		core.sound_play("manopla_infinito_incursao", { to_player = j:get_player_name(), gain = 1 }, true)
		local de = centro + dir * 48 + vector.new(0, 62, 0)
		local ate = centro + dir * 16 + vector.new(0, 24, 0)
		local terra = core.add_entity(de, TERRA)
		limpezas[#limpezas + 1] = function()
			if terra and terra:is_valid() then
				terra:remove()
			end
			local quem = agora()
			if quem then
				M.efeitos.desligar(quem:get_player_name(), "ceu")
				M.tremer(quem, 0)
			end
		end

		local inicio, raio_em, pedra_em, texto = core.get_us_time(), 4, 0, false
		while true do
			coroutine.yield()
			j = agora()
			local t = (core.get_us_time() - inicio) / 1e6
			if not j or t >= DURA_INCURSAO then
				return
			end
			local k = (t / DURA_INCURSAO) ^ 1.7
			local lugar, tamanho = de + (ate - de) * k, 7 + 19 * k
			if terra and terra:is_valid() then
				terra:move_to(lugar, true)
				terra:set_properties({ visual_size = vector.new(tamanho, tamanho, tamanho) * 10 })
			end
			M.tremer(j, 0.4 + 3 * k)
			if t > 6 and not texto then
				texto = true
				M.letreiro(j, "Duas Terras. Um só lugar.", "#ffb09a", 4)
			end
			-- Pedaços do chão sobem, puxados pela outra Terra.
			if t > pedra_em then
				pedra_em = t + 0.5
				for _ = 1, 4 do
					local x, z = centro.x + math.random(-22, 22), centro.z + math.random(-22, 22)
					local y = obra.chao(x, centro.y, z)
					local no = y and core.get_node(vector.new(x, y, z))
					if no and no.name ~= "ignore" then
						core.add_particlespawner({
							amount = 14,
							time = 1.5,
							pos = { min = vector.new(x - 1, y + 0.5, z - 1), max = vector.new(x + 1, y + 1, z + 1) },
							vel = { min = vector.new(-0.5, 2, -0.5), max = vector.new(0.5, 6, 0.5) },
							acc = vector.new(0, 2 + 5 * k, 0),
							exptime = { min = 2, max = 4 },
							size = { min = 3, max = 9 },
							node = no,
						})
					end
				end
			end
			-- Raios vermelhos entre os dois mundos.
			if t > raio_em then
				raio_em = t + 1.6 - 0.9 * k
				local x, z = centro.x + math.random(-18, 18), centro.z + math.random(-18, 18)
				local y = obra.chao(x, centro.y, z)
				if y then
					local alvo = vector.new(x, y + 0.5, z)
					M.raio(lugar + vector.direction(lugar, alvo) * tamanho, alvo, "#ff3020", 0.6)
					M.explosao_de_luz(alvo, "#ff5a30", 40, 6)
					M.som("raio", alvo)
				end
			end
		end
	end, function(j)
		M.letreiro(j, "O mundo renasceu", "#ffffff", 5)
	end)
end

-- RECOMEÇO: o tempo acelera até o fim do universo, e ele nasce de novo, quase igual.
local DURA_ACELERACAO = 15

local function correria()
	local rumo, troca = nil, 0
	local estado = {}
	local inicio = core.get_us_time()
	return function(obj, dt)
		troca = troca - dt
		if troca <= 0 then
			local a = math.random() * 2 * math.pi
			rumo, troca = vector.new(math.sin(a), 0, math.cos(a)), 0.3 + math.random() * 0.6
		end
		local t = (core.get_us_time() - inicio) / 1e6
		return M.andar(obj, rumo, 2 + t * 0.9, dt, estado)
	end
end

function M.finais.recomeco(jogador)
	return acabar_com_o_mundo(jogador, function(_, agora, centro, limpezas)
		local j = agora()
		if not j then
			return
		end
		local nome = j:get_player_name()
		local nuvens = j:get_clouds()
		M.letreiro(j, "O tempo está acelerando...", "#d8c8ff", 4)
		core.sound_play("manopla_infinito_acelera", { to_player = nome, gain = 1 }, true)
		limpezas[#limpezas + 1] = function()
			local quem = agora()
			if quem then
				quem:set_clouds(nuvens)
				M.efeitos.desligar(nome, "ceu")
				M.efeitos.desligar(nome, "gravidade")
			end
		end
		local bichos = criaturas_soltas(centro, 45)
		for _, obj in ipairs(bichos) do
			M.paralisar(obj, 40, { controlador = correria() })
		end

		local inicio, antes = core.get_us_time(), core.get_us_time()
		local hora, proximo, sumidos, fim_do_tempo = core.get_timeofday(), 0, 0, false
		while true do
			coroutine.yield()
			j = agora()
			local us = core.get_us_time()
			local t, dt = (us - inicio) / 1e6, (us - antes) / 1e6
			antes = us
			if not j or t >= DURA_ACELERACAO then
				return
			end
			if t < 9.5 then
				-- Os dias passam cada vez mais rápido. Nunca mais de um por
				-- segundo e pouco, para a tela não ficar piscando.
				hora = (hora + dt * (0.03 + 0.62 * (t / 9.5) ^ 2)) % 1
				if t > proximo then
					proximo = t + 0.08
					core.set_timeofday(hora)
					j:set_clouds({ speed = { x = 20 + t * 30, z = 10 + t * 12 } })
				end
			elseif not fim_do_tempo then
				fim_do_tempo = true
				core.set_timeofday(0.5)
				M.letreiro(j, "O universo chegou ao fim", "#ffffff", 4)
				M.efeitos.ceu(j, {
					cor = "#1a1060",
					estrelas = { visible = true, day_opacity = 1, count = 4000, scale = 1.2, star_color = "#ffffffff" },
					luz = 0.7,
				})
				M.efeitos.gravidade(j, 0.02)
				j:add_velocity(vector.new(0, 3.2, 0))
				core.add_particlespawner({
					amount = 1400,
					time = DURA_ACELERACAO - 9.5,
					attached = j,
					pos = { min = vector.new(-14, -12, -14), max = vector.new(14, 0, 14) },
					vel = { min = vector.new(0, 18, 0), max = vector.new(0, 34, 0) },
					exptime = { min = 0.6, max = 1.2 },
					size = { min = 1, max = 3 },
					texture = "manopla_infinito_brilho.png^[multiply:#cfd8ff",
					glow = 14,
				})
			end
			-- As criaturas envelhecem e viram pó, uma por uma.
			local devem = math.floor(#bichos * math.max(0, math.min(1, (t - 5) / 6)))
			while sumidos < devem do
				sumidos = sumidos + 1
				M.virar_po(bichos[sumidos])
			end
		end
	end, function(j, centro, bichos)
		core.set_timeofday(0.24)
		M.letreiro(j, "Um novo universo. Quase igual...", "#d8c8ff", 5)
		-- Cada criatura volta no mesmo lugar, mas como outra espécie.
		local especies = M.palavras.todas_as_criaturas()
		for _, bicho in ipairs(bichos) do
			local outra = especies[math.random(#especies)]
			if outra == bicho.nome then
				outra = especies[table.indexof(especies, outra) % #especies + 1]
			end
			if vector.distance(bicho.pos, centro) > 3 then
				M.invocar(outra, vector.round(bicho.pos))
			end
		end
	end)
end

core.register_on_leaveplayer(function(jogador)
	ocupado[jogador:get_player_name()] = nil
end)
