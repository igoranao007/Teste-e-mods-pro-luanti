-- Refaz o terreno em volta como no dia em que o mundo nasceu.
-- Antes, guarda uma cópia num arquivo: blocos, baús, placas e fornalhas.
local M = manopla_infinito
M.recomeco = {}
local R = M.recomeco

local guardado = core.get_mod_storage()
local LADO = 3 -- pedaços de 16 blocos para cada lado
local ABAIXO, ACIMA = 2, 4

local function arquivo(id)
	return core.get_worldpath() .. "/manopla_infinito_copia_" .. id .. ".bin"
end

local function ler_lista()
	return core.deserialize(guardado:get_string("copias")) or {}
end

local function gravar_lista(lista)
	guardado:set_string("copias", core.serialize(lista))
end

local function pedacos(centro)
	local c = vector.floor(centro / 16)
	local lista = {}
	for x = -LADO, LADO do
		for z = -LADO, LADO do
			for y = -ABAIXO, ACIMA do
				lista[#lista + 1] = (c + vector.new(x, y, z)) * 16
			end
		end
	end
	return lista
end

local function cantos(centro)
	local lista = pedacos(centro)
	return lista[1], vector.offset(lista[#lista], 15, 15, 15)
end

local function copiar_pedaco(p)
	local fim = vector.offset(p, 15, 15, 15)
	local vm = core.get_voxel_manip()
	local emin, emax = vm:read_from_map(p, fim)
	local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
	local ids, param2 = vm:get_data(), vm:get_param2_data()
	local nomes, indice, bytes = {}, {}, {}
	for i in area:iterp(p, fim) do
		local id = ids[i]
		if not indice[id] then
			nomes[#nomes + 1] = core.get_name_from_content_id(id)
			indice[id] = #nomes
		end
		local k = indice[id]
		bytes[#bytes + 1] = string.char(math.floor(k / 256), k % 256, param2[i])
	end
	local metas = {}
	for _, pos in ipairs(core.find_nodes_with_meta(p, fim)) do
		local tabela = core.get_meta(pos):to_table() or { fields = {}, inventory = {} }
		for _, lista in pairs(tabela.inventory) do
			for i, pilha in ipairs(lista) do
				lista[i] = pilha:to_string()
			end
		end
		local relogio = core.get_node_timer(pos)
		metas[#metas + 1] = {
			pos = pos,
			tabela = tabela,
			timer = relogio:is_started() and { relogio:get_timeout(), relogio:get_elapsed() } or nil,
		}
	end
	return { p = p, nomes = nomes, blocos = table.concat(bytes), metas = metas }
end

local function devolver_pedaco(pedaco)
	local p = vector.copy(pedaco.p)
	local fim = vector.offset(p, 15, 15, 15)
	-- Apaga o que os blocos novos guardam, para não misturar com o antigo.
	for _, pos in ipairs(core.find_nodes_with_meta(p, fim)) do
		core.get_meta(pos):from_table(nil)
	end
	local vm = core.get_voxel_manip()
	local emin, emax = vm:read_from_map(p, fim)
	local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
	local ids, param2 = vm:get_data(), vm:get_param2_data()
	local conteudo = {}
	for i, nome in ipairs(pedaco.nomes) do
		conteudo[i] = core.registered_nodes[nome] and core.get_content_id(nome) or core.CONTENT_AIR
	end
	local b = 1
	for i in area:iterp(p, fim) do
		local alto, baixo, p2 = pedaco.blocos:byte(b, b + 2)
		ids[i], param2[i] = conteudo[alto * 256 + baixo], p2
		b = b + 3
	end
	vm:set_data(ids)
	vm:set_param2_data(param2)
	vm:write_to_map(true)
	for _, m in ipairs(pedaco.metas) do
		local pos = vector.copy(m.pos)
		core.get_meta(pos):from_table(m.tabela)
		if m.timer then
			core.get_node_timer(pos):set(m.timer[1], m.timer[2])
		end
	end
end

-- Guarda a cópia dentro de uma obra. Devolve o número dela, ou nil se não deu.
function R.guardar(obra, nome, centro)
	local copia = {}
	for _, p in ipairs(pedacos(centro)) do
		obra.respirar()
		if not core.is_area_protected(p, vector.offset(p, 15, 15, 15), nome, 5) then
			copia[#copia + 1] = copiar_pedaco(p)
		end
	end
	local id = guardado:get_int("ultima_copia") + 1
	local dados = core.compress(core.serialize(copia), "zstd")
	if not core.safe_file_write(arquivo(id), dados) then
		return nil
	end
	guardado:set_int("ultima_copia", id)
	local lista = ler_lista()
	lista[#lista + 1] = { id = id, nome = nome, centro = centro }
	gravar_lista(lista)
	local partes = {}
	for i, pedaco in ipairs(copia) do
		partes[i] = pedaco.p
	end
	return id, partes
end

local function tirar_da_lista(id)
	local lista = ler_lista()
	for i = #lista, 1, -1 do
		if lista[i].id == id then
			table.remove(lista, i)
		end
	end
	gravar_lista(lista)
	os.remove(arquivo(id))
end
R.esquecer = tirar_da_lista

-- Apaga e recria o terreno. Só chame depois de guardar.
function R.refazer(obra, centro, partes)
	for _, p in ipairs(partes) do
		obra.respirar()
		core.delete_area(p, vector.offset(p, 15, 15, 15))
	end
	local a, b = cantos(centro)
	local pronto = false
	core.emerge_area(a, b, function(_, _, restam)
		pronto = restam == 0
	end)
	while not pronto do
		coroutine.yield()
	end
end

-- Devolve tudo como estava na cópia. Sem número, usa a última do jogador.
function R.restaurar(nome, id)
	local lista = ler_lista()
	for i = #lista, 1, -1 do
		local item = lista[i]
		if item.nome == nome and (not id or item.id == id) then
			local f = io.open(arquivo(item.id), "rb")
			local dados = f and f:read("*a")
			if f then
				f:close()
			end
			local copia = dados and core.deserialize(core.decompress(dados, "zstd"))
			if not copia then
				return false
			end
			M.mundo.rodar(function(obra)
				-- O que vem do arquivo é tabela simples: vector.copy devolve o vetor.
				local a, b = cantos(vector.copy(item.centro))
				local pronto = false
				core.emerge_area(a, b, function(_, _, restam)
					pronto = restam == 0
				end)
				while not pronto do
					coroutine.yield()
				end
				for _, pedaco in ipairs(copia) do
					obra.respirar()
					local p = vector.copy(pedaco.p)
					core.load_area(p, vector.offset(p, 15, 15, 15))
					devolver_pedaco(pedaco)
				end
				-- A cópia só sai da lista depois que tudo voltou.
				tirar_da_lista(item.id)
			end)
			return true
		end
	end
	return false
end
