-- Joias como itens e os minérios que as escondem no subsolo.
local M = manopla_infinito

local pedra, textura, topo, sons = "mapgen_stone", "manopla_infinito_pedra.png", -100, nil
local hospedeiros = { "mapgen_stone" }

if core.get_modpath("mcl_core") then
	pedra, textura, topo = "mcl_core:stone", "default_stone.png", 0
	hospedeiros = { pedra }
	if core.registered_nodes["mcl_deepslate:deepslate"] then
		hospedeiros[2] = "mcl_deepslate:deepslate"
	end
	if core.global_exists("mcl_sounds") then
		sons = mcl_sounds.node_sound_stone_defaults()
	end
elseif core.get_modpath("default") then
	pedra, textura = "default:stone", "default_stone.png"
	hospedeiros = { pedra }
	sons = default.node_sound_stone_defaults()
end
M.topo_minerios = topo

for _, id in ipairs(M.ordem) do
	local joia = M.joias[id]
	local item = "manopla_infinito:joia_" .. id
	local minerio = "manopla_infinito:minerio_" .. id

	core.register_craftitem(item, {
		description = core.colorize(joia.cor, joia.nome) .. "\n" .. joia.resumo,
		short_description = joia.nome,
		inventory_image = "manopla_infinito_joia_" .. id .. ".png",
		stack_max = 1,
		light_source = 8,
		groups = { joia_infinito = 1 },
	})

	core.register_node(minerio, {
		description = "Minério da " .. joia.nome,
		tiles = { textura .. "^(manopla_infinito_minerio.png^[multiply:" .. joia.cor .. ")" },
		paramtype = "light",
		light_source = 6,
		is_ground_content = false,
		groups = { cracky = 1, pickaxey = 4, building_block = 1, material_stone = 1 },
		drop = item,
		sounds = sons,
		_mcl_hardness = 3,
		_mcl_blast_resistance = 1200,
	})

	core.register_ore({
		ore_type = "scatter",
		ore = minerio,
		wherein = hospedeiros,
		clust_scarcity = 22 * 22 * 22,
		clust_num_ores = 1,
		clust_size = 1,
		y_max = topo,
		y_min = -31000,
	})
end
