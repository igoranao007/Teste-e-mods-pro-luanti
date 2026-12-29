-- Entende o que o jogador escreveu: limpa o texto e acha blocos, itens e criaturas pelo nome.
local M = manopla_infinito
M.palavras = {}
local P = M.palavras

local ACENTOS = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a",
	["é"] = "e", ["ê"] = "e", ["É"] = "e", ["Ê"] = "e",
	["í"] = "i", ["Í"] = "i",
	["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o",
	["ú"] = "u", ["ü"] = "u", ["Ú"] = "u",
	["ç"] = "c", ["Ç"] = "c",
}

-- "Quero DEZ Ovelhas!" vira " quero dez ovelhas "
function P.limpar(texto)
	texto = texto:gsub("[\195][\128-\191]", ACENTOS):lower()
	texto = texto:gsub("[^%w%-]", " "):gsub("%s+", " ")
	return " " .. texto:match("^%s*(.-)%s*$") .. " "
end

-- Procura começos de palavra: tem(t, "gigant") acha "gigante" e "gigantesco".
-- Com espaço no fim, a palavra precisa ser igual.
function P.tem(texto, ...)
	for _, inicio in ipairs({ ... }) do
		if texto:find(" " .. inicio, 1, true) then
			return true
		end
	end
	return false
end

local NUMEROS = {
	um = 1, uma = 1, dois = 2, duas = 2, tres = 3, quatro = 4, cinco = 5, seis = 6, sete = 7,
	oito = 8, nove = 9, dez = 10, doze = 12, quinze = 15, vinte = 20, trinta = 30, cinquenta = 50,
	cem = 100, mil = 1000, varios = 8, varias = 8, muitos = 12, muitas = 12, monte = 12,
}

function P.quantos(texto, padrao)
	local n = texto:match(" (%d+) ")
	if n then
		return math.max(1, tonumber(n))
	end
	for palavra in texto:gmatch("%w+") do
		if NUMEROS[palavra] then
			return NUMEROS[palavra]
		end
	end
	return padrao
end

-- "espadas" e "espada" precisam ser a mesma coisa.
local function singular(p)
	if #p > 3 then
		if p:sub(-3) == "oes" or p:sub(-3) == "aes" then
			return p:sub(1, -4) .. "ao"
		elseif p:sub(-3) == "res" or p:sub(-3) == "zes" then
			return p:sub(1, -3)
		elseif p:sub(-1) == "s" then
			return p:sub(1, -2)
		end
	end
	return p
end

-- Materiais mais pedidos, com os nomes de cada jogo.
local MATERIAIS = {
	{ palavras = { "ouro", "dourad" }, nomes = { "default:goldblock", "mcl_core:goldblock" } },
	{ palavras = { "diamante" }, nomes = { "default:diamondblock", "mcl_core:diamondblock" } },
	{ palavras = { "esmeralda" }, nomes = { "mcl_core:emeraldblock" } },
	{ palavras = { "ferro", "metal", "aco " }, nomes = { "default:steelblock", "mcl_core:ironblock" } },
	{ palavras = { "gelo", "congel", "gelad" }, nomes = { "default:ice", "mcl_core:ice" } },
	{ palavras = { "neve" }, nomes = { "default:snowblock", "mcl_core:snowblock" } },
	{ palavras = { "lava", "fogo" }, nomes = { "default:lava_source", "mcl_core:lava_source" } },
	{ palavras = { "agua" }, nomes = { "default:water_source", "mcl_core:water_source" } },
	{ palavras = { "obsidiana" }, nomes = { "default:obsidian", "mcl_core:obsidian" } },
	{ palavras = { "vidro", "cristal" }, nomes = { "default:glass", "mcl_core:glass" } },
	{ palavras = { "areia", "deserto" }, nomes = { "default:sand", "mcl_core:sand" } },
	{ palavras = { "grama" }, nomes = { "default:dirt_with_grass", "mcl_core:dirt_with_grass" } },
	{ palavras = { "terra " }, nomes = { "default:dirt", "mcl_core:dirt" } },
	{ palavras = { "tijolo" }, nomes = { "default:brick", "mcl_core:brick_block" } },
	{ palavras = { "madeira" }, nomes = { "default:wood", "mcl_trees:wood_oak", "mcl_core:wood" } },
	{ palavras = { "folha" }, nomes = { "default:leaves", "mcl_core:leaves" } },
	{ palavras = { "carvao" }, nomes = { "default:coalblock", "mcl_core:coalblock" } },
	{ palavras = { "doce", "algodao", "rosa " }, nomes = { "wool:pink", "mcl_wool:pink" } },
	{ palavras = { "la " }, nomes = { "wool:white", "mcl_wool:white" } },
	{ palavras = { "pedra" }, nomes = { "default:stone", "mcl_core:stone" } },
}

function P.primeiro(nomes)
	for _, nome in ipairs(nomes) do
		if core.registered_nodes[nome] then
			return nome
		end
	end
end

local CRIATURAS = {
	{ palavras = { "golem de cristal", "golens de cristal" }, nomes = { "manopla_infinito:golem" } },
	{ palavras = { "rastejante" }, nomes = { "manopla_infinito:rastejante" } },
	{ palavras = { "medusa", "agua-viva", "agua viva" }, nomes = { "manopla_infinito:medusa" } },
	{ palavras = { "saltitante" }, nomes = { "manopla_infinito:saltitante" } },
	{ palavras = { "ovelha", "carneir" }, nomes = { "mobs_mc:sheep", "mobs_animal:sheep_white" } },
	{ palavras = { "vaca", "boi " }, nomes = { "mobs_mc:cow", "mobs_animal:cow" } },
	{ palavras = { "porco", "porqu" }, nomes = { "mobs_mc:pig", "mobs_animal:pumba" } },
	{ palavras = { "galinha", "frango" }, nomes = { "mobs_mc:chicken", "mobs_animal:chicken" } },
	{ palavras = { "coelh" }, nomes = { "mobs_mc:rabbit", "mobs_animal:bunny" } },
	{ palavras = { "gat" }, nomes = { "mobs_mc:cat", "mobs_animal:kitten" } },
	{ palavras = { "cachorr", "cao ", "caes " }, nomes = { "mobs_mc:dog", "mobs_mc:wolf" } },
	{ palavras = { "lobo" }, nomes = { "mobs_mc:wolf" } },
	{ palavras = { "cavalo" }, nomes = { "mobs_mc:horse" } },
	{ palavras = { "abelha" }, nomes = { "mobs_animal:bee" } },
	{ palavras = { "panda" }, nomes = { "mobs_animal:panda" } },
	{ palavras = { "pinguim", "pinguin" }, nomes = { "mobs_animal:penguin" } },
	{ palavras = { "rato" }, nomes = { "mobs_animal:rat" } },
	{ palavras = { "urso" }, nomes = { "mobs_mc:polar_bear", "mobs_animal:panda" } },
	{ palavras = { "aldeao", "aldeoes" }, nomes = { "mobs_mc:villager" } },
	{ palavras = { "golem", "golen" }, nomes = { "mobs_mc:iron_golem", "mobs_monster:stone_monster", "manopla_infinito:golem" } },
	{ palavras = { "dragao", "dragoes" }, nomes = { "mobs_mc:enderdragon" } },
	{ palavras = { "zumbi" }, nomes = { "mobs_mc:zombie", "mobs_monster:dirt_monster" } },
	{ palavras = { "esqueleto" }, nomes = { "mobs_mc:skeleton" } },
	{ palavras = { "aranha" }, nomes = { "mobs_mc:spider", "mobs_monster:spider" } },
	{ palavras = { "bruxa" }, nomes = { "mobs_mc:witch" } },
	{ palavras = { "slime", "gosma" }, nomes = { "mobs_mc:slime_big" } },
	{ palavras = { "monstro" }, nomes = { "mobs_mc:zombie", "mobs_monster:dirt_monster", "manopla_infinito:rastejante" } },
	{ palavras = { "bicho", "anima" }, nomes = { "mobs_mc:pig", "mobs_animal:sheep_white", "manopla_infinito:saltitante" } },
}

local function achar(texto, lista, registrados)
	for _, linha in ipairs(lista) do
		for _, palavra in ipairs(linha.palavras) do
			if P.tem(texto, palavra) then
				for _, nome in ipairs(linha.nomes) do
					if registrados[nome] then
						return nome, palavra
					end
				end
				return nil, palavra
			end
		end
	end
end

-- Uma de cada espécie que existe neste jogo, menos as grandes demais.
function P.todas_as_criaturas()
	local lista = {}
	for _, linha in ipairs(CRIATURAS) do
		for _, nome in ipairs(linha.nomes) do
			if core.registered_entities[nome] and nome ~= "mobs_mc:enderdragon" then
				if table.indexof(lista, nome) < 0 then
					lista[#lista + 1] = nome
				end
				break
			end
		end
	end
	return lista
end

function P.criatura(texto)
	return achar(texto, CRIATURAS, core.registered_entities)
end

local LIGACAO = { de = true, ["do"] = true, da = true, com = true, of = true, the = true, em = true }

-- Índice com o nome de tudo que existe no jogo, em português e em inglês.
local indice

local function criar_indice()
	indice = {}
	for nome, def in pairs(core.registered_items) do
		if nome ~= "" and (def.description or "") ~= "" and core.get_item_group(nome, "not_in_creative_inventory") == 0 then
			local vistos = {}
			for _, lingua in ipairs({ "pt_BR", "pt", "en" }) do
				local texto = core.get_translated_string(lingua, def.description)
				texto = core.strip_colors(texto):match("^[^\n]*") or ""
				local palavras = {}
				for p in P.limpar(texto):gmatch("%w+") do
					if not LIGACAO[p] then
						palavras[#palavras + 1] = singular(p)
					end
				end
				local chave = table.concat(palavras, " ")
				if chave ~= "" and not vistos[chave] then
					vistos[chave] = true
					indice[#indice + 1] = { nome = nome, palavras = palavras }
				end
			end
		end
	end
	-- Ordem fixa, para o mesmo desejo dar sempre a mesma coisa.
	table.sort(indice, function(a, b)
		return a.nome < b.nome
	end)
end

-- Acha o item cujo nome mais combina com o texto.
function P.item(texto, so_blocos)
	if not indice then
		criar_indice()
	end
	local pedidas = {}
	for p in texto:gmatch("%w+") do
		pedidas[singular(p)] = true
	end
	local melhor, nota = nil, 0
	for _, entrada in ipairs(indice) do
		if not so_blocos or core.registered_nodes[entrada.nome] then
			local certas = 0
			for _, p in ipairs(entrada.palavras) do
				if pedidas[p] then
					certas = certas + 1
				end
			end
			-- Todas as palavras do nome precisam estar no desejo.
			if certas == #entrada.palavras and certas > nota then
				melhor, nota = entrada.nome, certas
			end
		end
	end
	return melhor
end

function P.bloco(texto)
	return achar(texto, MATERIAIS, core.registered_nodes) or P.item(texto, true)
end

function P.nome_do_item(nome)
	local def = core.registered_items[nome]
	local texto = def and core.get_translated_string("pt_BR", def.description) or nome
	return core.strip_colors(texto):match("^[^\n]*")
end

-- Separa "quero voar e um castelo, com chuva" em partes.
-- O "é" com acento não separa nada.
function P.partes(texto)
	local partes = {}
	for trecho in texto:gsub("%s[eE]%s", ","):gmatch("[^,;.!\n]+") do
		local limpo = P.limpar(trecho)
		if limpo:find("%w") then
			partes[#partes + 1] = limpo
		end
	end
	return partes
end
