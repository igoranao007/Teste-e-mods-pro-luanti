-- As criaturas da Dimensão Astral. Não dependem de nenhum mod de criaturas.
local M = manopla_infinito
M.criaturas = {}

local ANIMACAO = {
	stand_start = 0,
	stand_end = 40,
	walk_start = 50,
	walk_end = 70,
	punch_start = 80,
	punch_end = 96,
	speed_normal = 25,
}

local function tem_chao(pos)
	for dy = 1, -4, -1 do
		local def = core.registered_nodes[core.get_node(vector.offset(pos, 0, dy, 0)).name]
		if def and def.walkable then
			return true
		end
	end
	return false
end

local function rumo_qualquer()
	local angulo = math.random() * 2 * math.pi
	return vector.new(math.sin(angulo), 0, math.cos(angulo))
end

local function jogador_perto(obj, raio)
	local pos = vector.offset(obj:get_pos(), 0, 1, 0)
	for _, jogador in ipairs(core.get_connected_players()) do
		local p = vector.offset(jogador:get_pos(), 0, 1.4, 0)
		if
			jogador:get_hp() > 0
			and vector.distance(pos, p) < raio
			and not core.is_creative_enabled(jogador:get_player_name())
			and core.line_of_sight(pos, p)
		then
			return jogador
		end
	end
end

-- Decide o que fazer algumas vezes por segundo.
local function pensar(self, estado)
	local pos = self.object:get_pos()
	if self.type == "monster" then
		local alvo = jogador_perto(self.object, estado.alvo and 24 or 15)
		if alvo and not estado.alvo then
			M.som("rugido", pos)
		end
		estado.alvo = alvo
	end
	if estado.fuga then
		return
	end
	if estado.alvo then
		local rumo = estado.alvo:get_pos() - pos
		rumo.y = 0
		estado.dist = rumo:length()
		estado.rumo = estado.dist > 0.1 and rumo / estado.dist or nil
	elseif math.random() < 0.12 then
		estado.rumo = math.random() < 0.6 and rumo_qualquer() or nil
	end
end

local function atacar(self, estado)
	estado.golpe = 1.1
	estado.batendo = 0.6
	local obj, alvo = self.object, estado.alvo
	-- O dano sai no meio do movimento, se o alvo ainda estiver perto.
	core.after(0.25, function()
		if obj:is_valid() and alvo:is_valid() and self.estado and not M.esta_parado(obj) then
			if vector.distance(obj:get_pos(), alvo:get_pos()) < self.alcance + 1 then
				M.ferir(alvo, obj, self.damage)
			end
		end
	end)
end

local function passo(self, dt)
	local obj = self.object
	local estado = self.estado
	if not estado then
		estado = { pensa = 0, golpe = 0, batendo = 0, fase = math.random() * 6 }
		self.estado = estado
	end
	if estado.empurrao then
		estado.empurrao.tempo = estado.empurrao.tempo - dt
		obj:set_velocity(estado.empurrao.vel)
		if estado.empurrao.tempo <= 0 then
			estado.empurrao = nil
		end
		return
	end
	estado.pensa = estado.pensa - dt
	estado.golpe = estado.golpe - dt
	estado.batendo = estado.batendo - dt
	estado.fase = estado.fase + dt
	if estado.fuga then
		estado.fuga = estado.fuga - dt
		if estado.fuga <= 0 then
			estado.fuga = nil
		end
	end
	if estado.pensa <= 0 then
		estado.pensa = 0.3
		pensar(self, estado)
	end

	local rumo = estado.rumo
	local correndo = estado.alvo or estado.fuga
	local rapidez = self.rapidez * (correndo and 1 or 0.45)
	if rumo and not self.voa and not tem_chao(obj:get_pos() + rumo * 1.3) then
		-- Não cai da ilha.
		estado.rumo = not estado.alvo and rumo_qualquer() or nil
		rumo = nil
	end
	if estado.alvo and estado.dist < self.alcance then
		if rumo then
			obj:set_yaw(core.dir_to_yaw(rumo))
		end
		rumo = nil
		if estado.golpe <= 0 and estado.alvo:is_valid() then
			atacar(self, estado)
		end
	end

	if self.voa then
		local vy = math.sin(estado.fase * 1.3) * 0.5
		local pos = obj:get_pos()
		if tem_chao(vector.offset(pos, 0, 1, 0)) then
			vy = vy + 0.8
		elseif not tem_chao(vector.offset(pos, 0, -5, 0)) then
			vy = vy - 0.6
		end
		local v = rumo and rumo * rapidez or vector.zero()
		obj:set_velocity(vector.new(v.x, vy, v.z))
		M.animar(obj, estado, "stand")
		return
	end
	M.animar(obj, estado, estado.batendo > 0 and "punch" or rumo and "walk" or "stand")
	if self.pula and rumo then
		obj:set_yaw(core.dir_to_yaw(rumo))
		local vel = obj:get_velocity()
		local sobe = math.abs(vel.y) < 0.05 and 3.9 or vel.y - 9.81 * dt
		obj:set_velocity(vector.new(rumo.x * rapidez, sobe, rumo.z * rapidez))
		return
	end
	obj:set_velocity(M.andar(obj, rumo, rapidez, dt, estado))
end

local function criar(id, def)
	local nome = "manopla_infinito:" .. id
	M.criaturas[#M.criaturas + 1] = nome
	local l, a = def.largura / 2, def.altura
	core.register_entity(nome, {
		initial_properties = {
			visual = "mesh",
			mesh = "manopla_infinito_" .. id .. ".b3d",
			textures = { "manopla_infinito_" .. id .. ".png" },
			visual_size = { x = 10, y = 10, z = 10 },
			collisionbox = { -l, 0, -l, l, a, l },
			selectionbox = { -l, 0, -l, l, a, l },
			physical = true,
			collide_with_objects = false,
			stepheight = 1.1,
			hp_max = def.vida,
			glow = def.brilho,
			use_texture_alpha = def.transparente,
			infotext = def.nome,
			-- Somem com o mapa: a dimensão cria outras quando alguém chega.
			static_save = false,
		},
		_cmi_is_mob = true,
		description = def.nome,
		type = def.monstro and "monster" or "animal",
		animation = ANIMACAO,
		rapidez = def.rapidez,
		alcance = def.alcance or 0,
		damage = def.dano or 0,
		voa = def.voa,
		pula = def.pula,
		on_activate = function(self)
			self.object:set_armor_groups({ fleshy = 100 })
			self.object:set_yaw(math.random() * 2 * math.pi)
			self.object:set_animation({ x = 0, y = 40 }, 25, 0)
		end,
		on_step = passo,
		on_punch = function(self, quem, _, _, dir)
			local estado = self.estado
			if not estado then
				return
			end
			local fora = dir and vector.new(dir.x, 0, dir.z) or rumo_qualquer()
			estado.empurrao = { vel = fora * 5 + vector.new(0, self.voa and 0 or 3, 0), tempo = 0.2 }
			if self.type ~= "monster" then
				estado.fuga, estado.rumo = 4, fora
			elseif quem and quem:is_player() then
				estado.alvo = quem
				estado.dist = 10
			end
			M.som("cristal", self.object:get_pos())
		end,
		on_death = function(self)
			local pos = vector.offset(self.object:get_pos(), 0, a / 2, 0)
			M.explosao_de_luz(pos, def.cor, 50, 3)
			core.add_item(pos, def.solta)
		end,
		-- Chamada quando um poder da manopla larga a criatura.
		ao_voltar = function(self)
			self.estado = nil
		end,
	})
end

criar("golem", {
	nome = "Golem de Cristal",
	altura = 2.8,
	largura = 1.4,
	vida = 60,
	rapidez = 2.6,
	alcance = 2.6,
	dano = 6,
	monstro = true,
	brilho = 4,
	cor = "#6ff2ff",
	solta = "manopla_infinito:astral_cristal_ciano 3",
})

criar("rastejante", {
	nome = "Rastejante do Vazio",
	altura = 1,
	largura = 1,
	vida = 24,
	rapidez = 4.6,
	alcance = 1.9,
	dano = 3,
	monstro = true,
	brilho = 5,
	cor = "#ff3fd0",
	solta = "manopla_infinito:astral_cristal_rosa",
})

criar("medusa", {
	nome = "Medusa Astral",
	altura = 2.1,
	largura = 1.3,
	vida = 16,
	rapidez = 1.6,
	voa = true,
	transparente = true,
	brilho = 12,
	cor = "#c77dff",
	solta = "manopla_infinito:astral_cristal_roxo",
})

criar("saltitante", {
	nome = "Saltitante",
	altura = 0.8,
	largura = 0.7,
	vida = 8,
	rapidez = 3.4,
	pula = true,
	brilho = 5,
	cor = "#e9dcff",
	solta = "manopla_infinito:astral_flor",
})
