-- O item manopla, o menu de joias, o texto na tela e o comando.
local M = manopla_infinito
local ITEM = "manopla_infinito:manopla"
local MENU = "manopla_infinito:menu"

local function tem_joia(pilha, id)
	return pilha:get_meta():get_int("joia_" .. id) == 1
end

local function completa(pilha)
	for _, id in ipairs(M.ordem) do
		if not tem_joia(pilha, id) then
			return false
		end
	end
	return true
end

local function definir_poder(id)
	return id == "estalo" and M.estalo or M.joias[id]
end

-- Redesenha a manopla com as joias que ela tem.
local function atualizar(pilha)
	local meta = pilha:get_meta()
	local imagem, quantas = "manopla_infinito_manopla.png", 0
	for _, id in ipairs(M.ordem) do
		if tem_joia(pilha, id) then
			quantas = quantas + 1
			imagem = imagem .. "^manopla_infinito_encaixe_" .. id .. ".png"
		end
	end
	meta:set_string("inventory_image", imagem)
	meta:set_string("wield_image", imagem)
	meta:set_string("description", "Manopla do Infinito\nJoias: " .. quantas .. " de 6")
end

local function encaixar(pilha, id)
	pilha:get_meta():set_int("joia_" .. id, 1)
	pilha:get_meta():set_string("ativa", id)
	atualizar(pilha)
end

local function manopla_cheia()
	local pilha = ItemStack(ITEM)
	for _, id in ipairs(M.ordem) do
		encaixar(pilha, id)
	end
	pilha:get_meta():set_string("ativa", "poder")
	return pilha
end

-- Tempo de recarga, por jogador e por poder.
local recargas = {}

local function falta(nome, id)
	local ate = recargas[nome] and recargas[nome][id] or 0
	return math.max(0, (ate - core.get_us_time()) / 1e6)
end

local function usar(pilha, jogador)
	if not jogador or not jogador:is_player() then
		return
	end
	local nome = jogador:get_player_name()
	local id = pilha:get_meta():get_string("ativa")
	local poder = definir_poder(id)
	if not poder then
		M.avisar(jogador, "A manopla está vazia. Abra o menu para encaixar uma joia.")
		return
	end
	if falta(nome, id) > 0 then
		return
	end
	if poder.usar(jogador) then
		recargas[nome] = recargas[nome] or {}
		recargas[nome][id] = core.get_us_time() + poder.espera * 1e6
	end
end

local function abrir_menu(jogador)
	local pilha = jogador:get_wielded_item()
	local inv = jogador:get_inventory()
	local ativa = pilha:get_meta():get_string("ativa")
	local fs = {
		"formspec_version[6]size[12,9.6]",
		"label[0.5,0.6;Manopla do Infinito]",
		"button_exit[10.6,0.2;1.1,0.8;fechar;X]",
	}
	for i, id in ipairs(M.ordem) do
		local joia = M.joias[id]
		local x = 0.5 + ((i - 1) % 3) * 3.75
		local y = 1.2 + math.floor((i - 1) / 3) * 3.4
		local estado, cor = "Falta achar", "#777777"
		if ativa == id then
			estado, cor = "EM USO", "#ffd45e"
		elseif tem_joia(pilha, id) then
			estado, cor = "Usar", "#ffffff"
		elseif inv:contains_item("main", "manopla_infinito:joia_" .. id) then
			estado, cor = "Encaixar", "#7dff9a"
		end
		local imagem = "manopla_infinito_joia_" .. id .. ".png"
		if estado == "Falta achar" then
			imagem = imagem .. "^[multiply:#444444"
		end
		fs[#fs + 1] = ("style[%s;textcolor=%s]"):format(id, cor)
		fs[#fs + 1] = ("image[%f,%f;1.5,1.5;%s]"):format(x + 1, y, core.formspec_escape(imagem))
		fs[#fs + 1] = ("button[%f,%f;3.5,1.5;%s;%s]"):format(
			x,
			y + 1.6,
			id,
			core.formspec_escape(joia.nome .. "\n" .. estado)
		)
		fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, core.formspec_escape(joia.resumo))
	end
	if completa(pilha) then
		fs[#fs + 1] = "style[estalo;bgcolor=#c9a227;textcolor=#ffffff]"
		fs[#fs + 1] = "button[0.5,8.1;11,1.1;estalo;"
			.. (ativa == "estalo" and "ESTALO (EM USO)" or "ESTALO")
			.. "]"
	else
		fs[#fs + 1] = "label[0.5,8.6;Junte as seis joias para liberar o estalo.]"
	end
	core.show_formspec(jogador:get_player_name(), MENU, table.concat(fs))
end

core.register_on_player_receive_fields(function(jogador, formname, campos)
	if formname ~= MENU then
		return false
	end
	local pilha = jogador:get_wielded_item()
	if pilha:get_name() ~= ITEM then
		return true
	end
	local id
	for _, nome in ipairs(M.ordem) do
		if campos[nome] then
			id = nome
		end
	end
	if campos.estalo and completa(pilha) then
		id = "estalo"
	end
	if not id then
		return true
	end

	local poder = definir_poder(id)
	if id == "estalo" or tem_joia(pilha, id) then
		pilha:get_meta():set_string("ativa", id)
	else
		local tirada = jogador:get_inventory():remove_item("main", "manopla_infinito:joia_" .. id)
		if tirada:is_empty() then
			M.avisar(
				jogador,
				"Procure o Minério da " .. poder.nome .. " no subsolo, abaixo de y = " .. M.topo_minerios .. "."
			)
			return true
		end
		encaixar(pilha, id)
		M.som("teleporte", jogador:get_pos())
	end
	jogador:set_wielded_item(pilha)
	M.avisar(jogador, core.colorize(poder.cor, poder.nome) .. ": " .. poder.resumo)
	core.close_formspec(jogador:get_player_name(), MENU)
	return true
end)

local function segundo_botao(pilha, jogador, apontado)
	if not jogador or not jogador:is_player() then
		return
	end
	-- Portas e baús continuam funcionando com a manopla na mão.
	if apontado and apontado.type == "node" and not jogador:get_player_control().sneak then
		local no = core.get_node(apontado.under)
		local def = core.registered_nodes[no.name]
		if def and def.on_rightclick then
			return def.on_rightclick(apontado.under, no, jogador, pilha, apontado)
		end
	end
	abrir_menu(jogador)
end

core.register_tool(ITEM, {
	description = "Manopla do Infinito\nJoias: 0 de 6",
	short_description = "Manopla do Infinito",
	inventory_image = "manopla_infinito_manopla.png",
	wield_scale = { x = 1.1, y = 1.1, z = 0.6 },
	groups = { tool = 1 },
	-- No celular: toque curto usa o poder, toque longo abre o menu.
	touch_interaction = "short_dig_long_place",
	on_use = usar,
	on_place = segundo_botao,
	on_secondary_use = segundo_botao,
})

local ouro, diamante
if core.get_modpath("mcl_core") then
	ouro, diamante = "mcl_core:gold_ingot", "mcl_core:diamond"
elseif core.get_modpath("default") then
	ouro, diamante = "default:gold_ingot", "default:diamond"
end
if ouro then
	core.register_craft({
		output = ITEM,
		recipe = {
			{ ouro, ouro, ouro },
			{ ouro, diamante, ouro },
			{ "", ouro, "" },
		},
	})
end

-- Texto no topo da tela com o poder ativo e a recarga.
local huds = {}

local function texto_do_hud(jogador)
	local pilha = jogador:get_wielded_item()
	if pilha:get_name() ~= ITEM then
		return "", 0xFFFFFF
	end
	local id = pilha:get_meta():get_string("ativa")
	local poder = definir_poder(id)
	if not poder then
		return "Manopla vazia", 0xFFFFFF
	end
	local resta = falta(jogador:get_player_name(), id)
	local texto = poder.nome .. (resta > 0 and (" - " .. math.ceil(resta) .. "s") or "")
	return texto, tonumber(poder.cor:sub(2), 16)
end

core.register_on_joinplayer(function(jogador)
	huds[jogador:get_player_name()] = {
		id = jogador:hud_add({
			type = "text",
			position = { x = 0.5, y = 0 },
			offset = { x = 0, y = 48 },
			alignment = { x = 0, y = 0 },
			size = { x = 2, y = 2 },
			number = 0xFFFFFF,
			text = "",
		}),
		texto = "",
	}
end)

core.register_on_leaveplayer(function(jogador)
	local nome = jogador:get_player_name()
	huds[nome] = nil
	recargas[nome] = nil
end)

local relogio = 0
core.register_globalstep(function(dt)
	relogio = relogio + dt
	if relogio < 0.25 then
		return
	end
	relogio = 0
	for _, jogador in ipairs(core.get_connected_players()) do
		local hud = huds[jogador:get_player_name()]
		if hud then
			local texto, cor = texto_do_hud(jogador)
			if texto ~= hud.texto then
				hud.texto = texto
				jogador:hud_change(hud.id, "text", texto)
				jogador:hud_change(hud.id, "number", cor)
			end
		end
	end
end)

core.register_chatcommand("manopla", {
	description = "Recebe a Manopla do Infinito com as seis joias (criativo ou privilégio give)",
	func = function(nome)
		local jogador = core.get_player_by_name(nome)
		if not jogador then
			return false, "Entre no jogo primeiro."
		end
		if not core.is_creative_enabled(nome) and not core.check_player_privs(nome, { give = true }) then
			return false, "Só no modo criativo, ou digite antes: /grantme give"
		end
		local sobra = jogador:get_inventory():add_item("main", manopla_cheia())
		if not sobra:is_empty() then
			return false, "Seu inventário está cheio."
		end
		return true, "Você recebeu a Manopla do Infinito completa!"
	end,
})
