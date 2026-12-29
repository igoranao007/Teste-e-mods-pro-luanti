-- Os desejos: cada um tem um teste no texto e uma ação no mundo.
local M = manopla_infinito
local P, W, F = M.palavras, M.mundo, M.efeitos
local tem = P.tem

local ALCANCE = 40
local MAX_CRIATURAS = 25
local MAX_ITENS = 999
local METEORO = "manopla_infinito:meteoro"

local desejos = {}

-- quando(texto) diz se o desejo é esse. fazer(texto, jogador) devolve
-- true e uma mensagem, ou false e o motivo.
local function desejo(id, quando, fazer)
	desejos[#desejos + 1] = { id = id, quando = quando, fazer = fazer }
end

local function artigo(n, nome)
	return n .. "x " .. nome
end

-- Direção do olhar no plano, sempre num dos quatro lados.
local function lado(jogador)
	local dir = jogador:get_look_dir()
	if math.abs(dir.x) > math.abs(dir.z) then
		return vector.new(dir.x > 0 and 1 or -1, 0, 0), dir.x > 0 and 1 or 3
	end
	return vector.new(0, 0, dir.z > 0 and 1 or -1), dir.z > 0 and 0 or 2
end

local function na_frente(jogador, distancia)
	local dir, vezes = lado(jogador)
	return vector.round(jogador:get_pos()) + dir * distancia, vezes
end

local function construir(jogador, distancia, raio, fazer)
	local centro, vezes = na_frente(jogador, distancia)
	W.obra(jogador:get_player_name(), function(obra)
		obra.carregar(centro, raio, 30)
		local y = obra.chao(centro.x, centro.y, centro.z)
		centro = vector.new(centro.x, y or centro.y - 1, centro.z)
		obra.giro = { centro = centro, vezes = vezes }
		fazer(obra, centro)
	end)
end

-- Cria a criatura num lugar com chão. Devolve o objeto.
function M.invocar(nome, pos)
	for dy = 4, -6, -1 do
		local def = core.registered_nodes[core.get_node(vector.offset(pos, 0, dy - 1, 0)).name]
		if def and def.walkable then
			local obj = core.add_entity(vector.offset(pos, 0, dy + 0.5, 0), nome)
			if obj then
				M.explosao_de_luz(obj:get_pos(), "#ffd45e", 25, 2)
			end
			return obj
		end
	end
end

local function espalhar(jogador, n, perto, fazer)
	local dir = lado(jogador)
	local direita = vector.new(dir.z, 0, -dir.x)
	local por_fila = math.ceil(math.sqrt(n) * 1.4)
	for i = 0, n - 1 do
		local coluna = (i % por_fila) - (math.min(n, por_fila) - 1) / 2
		local fila = perto + math.floor(i / por_fila) * 2.2
		fazer(vector.round(jogador:get_pos() + dir * fila + direita * coluna * 2.2), i)
	end
end

local function falta_criatura(palavra)
	return false, "Este jogo não tem essa criatura (" .. palavra:trim() .. "). Instale um mod que tenha, e eu trago."
end

local function aumentar(obj, escala)
	local props = obj:get_properties()
	local caixa = {}
	for i, v in ipairs(props.collisionbox) do
		caixa[i] = v * escala
	end
	obj:set_properties({ visual_size = vector.multiply(props.visual_size, escala), collisionbox = caixa })
	obj:set_pos(vector.offset(obj:get_pos(), 0, -props.collisionbox[2] * (escala - 1), 0))
end

-- DESFAZER
desejo("desfazer", function(t)
	return tem(t, "desfaz", "desfac", "voltar ao normal", "volta ao normal", "volte ao normal", "tudo normal", "cancela")
end, function(t, jogador)
	local nome = jogador:get_player_name()
	local algum = F.desligar_todos(nome)
	if W.desfazer(nome) then
		algum = true
		while tem(t, "tudo", "todos") and W.desfazer(nome) do
			algum = true
		end
	end
	-- Os recomeços ficam em arquivo, então valem até depois de sair do jogo.
	if not algum then
		algum = M.recomeco.restaurar(nome)
	end
	if not algum then
		return false, "Não há nada para desfazer."
	end
	return true, "O mundo está voltando a ser como era."
end)

-- FIM DO MUNDO
local OCUPADO = "Calma! Um fim do mundo de cada vez."

desejo("incursao", function(t)
	return tem(t, "incurs", "doomsday", "fim do mundo", "apocalipse", "duas terras", "colisao de mundos")
end, function(_, jogador)
	if not M.finais.incursao(jogador) then
		return false, OCUPADO
	end
	return true, "Outra Terra está vindo. Guardei uma cópia do mundo: escreva desfaz para voltar."
end)

desejo("recomeco", function(t)
	return tem(t, "pucci", "padre", "jojo", "made in heaven", "reset", "reinici", "recomec")
		or (tem(t, "aceler") and tem(t, "tempo", "universo"))
end, function(_, jogador)
	if not M.finais.recomeco(jogador) then
		return false, OCUPADO
	end
	return true, "O universo vai recomeçar. Guardei uma cópia do mundo: escreva desfaz para voltar."
end)

-- DIMENSÃO
desejo("voltar", function(t)
	return tem(t, "volt", "sair", "me lev") and tem(t, "casa ", "dimens", "meu mundo", "mundo normal")
end, function(_, jogador)
	if not M.dimensao.voltar(jogador) then
		return false, "Você já está no mundo normal."
	end
	return true, "De volta para casa."
end)

desejo("dimensao", function(t)
	return tem(t, "dimens", "portal", "multiverso")
end, function(_, jogador)
	if M.dimensao.dentro(jogador:get_pos()) then
		return false, "Você já está na Dimensão Astral. O portal de volta fica no centro dela."
	end
	local nome = jogador:get_player_name()
	local lugar = na_frente(jogador, 5)
	local fechar = M.dimensao.abrir_portal(vector.offset(lugar, 0, -0.5, 0), core.dir_to_yaw(lado(jogador)))
	W.obra(nome, function() end).reverter = function()
		fechar()
		local j = core.get_player_by_name(nome)
		if j then
			M.dimensao.voltar(j)
		end
	end
	return true, "Uma dimensão nova nasceu. Entre no portal!"
end)

-- PLANETA: um mundo novo no céu, com o jogador em cima.
desejo("planeta", function(t)
	return tem(t, "planeta", "universo", "galaxia", "novo mundo", "mundo novo", "outro mundo")
end, function(_, jogador)
	local nome = jogador:get_player_name()
	local volta = jogador:get_pos()
	local raio = 12
	local centro = vector.offset(na_frente(jogador, 10), 0, 60, 0)
	local topo = vector.offset(centro, 0, raio + 1, 0)
	local obra = W.obra(nome, function(o)
		o.carregar(centro, 24, 24)
		W.planeta(o, centro, raio)
	end, function()
		local j = core.get_player_by_name(nome)
		if j then
			M.som("espaco", topo)
			j:set_pos(topo)
			F.ceu(j, {
				cor = "#05030f",
				estrelas = { visible = true, day_opacity = 1, count = 3000, scale = 1, star_color = "#dfe6ffff" },
			})
			F.gravidade(j, 0.35)
		end
	end)
	obra.reverter = function()
		local j = core.get_player_by_name(nome)
		if j then
			F.desligar(nome, "ceu")
			F.desligar(nome, "gravidade")
			if vector.distance(j:get_pos(), centro) < 40 then
				j:set_pos(volta)
			end
		end
	end
	return true, "Um planeta está nascendo no céu, e é todo seu. Aguente firme!"
end)

-- METEOROS
core.register_entity(METEORO, {
	initial_properties = {
		visual = "cube",
		visual_size = { x = 2.6, y = 2.6, z = 2.6 },
		textures = {
			"manopla_infinito_meteoro.png",
			"manopla_infinito_meteoro.png",
			"manopla_infinito_meteoro.png",
			"manopla_infinito_meteoro.png",
			"manopla_infinito_meteoro.png",
			"manopla_infinito_meteoro.png",
		},
		glow = 14,
		physical = false,
		pointable = false,
		static_save = false,
	},
	idade = 0,
	on_step = function(self, dt)
		local pos = self.object:get_pos()
		self.idade = self.idade + dt
		local def = core.registered_nodes[core.get_node(pos).name]
		if self.idade > 8 then
			self.object:remove()
		elseif def and def.walkable then
			self.object:remove()
			local jogador = core.get_player_by_name(self.dono or "")
			if jogador then
				M.explodir(jogador, pos, 12, 6, "#ff7a1f")
			end
			if self.ao_cair then
				self.ao_cair(vector.round(pos))
			end
		end
	end,
})

local function cratera(obra, centro, raio)
	for pos in M.cubo(centro, raio) do
		if vector.distance(pos, centro) <= raio + 0.2 then
			obra.por(pos, "air")
		end
	end
end

desejo("meteoros", function(t)
	return tem(t, "meteor", "asteroide", "cometa")
end, function(t, jogador)
	local nome = jogador:get_player_name()
	local n = math.min(P.quantos(t, 14), 40)
	local meio = na_frente(jogador, 24)
	local quedas = {}
	W.obra(nome, function(obra)
		local caidos = 0
		for i = 1, n do
			local alvo = vector.offset(meio, math.random(-16, 16), 0, math.random(-10, 16))
			local obj = core.add_entity(vector.offset(alvo, -12, 34, 8), METEORO)
			if obj then
				local ent = obj:get_luaentity()
				ent.dono = nome
				ent.ao_cair = function(pos)
					quedas[#quedas + 1] = pos
				end
				obj:set_velocity(vector.new(8, -23, -5))
				obj:set_rotation(vector.new(math.random(), math.random(), math.random()) * 3)
				core.add_particlespawner({
					amount = 90,
					time = 2,
					attached = obj,
					pos = { min = vector.new(-0.8, -0.8, -0.8), max = vector.new(0.8, 0.8, 0.8) },
					exptime = { min = 0.4, max = 0.9 },
					size = { min = 6, max = 12 },
					texture = "manopla_infinito_brilho.png^[multiply:#ff5a10",
					glow = 14,
				})
			end
			local ate = core.get_us_time() + (i == n and 3 or 0.45) * 1e6
			while core.get_us_time() < ate do
				while quedas[caidos + 1] do
					caidos = caidos + 1
					cratera(obra, quedas[caidos], 3)
				end
				coroutine.yield()
			end
		end
	end)
	return true, "Olhe para cima! Estão caindo " .. n .. " meteoros."
end)

-- CHUVA DE CRIATURAS OU DE ITENS
desejo("chuva_de", function(t)
	return tem(t, "chuva de ", "chover ", "chova ") and (P.criatura(t) or P.item(t)) ~= nil
end, function(t, jogador)
	local nome = jogador:get_player_name()
	local criatura = P.criatura(t)
	local item = not criatura and P.item(t)
	local n = math.min(P.quantos(t, criatura and 20 or 60), criatura and MAX_CRIATURAS or 200)
	for i = 1, n do
		core.after(i * 6 / n, function()
			local j = core.get_player_by_name(nome)
			if not j then
				return
			end
			local pos = vector.offset(na_frente(j, 9), math.random(-8, 8), 14, math.random(-8, 8))
			if item then
				core.add_item(pos, item)
				return
			end
			local obj = core.add_entity(pos, criatura)
			if not obj then
				return
			end
			-- Cai devagar, para não se machucar.
			local tempo = 0
			M.paralisar(obj, 12, {
				controlador = function(o, dt)
					tempo = tempo + dt
					if tempo > 0.4 and math.abs(o:get_velocity().y) < 1 then
						return nil
					end
					return vector.new(0, -7, 0)
				end,
			})
		end)
	end
	return true, "Está chovendo " .. (item and P.nome_do_item(item) or "bicho") .. "!"
end)

-- ILHA VOADORA, com casa ou castelo se for pedido
desejo("ilha", function(t)
	local alto = tem(t, "ceu ", "voand", "voador", "flutua", "nuve", "no ar ")
	return tem(t, "ilha") or (alto and tem(t, "castelo", "palacio", "casa ", "casinha", "mansao"))
end, function(t, jogador)
	local castelo = tem(t, "castelo", "palacio")
	local raio = castelo and 16 or 11
	local chao, vezes = na_frente(jogador, 30)
	local centro = vector.offset(chao, 0, 20, 0)
	W.obra(jogador:get_player_name(), function(obra)
		obra.carregar(centro, 20, 34)
		obra.giro = { centro = centro, vezes = vezes }
		W.ilha(obra, centro, raio)
		if castelo then
			W.castelo(obra, centro)
		else
			W.casa(obra, vector.offset(centro, 0, 0, 1))
			W.arvore(obra, vector.offset(centro, -7, 1, -3))
			W.arvore(obra, vector.offset(centro, 7, 1, -2))
		end
	end)
	return true, "Uma ilha voadora apareceu no céu. Mire nela com a Joia do Espaço para subir."
end)

-- CONSTRUÇÕES E NATUREZA
desejo("castelo", function(t)
	return tem(t, "castelo", "palacio")
end, function(_, jogador)
	construir(jogador, 24, 16, W.castelo)
	return true, "Seu castelo está subindo do chão."
end)

desejo("casa", function(t)
	return tem(t, "casa ", "casas ", "casinha", "mansao", "cabana")
end, function(_, jogador)
	construir(jogador, 11, 8, W.casa)
	return true, "Sua casa está pronta para morar."
end)

desejo("montanha", function(t)
	return tem(t, "vulcao", "vulcoes", "montanha", "morro")
end, function(t, jogador)
	local vulcao = tem(t, "vulc")
	construir(jogador, 30, 18, function(obra, centro)
		W.montanha(obra, centro, vulcao)
	end)
	return true, vulcao and "Um vulcão está nascendo. Não chegue perto da lava!" or "Uma montanha está subindo do chão."
end)

desejo("floresta", function(t)
	return tem(t, "florest", "arvore", "selva")
end, function(t, jogador)
	local n = math.min(P.quantos(t, tem(t, "arvore ") and 1 or 35), 60)
	local centro = na_frente(jogador, n == 1 and 6 or 20)
	W.obra(jogador:get_player_name(), function(obra)
		obra.carregar(centro, 20, 20)
		for _ = 1, n do
			local aberto = n == 1 and 0 or 16
			local x, z = centro.x + math.random(-aberto, aberto), centro.z + math.random(-aberto, aberto)
			local y = obra.chao(x, centro.y, z)
			if y then
				W.arvore(obra, vector.new(x, y + 1, z))
				obra.esperar(0.1)
			end
		end
	end)
	return true, n == 1 and "Nasceu uma árvore." or "Uma floresta está nascendo."
end)

-- EXÉRCITO: luta pelo jogador e depois vira pó
desejo("exercito", function(t)
	return tem(t, "exercito", "soldado", "tropa", "aliad", "lute", "lutando por mim", "me proteg", "me defend")
end, function(t, jogador)
	local criatura, palavra = P.criatura(t)
	if palavra and not criatura then
		return falta_criatura(palavra)
	end
	criatura = criatura or P.criatura(" golem ") or P.criatura(" monstro ")
	if not criatura then
		return false, "Este jogo não tem criaturas. Instale um mod de criaturas."
	end
	local n = math.min(P.quantos(t, 12), MAX_CRIATURAS)
	espalhar(jogador, n, 5, function(pos)
		local obj = M.invocar(criatura, pos)
		if obj then
			M.dominar(obj, jogador, 60)
			core.after(60, M.virar_po, obj)
		end
	end)
	M.som("mente", jogador:get_pos())
	return true, "Seu exército está pronto. Ele luta por você durante 60 segundos."
end)

-- CRIATURAS VIRAM OVELHAS
desejo("ovelhas", function(t)
	return tem(t, "vir", "transform") and tem(t, "ovelha") and not tem(t, "me ", "eu ")
end, function(_, jogador)
	local alvos = M.alvos_perto(jogador:get_pos(), ALCANCE, jogador, true)
	if #alvos == 0 then
		return false, "Não há criaturas por perto."
	end
	for _, obj in ipairs(alvos) do
		M.virar_ovelha(obj, 60)
	end
	return true, #alvos .. " criatura(s) viraram ovelhas por 60 segundos."
end)

-- SUMIR COM AS CRIATURAS
desejo("sumir", function(t)
	return tem(t, "mat", "elimin", "som", "sum", "acab", "destru", "destro", "apag")
		and tem(t, "monstro", "inimig", "bicho", "criatura", "animais", "zumbi", "todos ")
end, function(t, jogador)
	local so_maus = tem(t, "monstro", "inimig", "zumbi")
	local n = 0
	for _, obj in ipairs(M.alvos_perto(jogador:get_pos(), ALCANCE, jogador, true)) do
		if not so_maus or obj:get_luaentity().type == "monster" then
			n = n + 1
			M.paralisar(obj, 6)
			core.after(math.random() * 1.5, M.virar_po, obj)
		end
	end
	if n == 0 then
		return false, "Não há nenhuma criatura dessas por perto."
	end
	return true, n .. " criatura(s) viraram pó."
end)

-- DESTRUIR O LUGAR
desejo("destruir", function(t)
	return tem(t, "destru", "destro", "explo", "apag", "buraco", "cratera") and not tem(t, "sol ", "lua ")
end, function(_, jogador)
	local centro = na_frente(jogador, 20)
	W.obra(jogador:get_player_name(), function(obra)
		M.explosao_de_luz(centro, "#ffffff", 200, 14)
		M.som("poder", jogador:get_pos())
		W.circulo(14, function(x, z, d)
			local fundo = math.floor(math.sqrt(14 * 14 - d * d) * 0.6)
			for y = 18, -fundo, -1 do
				obra.por(vector.offset(centro, x, y, z), "air")
			end
		end)
	end)
	return true, "Esse lugar deixou de existir."
end)

-- TAMANHO
desejo("tamanho", function(t)
	return tem(t, "gigant", "enorme", "crescer", "minuscul", "encolh", "miniatura", "tamanho de")
		and not tem(t, "lua ", "sol ")
end, function(t, jogador)
	local criatura, palavra = P.criatura(t)
	if palavra then
		if not criatura then
			return falta_criatura(palavra)
		end
		local pequeno = tem(t, "minuscul", "miniatura")
		espalhar(jogador, math.min(P.quantos(t, 1), 6), 9, function(pos)
			local obj = M.invocar(criatura, pos)
			if obj then
				aumentar(obj, pequeno and 0.4 or 4)
			end
		end)
		return true, pequeno and "Que coisinha pequena!" or "Olha o tamanho disso!"
	end
	local pequeno = tem(t, "minuscul", "encolh", "miniatura", "formiga")
	F.tamanho(jogador, pequeno and 0.3 or 5)
	return true, pequeno and "Você ficou minúsculo." or "Você virou um gigante!"
end)

-- CÉU, HORA E CLIMA
local function mudar_hora(jogador, hora)
	local antes = core.get_timeofday()
	core.set_timeofday(hora)
	W.obra(jogador:get_player_name(), function() end).reverter = function()
		core.set_timeofday(antes)
	end
end

desejo("astro", function(t)
	return tem(t, "lua ", "sol ") and tem(t, "gigant", "enorme", "grande", "vermelh")
end, function(t, jogador)
	-- Usa a lua e o sol do próprio jogo, só que maiores. Se o jogo não tem
	-- imagem para eles (no Minetest Game são quadrados lisos), usa a do mod.
	local cor = tem(t, "vermelh") and "^[multiply:#ff3020" or ""
	local proprios = core.global_exists("mcl_weather") and cor == ""
	local function maior(atual, imagem)
		return {
			visible = true,
			scale = proprios and atual.scale * 5 or 9,
			texture = not proprios and "manopla_infinito_" .. imagem .. ".png" .. cor or nil,
		}
	end
	if tem(t, "lua ") then
		F.ceu(jogador, { lua = maior(jogador:get_moon(), "lua"), sem_nuvens = true })
		mudar_hora(jogador, 0.86)
		return true, "Olhe para o céu: a lua está enorme."
	end
	F.ceu(jogador, { sol = maior(jogador:get_sun(), "sol"), sem_nuvens = true })
	mudar_hora(jogador, 0.3)
	return true, "Olhe para o céu: o sol está enorme."
end)

local HORAS = {
	{ palavras = { "noite", "anoitec", "escur", "madrugada" }, hora = 0, texto = "Anoiteceu." },
	{ palavras = { "amanhec", "nascer do sol", "manha " }, hora = 0.23, texto = "O sol está nascendo." },
	{ palavras = { "por do sol", "entardec", "tarde " }, hora = 0.76, texto = "O sol está se pondo." },
	{ palavras = { "dia ", "meio-dia", "sol " }, hora = 0.5, texto = "Agora é dia." },
}

desejo("hora", function(t)
	for _, h in ipairs(HORAS) do
		if tem(t, unpack(h.palavras)) then
			return true
		end
	end
	return false
end, function(t, jogador)
	for _, h in ipairs(HORAS) do
		if tem(t, unpack(h.palavras)) then
			mudar_hora(jogador, h.hora)
			return true, h.texto
		end
	end
end)

local CORES = {
	vermelh = "#c02020", rox = "#6a2ac0", ros = "#ff8ac8", verde = "#2fae50", amarel = "#ffd84a",
	laranja = "#ff8a30", pret = "#000000", branc = "#ffffff", azul = "#3a8cff", dourad = "#e0b030",
}

desejo("cor_do_ceu", function(t)
	return tem(t, "ceu ")
end, function(t, jogador)
	for cor, valor in pairs(CORES) do
		if tem(t, cor) then
			F.ceu(jogador, { cor = valor })
			return true, "O céu mudou de cor."
		end
	end
	return false, "Diga uma cor para o céu, como: céu roxo."
end)

desejo("clima", function(t)
	return tem(t, "chuva ", "chover ", "tempestade", "nevar", "neve caindo", "parar de chover")
end, function(t)
	if not core.global_exists("mcl_weather") then
		return false, "Este jogo não tem chuva. Peça uma chuva de ovelhas ou de meteoros!"
	end
	local clima = tem(t, "par", "sem ") and "none"
		or tem(t, "tempestade") and "thunder"
		or tem(t, "nev") and "snow"
		or "rain"
	mcl_weather.change_weather(clima)
	return true, "O clima mudou."
end)

-- TEMPO PARADO
desejo("parar_tempo", function(t)
	return tem(t, "tempo ") and tem(t, "par", "congel")
end, function(_, jogador)
	M.som("tempo", jogador:get_pos())
	M.parar_tempo(jogador:get_pos(), jogador:get_player_name())
	return true, "O tempo parou por 8 segundos."
end)

-- TRANSFORMAR O MUNDO
desejo("transformar", function(t)
	return tem(t, "transform", "vir", "troc", "mundo", "tudo", "chao", "congel") and P.bloco(t:match(" em( .*)$") or t) ~= nil
end, function(t, jogador)
	local bloco = P.bloco(t:match(" em( .*)$") or t)
	local def = core.registered_nodes[bloco]
	local liquido = def.liquidtype ~= "none"
	local centro = vector.round(jogador:get_pos())
	W.obra(jogador:get_player_name(), function(obra)
		obra.carregar(centro, ALCANCE, 30)
		local function escolher(_, _, d)
			-- Sobra um pedaço de chão para o jogador não cair na lava.
			return not (liquido and d < 4) and bloco or nil
		end
		if liquido or tem(t, "chao") then
			W.pintar(obra, centro, ALCANCE, liquido and 1 or 2, escolher)
		else
			W.transformar_tudo(obra, centro, ALCANCE, function()
				return bloco
			end)
		end
	end)
	return true, "Tudo em volta está virando " .. P.nome_do_item(bloco) .. "."
end)

-- O PRÓPRIO JOGADOR
desejo("voar", function(t)
	return tem(t, "voar", "voe ", "asas")
end, function(_, jogador)
	F.voar(jogador)
	return true, "Você pode voar! Ligue o voo no botão de voar da tela, ou na tecla K."
end)

desejo("gravidade", function(t)
	return tem(t, "gravidade", "pular ", "pulo", "astronauta")
end, function(_, jogador)
	F.gravidade(jogador, 0.2)
	return true, "A gravidade ficou fraquinha, como na lua."
end)

desejo("velocidade", function(t)
	return tem(t, "veloc", "rapid", "correr", "flash")
end, function(_, jogador)
	F.andar(jogador, { speed = 4 })
	return true, "Você ficou super rápido!"
end)

desejo("invencivel", function(t)
	return tem(t, "invenciv", "imortal", "nao morrer", "nunca morrer")
end, function(_, jogador)
	F.invencivel(jogador)
	return true, "Nada mais machuca você."
end)

desejo("cura", function(t)
	return tem(t, "cura", "vida ", "vida cheia", "saude")
end, function(_, jogador)
	jogador:set_hp(jogador:get_properties().hp_max)
	M.som("alma", jogador:get_pos())
	return true, "Você está com a vida cheia."
end)

-- CRIATURAS E ITENS
desejo("criatura", function(t)
	return select(2, P.criatura(t)) ~= nil
end, function(t, jogador)
	local criatura, palavra = P.criatura(t)
	if not criatura then
		return falta_criatura(palavra)
	end
	local n = math.min(P.quantos(t, 1), MAX_CRIATURAS)
	espalhar(jogador, n, 5, function(pos)
		M.invocar(criatura, pos)
	end)
	return true, n == 1 and "Apareceu na sua frente." or "Apareceram " .. n .. " na sua frente."
end)

desejo("item", function(t)
	return (P.item(t) or P.bloco(t)) ~= nil
end, function(t, jogador)
	local item = P.item(t) or P.bloco(t)
	local maximo = ItemStack(item):get_stack_max()
	local n = math.min(P.quantos(t, 1), MAX_ITENS, maximo * 32)
	local resta = n
	while resta > 0 do
		local pilha = ItemStack(item)
		pilha:set_count(math.min(resta, maximo))
		resta = resta - pilha:get_count()
		local sobra = jogador:get_inventory():add_item("main", pilha)
		if not sobra:is_empty() then
			core.add_item(jogador:get_pos(), sobra)
		end
	end
	return true, "Você ganhou " .. artigo(n, P.nome_do_item(item)) .. "."
end)

local function brilho(jogador)
	local pos = jogador:get_pos()
	for i, id in ipairs(M.ordem) do
		core.after(i * 0.12, function()
			core.add_particlespawner({
				amount = 24,
				time = 0.5,
				pos = { min = vector.offset(pos, -3, 0, -3), max = vector.offset(pos, 3, 0.3, 3) },
				vel = { min = vector.new(-1, 3, -1), max = vector.new(1, 7, 1) },
				exptime = { min = 0.6, max = 1.2 },
				size = { min = 1, max = 2.5 },
				texture = "manopla_infinito_brilho.png^[multiply:" .. M.joias[id].cor,
				glow = 14,
			})
		end)
	end
	M.som("desejo", pos)
end

-- Acha qual desejo combina com um trecho já limpo.
function M.entender(trecho)
	for _, d in ipairs(desejos) do
		if d.quando(trecho) then
			return d
		end
	end
end

-- Realiza tudo que está escrito. Devolve quantas partes deram certo.
function M.desejar(jogador, texto)
	local certos = 0
	for _, parte in ipairs(P.partes(texto:sub(1, 300))) do
		local d = M.entender(parte)
		if d then
			local ok, mensagem = d.fazer(parte, jogador)
			M.avisar(jogador, mensagem)
			certos = certos + (ok and 1 or 0)
		else
			M.avisar(jogador, 'A manopla não entendeu "' .. parte:trim() .. '". Tente com outras palavras.')
		end
	end
	if certos > 0 then
		brilho(jogador)
	end
	return certos
end
