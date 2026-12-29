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
	return M.especiais[id] or M.joias[id] or M.combos[id]
end

local function tem_poder(pilha, id)
	if M.especiais[id] then
		return completa(pilha)
	end
	local combo = M.combos[id]
	if combo then
		return tem_joia(pilha, combo.joias[1]) and tem_joia(pilha, combo.joias[2])
	end
	return M.joias[id] ~= nil and tem_joia(pilha, id)
end

-- Redesenha a manopla com as joias que ela tem. As joias em uso brilham.
local function atualizar(pilha)
	local meta = pilha:get_meta()
	local ativa = meta:get_string("ativa")
	local combo = M.combos[ativa]
	local imagem, quantas = "manopla_infinito_manopla.png", 0
	for _, id in ipairs(M.ordem) do
		if tem_joia(pilha, id) then
			quantas = quantas + 1
			imagem = imagem .. "^manopla_infinito_encaixe_" .. id .. ".png"
			local em_combo = combo and (combo.joias[1] == id or combo.joias[2] == id)
			if ativa == id or M.especiais[ativa] or em_combo then
				imagem = imagem .. "^manopla_infinito_aura_" .. id .. ".png"
			end
		end
	end
	meta:set_string("inventory_image", imagem)
	meta:set_string("wield_image", imagem)
	meta:set_string("description", "Manopla do Infinito\nJoias: " .. quantas .. " de 6")
end

local function ativar(pilha, id)
	pilha:get_meta():set_string("ativa", id)
	atualizar(pilha)
end

local function encaixar(pilha, id)
	pilha:get_meta():set_int("joia_" .. id, 1)
	ativar(pilha, id)
end

local function manopla_cheia()
	local pilha = ItemStack(ITEM)
	for _, id in ipairs(M.ordem) do
		encaixar(pilha, id)
	end
	ativar(pilha, "poder")
	return pilha
end

-- Tempo de recarga, por jogador e por poder.
local recargas = {}

local function falta(nome, id)
	local ate = recargas[nome] and recargas[nome][id] or 0
	return math.max(0, (ate - core.get_us_time()) / 1e6)
end

function M.iniciar_recarga(nome, id, segundos)
	recargas[nome] = recargas[nome] or {}
	recargas[nome][id] = core.get_us_time() + segundos * 1e6
end

-- Agachar e usar passa para a próxima joia, sem abrir o menu.
local function proxima_joia(pilha, jogador)
	local ativa = pilha:get_meta():get_string("ativa")
	local inicio = table.indexof(M.ordem, ativa)
	for i = 1, #M.ordem do
		local id = M.ordem[(math.max(inicio, 0) + i - 1) % #M.ordem + 1]
		if tem_joia(pilha, id) then
			ativar(pilha, id)
			M.som("troca", jogador:get_pos())
			return pilha
		end
	end
end

local function usar(pilha, jogador)
	if not jogador or not jogador:is_player() then
		return
	end
	if jogador:get_player_control().sneak then
		return proxima_joia(pilha, jogador)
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
		M.iniciar_recarga(nome, id, poder.espera)
	end
end

-- Menu com botões grandes, pensado para a tela do celular.
-- O texto é desenhado por cima do botão, ao lado das figuras.
local function botao(fs, x, y, largura, altura, id, nome, estado, cor, imagens)
	fs[#fs + 1] = ("button[%f,%f;%f,%f;%s;]"):format(x, y, largura, altura, id)
	for i, imagem in ipairs(imagens) do
		fs[#fs + 1] = ("image[%f,%f;1.1,1.1;%s]"):format(
			x + 0.15 + (i - 1) * 0.7,
			y + altura / 2 - 0.55,
			core.formspec_escape(imagem)
		)
	end
	local tx = x + 0.7 + #imagens * 0.7
	fs[#fs + 1] = ("label[%f,%f;%s]"):format(tx, y + 0.62, core.formspec_escape(core.colorize(cor, nome)))
	fs[#fs + 1] = ("label[%f,%f;%s]"):format(tx, y + 1.2, core.formspec_escape(core.colorize(cor, estado)))
end

local function figura(id, acesa)
	return "manopla_infinito_joia_" .. id .. ".png" .. (acesa and "" or "^[multiply:#444444")
end

local function abrir_menu(jogador)
	local pilha = jogador:get_wielded_item()
	local inv = jogador:get_inventory()
	local ativa = pilha:get_meta():get_string("ativa")
	local fs = {
		"formspec_version[6]size[16,10.6]",
		"bgcolor[#1d1a2eee;neither]",
		"background9[0,0;16,10.6;manopla_infinito_painel.png;false;6]",
		"style_type[button;bgcolor=#4a4270]",
		"style_type[label;font=bold;font_size=*1.4]",
		"label[0.5,0.7;" .. core.colorize("#ffd45e", "Manopla do Infinito") .. "]",
		"button_exit[14.2,0.2;1.4,1;fechar;X]",
		"style_type[label;font=bold;font_size=*1.15]",
	}
	for i, id in ipairs(M.ordem) do
		local estado, cor = "Falta achar", "#9a94b8"
		if ativa == id then
			estado, cor = "EM USO", "#ffd45e"
		elseif tem_joia(pilha, id) then
			estado, cor = "Usar", "#ffffff"
		elseif inv:contains_item("main", "manopla_infinito:joia_" .. id) then
			estado, cor = "Encaixar", "#7dff9a"
		end
		local x = 0.5 + ((i - 1) % 3) * 5.05
		local y = 1.4 + math.floor((i - 1) / 3) * 2
		local curto = M.joias[id].nome:gsub("^Joia d[oa] ", "")
		botao(fs, x, y, 4.9, 1.8, id, curto, estado, cor, { figura(id, estado ~= "Falta achar") })
		fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, core.formspec_escape(M.joias[id].resumo))
	end
	fs[#fs + 1] = "label[0.5,5.8;" .. core.colorize("#ffd45e", "Combos") .. "]"
	for i, id in ipairs(M.ordem_combos) do
		local combo = M.combos[id]
		local tem = tem_poder(pilha, id)
		local estado, cor = "Faltam joias", "#9a94b8"
		if ativa == id then
			estado, cor = "EM USO", "#ffd45e"
		elseif tem then
			estado, cor = "Usar", "#ffffff"
		end
		local a, b = combo.joias[1], combo.joias[2]
		local figuras = { figura(a, tem_joia(pilha, a)), figura(b, tem_joia(pilha, b)) }
		botao(fs, 0.5 + (i - 1) * 5.05, 6.4, 4.9, 1.8, id, combo.nome, estado, cor, figuras)
		fs[#fs + 1] = ("tooltip[%s;%s]"):format(id, core.formspec_escape(combo.resumo))
	end
	if completa(pilha) then
		fs[#fs + 1] = "style[estalo,desejo;bgcolor=#c9a227;textcolor=#ffffff;font=bold;font_size=*1.4]"
		for i, id in ipairs({ "estalo", "desejo" }) do
			local texto = M.especiais[id].nome .. (ativa == id and " (EM USO)" or "")
			fs[#fs + 1] = ("button[%f,8.6;7.4,1.5;%s;%s]"):format(0.5 + (i - 1) * 7.6, id, texto)
		end
	else
		fs[#fs + 1] = "label[0.5,9.3;Junte as seis joias para liberar o estalo e os desejos.]"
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
	local id = campos.estalo and "estalo" or campos.desejo and "desejo"
	for _, lista in ipairs({ M.ordem, M.ordem_combos }) do
		for _, nome in ipairs(lista) do
			id = campos[nome] and nome or id
		end
	end
	if not id then
		return true
	end

	local poder = definir_poder(id)
	if tem_poder(pilha, id) then
		ativar(pilha, id)
		M.som("troca", jogador:get_pos())
	elseif not M.joias[id] then
		M.avisar(jogador, "Ainda faltam joias para usar " .. poder.nome .. ".")
		return true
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
		M.som("encaixe", jogador:get_pos())
	end
	jogador:set_wielded_item(pilha)
	M.avisar(jogador, core.colorize(poder.cor, poder.nome) .. ": " .. poder.resumo)
	core.close_formspec(jogador:get_player_name(), MENU)
	if id == "desejo" then
		M.abrir_desejo(jogador)
	end
	return true
end)

-- Só deseja quem está com a manopla completa na mão.
function M.pode_desejar(jogador)
	local pilha = jogador:get_wielded_item()
	return pilha:get_name() == ITEM and completa(pilha)
end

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
