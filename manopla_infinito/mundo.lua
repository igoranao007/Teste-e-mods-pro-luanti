-- Muda o mundo aos poucos, sem travar o jogo, e sabe desfazer.
local M = manopla_infinito
M.mundo = {}
local W = M.mundo

local TEMPO_POR_PASSO = 10000 -- microssegundos
local MAX_DESFAZER = 7
local historico = {}
local obras = {}

local function intocavel(pos, no, nome)
	local def = core.registered_nodes[no.name]
	if no.name == "ignore" or not def or core.is_protected(pos, nome) then
		return true
	end
	if core.get_item_group(no.name, "unbreakable") > 0 or (def._mcl_hardness or 0) < 0 then
		return true
	end
	-- Baús e outros blocos com conteúdo ficam como estão.
	local dados = core.get_meta(pos):to_table()
	return dados ~= nil and (next(dados.fields) ~= nil or next(dados.inventory) ~= nil)
end

-- construir(obra) roda numa corrotina: usa obra.por(pos, bloco) à vontade.
function W.obra(nome, construir, ao_fim)
	local obra = { nome = nome, antes = {}, ordem = {}, ao_fim = ao_fim }
	local inicio

	local function respirar()
		if core.get_us_time() - inicio > TEMPO_POR_PASSO then
			coroutine.yield()
			inicio = core.get_us_time()
		end
	end
	obra.respirar = respirar

	function obra.por(pos, bloco, param2)
		respirar()
		pos = vector.round(pos)
		local giro = obra.giro
		if giro then
			local d = pos - giro.centro
			for _ = 1, giro.vezes do
				d = vector.new(d.z, d.y, -d.x)
			end
			pos = giro.centro + d
		end
		local no = core.get_node(pos)
		if not bloco or no.name == bloco or intocavel(pos, no, nome) then
			return
		end
		local chave = core.hash_node_position(pos)
		if not obra.antes[chave] then
			obra.antes[chave] = no
			obra.ordem[#obra.ordem + 1] = pos
		end
		obra.tem_lava = obra.tem_lava or core.get_item_group(bloco, "lava") > 0
		core.set_node(pos, { name = bloco, param2 = param2 })
	end

	-- Espera o mapa existir nessa área antes de construir.
	function obra.carregar(centro, raio, altura)
		local a = vector.offset(centro, -raio, -altura, -raio)
		local b = vector.offset(centro, raio, altura, raio)
		local pronto = false
		core.emerge_area(a, b, function(_, _, restam)
			pronto = restam == 0
		end)
		while not pronto do
			coroutine.yield()
		end
		core.load_area(a, b)
	end

	-- Espera alguns segundos dentro da obra.
	function obra.esperar(segundos)
		local ate = core.get_us_time() + segundos * 1e6
		while core.get_us_time() < ate do
			coroutine.yield()
		end
	end

	-- Primeiro chão firme de cima para baixo, perto da altura dada.
	function obra.chao(x, y, z)
		respirar()
		for dy = 12, -16, -1 do
			local def = core.registered_nodes[core.get_node(vector.new(x, y + dy, z)).name]
			if def and (def.walkable or def.liquidtype ~= "none") and core.get_item_group(def.name, "leaves") == 0 then
				return y + dy
			end
		end
	end

	obra.rotina = coroutine.create(function()
		inicio = core.get_us_time()
		construir(obra)
	end)
	obra.comecar = function()
		inicio = core.get_us_time()
	end
	obras[#obras + 1] = obra
	local lista = historico[nome] or {}
	historico[nome] = lista
	lista[#lista + 1] = obra
	if #lista > MAX_DESFAZER then
		table.remove(lista, 1)
	end
	return obra
end

-- Roda uma tarefa longa aos poucos, fora do histórico.
function W.rodar(fazer)
	local inicio
	local tarefa = {}
	function tarefa.respirar()
		if core.get_us_time() - inicio > TEMPO_POR_PASSO then
			coroutine.yield()
			inicio = core.get_us_time()
		end
	end
	function tarefa.comecar()
		inicio = core.get_us_time()
	end
	tarefa.rotina = coroutine.create(function()
		fazer(tarefa)
	end)
	obras[#obras + 1] = tarefa
end

-- Lava acende fogo em volta. Esse fogo não é da obra, mas precisa sumir com ela.
local function apagar_fogo(obra)
	if not obra.tem_lava then
		return
	end
	local a, b = vector.copy(obra.ordem[1]), vector.copy(obra.ordem[1])
	for _, pos in ipairs(obra.ordem) do
		a, b = vector.combine(a, pos, math.min), vector.combine(b, pos, math.max)
	end
	a, b = vector.offset(a, -4, -4, -4), vector.offset(b, 4, 6, 4)
	-- Uma área muito grande passaria do limite da busca: vai fatia por fatia.
	for y = a.y, b.y do
		local fatia = core.find_nodes_in_area(vector.new(a.x, y, a.z), vector.new(b.x, y, b.z), { "group:fire" })
		for _, pos in ipairs(fatia) do
			if not obra.antes[core.hash_node_position(pos)] then
				core.remove_node(pos)
			end
		end
	end
end

function W.desfazer(nome)
	local obra = historico[nome] and table.remove(historico[nome])
	if not obra then
		return false
	end
	obra.cancelada = true
	if obra.reverter then
		obra.reverter()
	end
	local i = #obra.ordem
	obras[#obras + 1] = {
		rotina = coroutine.create(function()
			local inicio = core.get_us_time()
			while i > 0 do
				local pos = obra.ordem[i]
				core.set_node(pos, obra.antes[core.hash_node_position(pos)])
				i = i - 1
				if core.get_us_time() - inicio > TEMPO_POR_PASSO then
					coroutine.yield()
					inicio = core.get_us_time()
				end
			end
			apagar_fogo(obra)
		end),
	}
	return true
end

core.register_globalstep(function()
	for i = #obras, 1, -1 do
		local obra = obras[i]
		if obra.cancelada or coroutine.status(obra.rotina) == "dead" then
			table.remove(obras, i)
		else
			if obra.comecar then
				obra.comecar()
			end
			local ok, erro = coroutine.resume(obra.rotina)
			if not ok then
				core.log("error", "[manopla_infinito] desejo interrompido: " .. tostring(erro))
			elseif coroutine.status(obra.rotina) == "dead" and obra.ao_fim then
				obra.ao_fim()
			end
		end
	end
end)

core.register_on_leaveplayer(function(jogador)
	historico[jogador:get_player_name()] = nil
end)

local function mat(...)
	return M.palavras.primeiro({ ... })
end

local function materiais()
	return {
		tabua = mat("default:wood", "mcl_trees:wood_oak", "mcl_core:wood"),
		tronco = mat("default:tree", "mcl_trees:tree_oak", "mcl_core:tree"),
		folha = mat("default:leaves", "mcl_trees:leaves_oak", "mcl_core:leaves"),
		vidro = mat("default:glass", "mcl_core:glass"),
		tijolo = mat("default:stonebrick", "mcl_core:stonebrick"),
		ouro = mat("default:goldblock", "mcl_core:goldblock"),
		luz = mat("default:meselamp", "mcl_nether:glowstone", "mcl_ocean:sea_lantern"),
		grama = mat("default:dirt_with_grass", "mcl_core:dirt_with_grass"),
		terra = mat("default:dirt", "mcl_core:dirt"),
		pedra = mat("default:stone", "mcl_core:stone"),
		neve = mat("default:snowblock", "mcl_core:snowblock"),
		lava = mat("default:lava_source", "mcl_core:lava_source"),
		escura = mat("default:obsidian", "mcl_core:obsidian"),
		carvao = mat("default:coalblock", "mcl_core:coalblock"),
		tapete = mat("wool:red", "mcl_wool:red"),
	}
end

-- Percorre as colunas de um círculo, do centro para fora.
function W.circulo(raio, fazer)
	local colunas = {}
	for x = -raio, raio do
		for z = -raio, raio do
			local d = math.sqrt(x * x + z * z)
			if d <= raio then
				colunas[#colunas + 1] = { x, z, d }
			end
		end
	end
	table.sort(colunas, function(a, b)
		return a[3] < b[3]
	end)
	for _, c in ipairs(colunas) do
		fazer(c[1], c[2], c[3])
	end
end

function W.arvore(obra, base)
	local m = materiais()
	local altura = math.random(4, 6)
	for x = -2, 2 do
		for z = -2, 2 do
			for y = altura - 2, altura + 1 do
				if math.abs(x) + math.abs(z) + math.max(0, y - altura) * 2 <= 3 then
					obra.por(vector.offset(base, x, y, z), m.folha, 1)
				end
			end
		end
	end
	for y = 0, altura - 1 do
		obra.por(vector.offset(base, 0, y, 0), m.tronco)
	end
end

-- Fundação: preenche o vazio embaixo da construção.
local function fundacao(obra, centro, meio, bloco)
	for x = -meio, meio do
		for z = -meio, meio do
			for y = -1, -5, -1 do
				local def = core.registered_nodes[core.get_node(vector.offset(centro, x, y, z)).name]
				if def and def.walkable then
					break
				end
				obra.por(vector.offset(centro, x, y, z), bloco)
			end
		end
	end
end

-- Caixa oca: fazer(x, y, z, parede) escolhe o bloco de cada posição.
local function caixa(obra, centro, meio, altura, fazer)
	for y = 0, altura do
		for x = -meio, meio do
			for z = -meio, meio do
				local parede = math.max(math.abs(x), math.abs(z)) == meio
				obra.por(vector.offset(centro, x, y, z), fazer(x, y, z, parede) or "air")
			end
		end
	end
end

-- A porta fica do lado z negativo.
function W.casa(obra, centro)
	local m = materiais()
	fundacao(obra, centro, 4, m.tijolo)
	caixa(obra, centro, 4, 5, function(x, y, z, parede)
		local canto = math.abs(x) == 4 and math.abs(z) == 4
		if y == 0 then
			return m.tabua
		elseif y == 5 then
			return parede and m.tronco or m.tabua
		elseif canto then
			return m.tronco
		elseif parede then
			if z == -4 and x == 0 and y <= 2 then
				return "air"
			end
			if (y == 2 or y == 3) and math.abs(x) ~= 1 and math.abs(z) ~= 1 and (x ~= 0 or z == 4) then
				return m.vidro
			end
			return m.tabua
		elseif y == 1 and math.abs(x) <= 1 and math.abs(z) <= 1 then
			return nil
		end
	end)
	for i = 1, 3 do
		for x = -4 + i, 4 - i do
			for z = -4 + i, 4 - i do
				obra.por(vector.offset(centro, x, 5 + i, z), m.tronco)
			end
		end
	end
	obra.por(vector.offset(centro, 0, 5, 0), m.luz)
	for x = -1, 1 do
		for z = -1, 1 do
			obra.por(vector.offset(centro, x, 0, z), m.tapete)
		end
	end
end

function W.castelo(obra, centro)
	local m = materiais()
	local meio = 10
	fundacao(obra, centro, meio + 2, m.tijolo)
	caixa(obra, centro, meio, 7, function(x, y, z, parede)
		if y == 0 then
			return m.tijolo
		elseif parede then
			if z == -meio and math.abs(x) <= 1 and y <= 4 then
				return "air"
			end
			if y == 7 then
				return (x + z) % 2 == 0 and m.ouro or "air"
			end
			return (y == 4 and (x + z) % 4 == 0) and m.vidro or m.tijolo
		end
	end)
	-- Torre central e quatro torres nos cantos.
	local torres = { { 0, 2, 3, 13 }, { -10, -10, 2, 11 }, { 10, -10, 2, 11 }, { -10, 10, 2, 11 }, { 10, 10, 2, 11 } }
	for _, t in ipairs(torres) do
		local base = vector.offset(centro, t[1], 0, t[2])
		caixa(obra, base, t[3], t[4], function(x, y, z, parede)
			if y == 0 or y == t[4] - 1 then
				return m.tijolo
			elseif parede then
				if x == 0 and z == -t[3] and y <= 2 then
					return "air"
				elseif y == t[4] then
					return (x + z) % 2 == 0 and m.ouro or "air"
				end
				return (y % 4 == 3 and (x == 0 or z == 0)) and m.vidro or m.tijolo
			elseif y == t[4] - 2 and x == 0 and z == 0 then
				return m.luz
			end
		end)
		for y = 1, 3 do
			obra.por(vector.offset(base, 0, t[4] + y, 0), y == 3 and m.luz or m.ouro)
		end
	end
	for z = -9, -2 do
		obra.por(vector.offset(centro, 0, 0, z), m.tapete)
	end
end

-- Ilha em forma de gota, com grama em cima.
function W.ilha(obra, centro, raio)
	local m = materiais()
	W.circulo(raio, function(x, z, d)
		local fundo = math.floor((1 - (d / raio) ^ 2) * raio * 0.7 + math.random() * 1.6)
		for y = 0, fundo do
			local bloco = y == 0 and m.grama or y < 3 and m.terra or m.pedra
			obra.por(vector.offset(centro, x, -y, z), bloco)
		end
	end)
end

function W.montanha(obra, centro, vulcao)
	local m = materiais()
	W.circulo(16, function(x, z, d)
		local topo = math.floor((1 - d / 16) * 20 + math.sin(x * 0.9) + math.cos(z * 0.8))
		if vulcao and d < 3.5 then
			topo = 14
		end
		for y = 0, topo do
			local bloco = m.pedra
			if vulcao then
				bloco = (d < 3 and y == topo) and m.lava or (math.random() < 0.3 and m.carvao or m.escura)
			elseif y > 14 then
				bloco = m.neve
			elseif y == topo and y < 9 then
				bloco = m.grama
			end
			obra.por(vector.offset(centro, x, y, z), bloco)
		end
	end)
end

-- Troca o chão, em onda, a partir do centro. fundo = quantas camadas.
function W.pintar(obra, centro, raio, fundo, escolher)
	W.circulo(raio, function(x, z, d)
		local y = obra.chao(centro.x + x, centro.y, centro.z + z)
		if not y then
			return
		end
		for i = 0, fundo - 1 do
			obra.por(vector.new(centro.x + x, y - i, centro.z + z), escolher(x, z, d, i))
		end
	end)
end

-- Transforma tudo que é sólido, inclusive árvores e construções.
function W.transformar_tudo(obra, centro, raio, escolher)
	W.circulo(raio, function(x, z)
		local chao
		for dy = 24, -14, -1 do
			obra.respirar()
			local pos = vector.offset(centro, x, dy, z)
			local def = core.registered_nodes[core.get_node(pos).name]
			if def and def.name ~= "air" and (def.walkable or def.liquidtype ~= "none") then
				obra.por(pos, escolher(def))
				if core.get_item_group(def.name, "leaves") == 0 and core.get_item_group(def.name, "tree") == 0 then
					chao = (chao or 0) + 1
					if chao >= 3 then
						return
					end
				end
			end
		end
	end)
end

-- Um planeta redondo, com núcleo, mares, neve nos polos, árvores e um anel.
function W.planeta(obra, centro, raio)
	local m = materiais()
	local agua = mat("default:ice", "mcl_core:ice")
	for y = -raio, raio do
		for x = -raio, raio do
			for z = -raio, raio do
				local d = math.sqrt(x * x + y * y + z * z)
				if d <= raio + 0.3 then
					local bloco = m.pedra
					if d < 3 then
						bloco = m.luz
					elseif d > raio - 1 then
						local mar = math.sin(x * 0.45 + 1) + math.cos(z * 0.4) + math.sin(y * 0.5)
						bloco = y < -raio * 0.8 and m.neve or mar > 0.9 and agua or m.grama
					elseif d > raio - 3 then
						bloco = m.terra
					end
					obra.por(vector.offset(centro, x, y, z), bloco)
				end
			end
		end
	end
	for _, p in ipairs({ { 6, 3 }, { -6, 4 }, { 5, -5 }, { -5, -5 } }) do
		local y = math.floor(math.sqrt(raio * raio - p[1] * p[1] - p[2] * p[2]) + 0.5)
		W.arvore(obra, vector.offset(centro, p[1], y, p[2]))
	end
	W.circulo(raio + 7, function(x, z, d)
		if d > raio + 3 then
			obra.por(vector.offset(centro, x, math.floor(x * 0.3 + 0.5), z), d > raio + 5 and m.ouro or m.vidro)
		end
	end)
end
