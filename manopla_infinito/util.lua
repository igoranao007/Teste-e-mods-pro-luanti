-- Funções usadas por todos os poderes.
local M = manopla_infinito

-- Criaturas controladas pela Joia da Mente: [objeto] = nome do dono.
M.aliados = {}

function M.avisar(jogador, texto)
	core.chat_send_player(jogador:get_player_name(), core.colorize("#ffd45e", "[Manopla] ") .. texto)
end

function M.som(nome, pos)
	core.sound_play("manopla_infinito_" .. nome, { pos = pos, gain = 0.7, max_hear_distance = 32 }, true)
end

function M.olhos(jogador)
	local pos = jogador:get_pos()
	pos.y = pos.y + jogador:get_properties().eye_height
	return pos
end

-- Ponto de onde saem os raios: a mão, um pouco à direita e abaixo dos olhos.
function M.mao(jogador)
	local dir = jogador:get_look_dir()
	local direita = vector.new(dir.z, 0, -dir.x)
	return M.olhos(jogador) + dir * 1.2 + direita * 0.5 + vector.new(0, -0.35, 0)
end

-- Diz se um objeto é uma criatura viva que a manopla pode atingir.
-- Bichos domesticados pelo próprio jogador ficam protegidos.
function M.eh_alvo(obj, jogador)
	if not obj or not obj:is_valid() or obj == jogador then
		return false
	end
	if obj:is_player() then
		return core.settings:get_bool("enable_pvp", true) and obj:get_hp() > 0
	end
	local ent = obj:get_luaentity()
	if not ent or not (ent.is_mob or ent._cmi_is_mob) then
		return false
	end
	if ent.health and ent.health <= 0 then
		return false
	end
	local nome = jogador:get_player_name()
	return M.aliados[obj] ~= nome and not (ent.tamed and ent.owner == nome)
end

function M.alvos_perto(pos, raio, jogador, so_criaturas)
	local lista = {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, raio)) do
		if M.eh_alvo(obj, jogador) and not (so_criaturas and obj:is_player()) then
			lista[#lista + 1] = obj
		end
	end
	return lista
end

-- Olha em linha reta. Devolve o ponto final, a criatura e o bloco atingidos.
-- Com so_blocos, criaturas na frente não atrapalham a mira.
function M.mirar(jogador, alcance, so_blocos)
	local inicio = M.olhos(jogador)
	local fim = inicio + jogador:get_look_dir() * alcance
	for alvo in core.raycast(inicio, fim, not so_blocos, false) do
		if alvo.type == "object" then
			if M.eh_alvo(alvo.ref, jogador) then
				return alvo.intersection_point, alvo.ref, nil
			end
		else
			local def = core.registered_nodes[core.get_node(alvo.under).name]
			if not def or def.walkable then
				return alvo.intersection_point, nil, alvo
			end
		end
	end
	return fim, nil, nil
end

-- Quem bate pode ser um jogador ou uma criatura aliada.
function M.ferir(obj, atacante, dano)
	if not obj:is_valid() then
		return
	end
	local dir = vector.direction(atacante:get_pos(), obj:get_pos())
	obj:punch(atacante, 1, { full_punch_interval = 1, damage_groups = { fleshy = dano } }, dir)
end

function M.raio(de, ate, cor, duracao)
	local dist = vector.distance(de, ate)
	local dir = vector.direction(de, ate)
	for i = 1, math.min(math.floor(dist * 3), 120) do
		core.add_particle({
			pos = de + dir * (i / 3),
			expirationtime = duracao or 0.35,
			size = 3,
			texture = "manopla_infinito_brilho.png^[multiply:" .. cor,
			glow = 14,
		})
	end
end

function M.explosao_de_luz(pos, cor, quantidade, forca)
	core.add_particlespawner({
		amount = quantidade,
		time = 0.15,
		pos = { min = vector.offset(pos, -0.4, -0.4, -0.4), max = vector.offset(pos, 0.4, 0.4, 0.4) },
		vel = { min = vector.new(-forca, -forca, -forca), max = vector.new(forca, forca, forca) },
		exptime = { min = 0.4, max = 1 },
		size = { min = 3, max = 8 },
		texture = "manopla_infinito_brilho.png^[multiply:" .. cor,
		glow = 14,
	})
end

function M.vivo(obj)
	if not obj:is_valid() then
		return false
	end
	local ent = obj:get_luaentity()
	return ent ~= nil and not (ent.health and ent.health <= 0)
end

-- Explosão que fere e joga as criaturas para longe.
function M.explodir(jogador, ponto, dano, raio, cor)
	M.explosao_de_luz(ponto, cor, 90, 6)
	M.som("poder", ponto)
	for _, obj in ipairs(M.alvos_perto(ponto, raio, jogador)) do
		M.ferir(obj, jogador, dano)
		if obj:is_player() then
			obj:add_velocity(vector.direction(ponto, obj:get_pos()) * 6)
		elseif M.vivo(obj) then
			local fora = obj:get_pos() - ponto
			fora.y = 0
			M.lancar(obj, vector.normalize(fora) * 8 + vector.new(0, 6, 0))
		end
	end
end

-- Paralisia: base de quase todos os poderes.
-- Troca o on_step só daquele objeto, e devolve o original ao soltar.
local parados = {}

function M.esta_parado(obj)
	return parados[obj] ~= nil
end

-- opcoes.controlador(obj, dt): devolve a velocidade a cada passo, ou nil para soltar.
-- opcoes.ao_soltar(obj): chamada quando a criatura volta a si.
-- opcoes.imune: continua se mexendo mesmo com o tempo parado.
function M.paralisar(obj, segundos, opcoes)
	local ent = obj:get_luaentity()
	if not ent then
		return false
	end
	opcoes = opcoes or {}
	local p = parados[obj]
	if p then
		if p.ao_soltar then
			p.ao_soltar(obj)
		end
	else
		p = {
			vel = obj:get_velocity(),
			acel = obj:get_acceleration(),
			on_step = rawget(ent, "on_step"),
			quadros = select(2, obj:get_animation()),
		}
		parados[obj] = p
		ent.on_step = function() end
	end
	obj:set_animation_frame_speed(0)
	p.ate = core.get_us_time() + segundos * 1e6
	p.controlador = opcoes.controlador
	p.ao_soltar = opcoes.ao_soltar
	p.imune = opcoes.imune
	obj:set_acceleration(vector.zero())
	obj:set_velocity(vector.zero())
	return true
end

function M.soltar(obj, velocidade)
	local p = parados[obj]
	parados[obj] = nil
	if not p or not obj:is_valid() then
		return
	end
	if p.ao_soltar then
		p.ao_soltar(obj)
	end
	local ent = obj:get_luaentity()
	if ent then
		ent.on_step = p.on_step
		-- Sem isso, o jogo cobra dano pela queda que ela fez carregada.
		if ent.old_y then
			ent.old_y = obj:get_pos().y
		end
		if ent.ao_voltar then
			ent:ao_voltar()
		end
	end
	obj:set_acceleration(p.acel)
	obj:set_velocity(velocidade or p.vel)
	obj:set_animation_frame_speed(p.quadros or 15)
end

-- Faz uma criatura controlada andar, com gravidade e pulo em degraus.
function M.andar(obj, direcao, rapidez, dt, estado)
	local vel = obj:get_velocity()
	if obj:get_luaentity().voa then
		if not direcao then
			return vector.zero()
		end
		obj:set_yaw(core.dir_to_yaw(direcao))
		return direcao * rapidez
	end
	local queda = vel.y - 9.81 * dt
	if direcao then
		local plano = math.sqrt(vel.x * vel.x + vel.z * vel.z)
		estado.preso = plano < rapidez * 0.3 and (estado.preso or 0) + dt or 0
		if estado.preso > 0.25 and math.abs(vel.y) < 0.5 then
			-- Só pula se for um degrau. Sem isso, as criaturas sobem umas nas outras.
			local frente = obj:get_pos() + direcao * (obj:get_properties().collisionbox[4] + 0.5)
			local def = core.registered_nodes[core.get_node(vector.offset(frente, 0, 0.5, 0)).name]
			queda, estado.preso = def and def.walkable and 5.2 or queda, 0
		end
		local ent = obj:get_luaentity()
		obj:set_yaw(core.dir_to_yaw(direcao) + (tonumber(ent.rotate) or 0))
		return vector.new(direcao.x * rapidez, queda, direcao.z * rapidez)
	end
	return vector.new(0, queda, 0)
end

-- Arremessa: a criatura voa em arco por um instante antes de voltar a si.
function M.lancar(obj, velocidade)
	local atual = velocidade
	M.soltar(obj, velocidade)
	local ok = M.paralisar(obj, 0.8, {
		controlador = function(_, dt)
			atual = vector.offset(atual, 0, -9.81 * dt, 0)
			return atual
		end,
	})
	if ok then
		parados[obj].vel = velocidade * 0.3
	end
	obj:set_velocity(velocidade)
end

core.register_globalstep(function(dt)
	local agora = core.get_us_time()
	for obj, p in pairs(parados) do
		if not obj:is_valid() then
			parados[obj] = nil
		elseif p.controlador and not p.imune and M.tempo_parado_em(obj:get_pos()) then
			-- O efeito espera o tempo voltar.
			p.ate = p.ate + dt * 1e6
			obj:set_velocity(vector.zero())
		elseif agora >= p.ate then
			M.soltar(obj)
		else
			local destino = p.controlador and p.controlador(obj, dt)
			if p.controlador and not destino then
				M.soltar(obj)
			elseif obj:is_valid() then
				obj:set_velocity(destino or vector.zero())
			end
		end
	end
end)

-- Percorre todos os blocos de um cubo em volta do centro.
function M.cubo(centro, raio)
	local x, y, z = -raio - 1, -raio, -raio
	return function()
		x = x + 1
		if x > raio then
			x, y = -raio, y + 1
		end
		if y > raio then
			y, z = -raio, z + 1
		end
		if z <= raio then
			return vector.offset(centro, x, y, z)
		end
	end
end
