-- Combos: duas joias usadas juntas.
local M = manopla_infinito

M.combos = {}
M.ordem_combos = { "poder_tempo", "espaco_mente", "realidade_mente" }

-- PODER + TEMPO: os raios ficam parados no ar e explodem quando o tempo volta.
local MAX_RAIOS = 10
local suspensos = {}

core.register_entity("manopla_infinito:orbe", {
	initial_properties = {
		visual = "sprite",
		textures = { "manopla_infinito_brilho.png^[multiply:#d18cff" },
		visual_size = { x = 1.1, y = 1.1 },
		use_texture_alpha = true,
		glow = 14,
		physical = false,
		pointable = false,
		static_save = false,
	},
})

local function detonar(nome)
	local raios = suspensos[nome] or {}
	suspensos[nome] = nil
	M.iniciar_recarga(nome, "poder_tempo", M.combos.poder_tempo.espera)
	for i, raio in ipairs(raios) do
		core.after(0.15 * (i - 1), function()
			if raio.orbe and raio.orbe:is_valid() then
				raio.orbe:remove()
			end
			local jogador = core.get_player_by_name(nome)
			if jogador then
				M.raio(raio.de, raio.ate, "#d18cff")
				M.explodir(jogador, raio.ate, 10, 4, "#b44cff")
			end
		end)
	end
end

M.combos.poder_tempo = {
	joias = { "poder", "tempo" },
	nome = "Raios Parados",
	cor = "#c79bff",
	espera = 25,
	resumo = "Para o tempo. Dispare vários raios: todos explodem quando o tempo voltar.",
	usar = function(jogador)
		local nome = jogador:get_player_name()
		if not suspensos[nome] then
			suspensos[nome] = { fim = core.get_us_time() }
			local segundos = M.parar_tempo(jogador:get_pos(), nome, function()
				detonar(nome)
			end)
			suspensos[nome].fim = core.get_us_time() + segundos * 1e6
			M.som("tempo", jogador:get_pos())
			M.avisar(jogador, "Dispare agora! Cabem " .. MAX_RAIOS .. " raios.")
		end
		local raios = suspensos[nome]
		if #raios >= MAX_RAIOS then
			return false
		end
		local ponto = M.mirar(jogador, 40)
		local de = M.mao(jogador)
		-- O raio para no meio do caminho.
		local meio = de + (ponto - de) * 0.6
		M.raio(de + (ponto - de) * 0.15, meio, "#b44cff", (raios.fim - core.get_us_time()) / 1e6)
		raios[#raios + 1] = { de = meio, ate = ponto, orbe = core.add_entity(meio, "manopla_infinito:orbe") }
		M.som("raio", de)
		-- A recarga só começa quando o tempo volta.
		return false
	end,
}

-- ESPAÇO + MENTE: buraco negro que engole tudo em volta.
local VIDA_BURACO, RAIO_BURACO = 6, 14

local function puxar_para(centro)
	return function(obj)
		local rumo = centro - obj:get_pos()
		local dist = math.max(rumo:length(), 0.01)
		local giro = vector.new(-rumo.z, 0, rumo.x) / dist
		-- Perto do centro, fica girando em volta em vez de tapar o buraco.
		if dist < 3.2 then
			return giro * 7 + rumo / dist * (dist - 2.6) * 4
		end
		return rumo / dist * (3 + (RAIO_BURACO - math.min(dist, RAIO_BURACO)) * 0.6) + giro * 3
	end
end

core.register_entity("manopla_infinito:buraco", {
	initial_properties = {
		visual = "sprite",
		textures = { "manopla_infinito_buraco.png" },
		visual_size = { x = 0.5, y = 0.5 },
		use_texture_alpha = true,
		glow = 14,
		physical = false,
		pointable = false,
		static_save = false,
	},

	on_activate = function(self)
		self.idade, self.busca, self.golpe = 0, 0, 1
		self.presos = {}
	end,

	engolir = function(self, centro, dono)
		for _, obj in ipairs(core.get_objects_inside_radius(centro, RAIO_BURACO)) do
			local ent = obj:get_luaentity()
			local item = ent and ent.name == "__builtin:item"
			if not self.presos[obj] and ent and (item or M.eh_alvo(obj, dono)) then
				self.presos[obj] = true
				M.paralisar(obj, VIDA_BURACO - self.idade + 0.3, { controlador = puxar_para(centro) })
			end
		end
	end,

	fechar = function(self, centro, dono)
		M.explosao_de_luz(centro, "#7a6bff", 150, 10)
		M.som("poder", centro)
		for obj in pairs(self.presos) do
			if M.vivo(obj) then
				local fora = vector.direction(centro, obj:get_pos())
				if M.eh_alvo(obj, dono) then
					M.ferir(obj, dono, 8)
				end
				if M.vivo(obj) then
					M.lancar(obj, fora * 12 + vector.new(0, 5, 0))
				end
			end
		end
		self.object:remove()
	end,

	on_step = function(self, dt)
		local centro = self.object:get_pos()
		local dono = core.get_player_by_name(self.dono or "")
		if not dono then
			self.object:remove()
			return
		end
		self.idade = self.idade + dt
		if self.idade < 0.8 then
			local t = 0.5 + 7.5 * self.idade / 0.8
			self.object:set_properties({ visual_size = { x = t, y = t } })
		end
		self.busca = self.busca - dt
		if self.busca <= 0 then
			self.busca = 0.2
			self:engolir(centro, dono)
		end
		self.golpe = self.golpe - dt
		if self.golpe <= 0 then
			self.golpe = 1
			for obj in pairs(self.presos) do
				if M.eh_alvo(obj, dono) and vector.distance(centro, obj:get_pos()) < 4 then
					M.ferir(obj, dono, 2)
				end
			end
		end
		if self.idade >= VIDA_BURACO then
			self:fechar(centro, dono)
		end
	end,
})

M.combos.espaco_mente = {
	joias = { "espaco", "mente" },
	nome = "Buraco Negro",
	cor = "#8f86ff",
	espera = 25,
	resumo = "Abre um buraco negro que puxa todas as criaturas e depois explode.",
	usar = function(jogador)
		local ponto = M.mirar(jogador, 30)
		local centro = vector.offset(ponto, 0, 3.5, 0)
		local buraco = core.add_entity(centro, "manopla_infinito:buraco")
		if not buraco then
			return false
		end
		buraco:get_luaentity().dono = jogador:get_player_name()
		for _, cor in ipairs({ "#3d8bff", "#ffd21f" }) do
			core.add_particlespawner({
				amount = 260,
				time = VIDA_BURACO,
				pos = centro,
				radius = { min = 4, max = 7 },
				exptime = { min = 0.8, max = 1.4 },
				size = { min = 1.5, max = 4 },
				attract = { kind = "point", strength = 0.9, origin = centro, die_on_contact = true },
				texture = "manopla_infinito_brilho.png^[multiply:" .. cor,
				glow = 14,
			})
		end
		M.raio(M.mao(jogador), centro, "#8f86ff")
		M.som("buraco", centro)
		return true
	end,
}

-- REALIDADE + MENTE: monstros viram ovelhas, por dentro e por fora.
local function passear()
	local estado = { troca = 0 }
	return function(obj, dt)
		if not M.vivo(obj) then
			return nil
		end
		estado.troca = estado.troca - dt
		if estado.troca <= 0 then
			estado.troca = 1 + math.random() * 1.5
			local angulo = math.random() * 2 * math.pi
			estado.rumo = math.random() < 0.75 and vector.new(math.sin(angulo), 0, math.cos(angulo)) or nil
		end
		return M.andar(obj, estado.rumo, 1.4, dt, estado)
	end
end

function M.virar_ovelha(obj, segundos)
	M.soltar(obj)
	local desfazer = M.disfarcar(obj, "ovelha")
	M.paralisar(obj, segundos, {
		controlador = passear(),
		ao_soltar = function(o)
			M.explosao_de_luz(o:get_pos(), "#ff9a4a", 25, 2)
			desfazer()
		end,
	})
	M.explosao_de_luz(obj:get_pos(), "#ff9a4a", 40, 3)
end

M.combos.realidade_mente = {
	joias = { "realidade", "mente" },
	nome = "Virar Ovelha",
	cor = "#ff9a4a",
	espera = 20,
	resumo = "O alvo e quem estiver perto dele viram ovelhas mansas por 12 segundos.",
	usar = function(jogador)
		local ponto, alvo = M.mirar(jogador, 30)
		if not alvo or alvo:is_player() then
			M.avisar(jogador, "Mire numa criatura.")
			return false
		end
		M.raio(M.mao(jogador), ponto, "#ff9a4a")
		for _, obj in ipairs(M.alvos_perto(alvo:get_pos(), 5, jogador, true)) do
			M.virar_ovelha(obj, 12)
		end
		M.som("ovelha", ponto)
		return true
	end,
}

core.register_on_leaveplayer(function(jogador)
	suspensos[jogador:get_player_name()] = nil
end)
