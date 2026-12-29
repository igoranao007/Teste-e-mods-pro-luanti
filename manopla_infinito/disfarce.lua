-- Muda a aparência de uma criatura sem trocar a criatura:
-- o corpo fica transparente e um modelo novo é preso no lugar.
local M = manopla_infinito
local DISFARCE = "manopla_infinito:disfarce"

core.register_entity(DISFARCE, {
	initial_properties = {
		visual = "mesh",
		mesh = "manopla_infinito_ovelha.obj",
		textures = { "manopla_infinito_ovelha.png" },
		visual_size = { x = 10, y = 10, z = 10 },
		physical = false,
		pointable = false,
		static_save = false,
	},
	-- Se a criatura some, o disfarce some junto.
	on_step = function(self)
		if not self.object:get_attach() then
			self.object:remove()
		end
	end,
})

-- modelo: "ovelha" ou "blocos". Devolve a função que desfaz o disfarce.
function M.disfarcar(obj, modelo)
	local props = obj:get_properties()
	local corpo = core.add_entity(obj:get_pos(), DISFARCE)
	if not corpo then
		return function() end
	end
	corpo:set_properties({
		mesh = "manopla_infinito_" .. modelo .. ".obj",
		textures = { "manopla_infinito_" .. modelo .. ".png" },
	})
	corpo:set_attach(obj, "", vector.new(0, props.collisionbox[2] * 10, 0), vector.zero())
	local invisivel = {}
	for i = 1, math.max(1, #props.textures) do
		invisivel[i] = "blank.png"
	end
	obj:set_properties({ textures = invisivel })
	return function()
		if corpo:is_valid() then
			corpo:remove()
		end
		if obj:is_valid() then
			obj:set_properties({ textures = props.textures })
		end
	end
end
