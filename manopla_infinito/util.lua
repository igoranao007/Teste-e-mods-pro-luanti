-- Funções usadas por todos os poderes.
local M = manopla_infinito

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
	return not (ent.tamed and ent.owner == jogador:get_player_name())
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

function M.ferir(obj, jogador, dano)
	if not obj:is_valid() then
		return
	end
	local dir = vector.direction(jogador:get_pos(), obj:get_pos())
	obj:punch(jogador, 1, { full_punch_interval = 1, damage_groups = { fleshy = dano } }, dir)
end

function M.raio(de, ate, cor)
	local dist = vector.distance(de, ate)
	local dir = vector.direction(de, ate)
	for i = 1, math.min(math.floor(dist * 3), 120) do
		core.add_particle({
			pos = de + dir * (i / 3),
			expirationtime = 0.35,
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

-- Paralisia: usada pelas joias do Tempo e da Mente.
-- Troca o on_step só daquele objeto, e devolve o original ao soltar.
local parados = {}

function M.esta_parado(obj)
	return parados[obj] ~= nil
end

function M.paralisar(obj, segundos, controlador)
	local ent = obj:get_luaentity()
	if not ent then
		return false
	end
	local p = parados[obj]
	if not p then
		p = {
			vel = obj:get_velocity(),
			acel = obj:get_acceleration(),
			on_step = rawget(ent, "on_step"),
			quadros = select(2, obj:get_animation()),
		}
		parados[obj] = p
		ent.on_step = function() end
		obj:set_animation_frame_speed(0)
	end
	p.ate = core.get_us_time() + segundos * 1e6
	p.controlador = controlador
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
	local ent = obj:get_luaentity()
	if ent then
		ent.on_step = p.on_step
	end
	obj:set_acceleration(p.acel)
	obj:set_velocity(velocidade or p.vel)
	obj:set_animation_frame_speed(p.quadros or 15)
end

-- Arremessa: a criatura voa em arco por um instante antes de voltar a si.
function M.lancar(obj, velocidade)
	local atual = velocidade
	local antes = core.get_us_time()
	M.soltar(obj, velocidade)
	local ok = M.paralisar(obj, 0.8, function()
		local agora = core.get_us_time()
		atual = vector.offset(atual, 0, -9.81 * (agora - antes) / 1e6, 0)
		antes = agora
		return atual
	end)
	if ok then
		parados[obj].vel = velocidade * 0.3
	end
	obj:set_velocity(velocidade)
end

core.register_globalstep(function()
	local agora = core.get_us_time()
	for obj, p in pairs(parados) do
		if not obj:is_valid() then
			parados[obj] = nil
		elseif agora >= p.ate then
			M.soltar(obj)
		else
			local destino = p.controlador and p.controlador(obj)
			if p.controlador and not destino then
				M.soltar(obj)
			else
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
