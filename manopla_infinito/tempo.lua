-- Parar o tempo: tudo dentro da zona fica imóvel, menos quem usou a joia.
local M = manopla_infinito

local RAIO, DURACAO = 24, 8
local zonas = {}
local jogadores_parados = {}
local hora_parada

local function leva_jogador(obj)
	for _, filho in ipairs(obj:get_children()) do
		if filho:is_player() then
			return true
		end
	end
	return false
end

local function parar_jogador(jogador)
	local nome = jogador:get_player_name()
	if jogadores_parados[nome] then
		return
	end
	jogadores_parados[nome] = jogador:get_physics_override()
	jogador:add_velocity(-jogador:get_velocity())
	jogador:set_physics_override({ speed = 0, jump = 0, gravity = 0 })
end

local function soltar_jogadores()
	for nome, fisica in pairs(jogadores_parados) do
		local jogador = core.get_player_by_name(nome)
		if jogador then
			jogador:set_physics_override({ speed = fisica.speed, jump = fisica.jump, gravity = fisica.gravity })
		end
	end
	jogadores_parados = {}
end

local function congelar_zona(zona, agora)
	local resta = (zona.ate - agora) / 1e6
	for _, obj in ipairs(core.get_objects_inside_radius(zona.pos, RAIO)) do
		if obj:is_player() then
			if obj:get_player_name() ~= zona.dono and core.settings:get_bool("enable_pvp", true) then
				parar_jogador(obj)
			end
		elseif not M.esta_parado(obj) and not obj:get_attach() and not leva_jogador(obj) then
			M.paralisar(obj, resta)
		end
	end
end

-- Pinta a tela de verde enquanto o tempo está parado.
local function efeito_na_tela(nome)
	local jogador = core.get_player_by_name(nome)
	if not jogador then
		return nil
	end
	return jogador:hud_add({
		type = "image",
		position = { x = 0.5, y = 0.5 },
		scale = { x = -100, y = -100 },
		text = "manopla_infinito_tempo.png",
		z_index = -200,
	})
end

local function terminar(zona)
	local jogador = core.get_player_by_name(zona.dono)
	if jogador then
		if zona.hud then
			jogador:hud_remove(zona.hud)
		end
		M.avisar(jogador, "O tempo voltou a andar.")
	end
end

function M.parar_tempo(pos, dono)
	local zona = { pos = pos, dono = dono, ate = core.get_us_time() + DURACAO * 1e6, hud = efeito_na_tela(dono) }
	zonas[#zonas + 1] = zona
	hora_parada = hora_parada or core.get_timeofday()
	congelar_zona(zona, core.get_us_time())
end

local relogio = 0
core.register_globalstep(function(dt)
	if #zonas == 0 then
		return
	end
	relogio = relogio + dt
	if relogio < 0.1 then
		return
	end
	relogio = 0
	local agora = core.get_us_time()
	for i = #zonas, 1, -1 do
		if agora >= zonas[i].ate then
			terminar(table.remove(zonas, i))
		else
			-- Quem entra na zona depois também para.
			congelar_zona(zonas[i], agora)
		end
	end
	core.set_timeofday(hora_parada)
	if #zonas == 0 then
		hora_parada = nil
		soltar_jogadores()
	end
end)

core.register_on_leaveplayer(function(jogador)
	jogadores_parados[jogador:get_player_name()] = nil
end)
