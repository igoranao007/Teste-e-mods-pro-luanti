-- Efeitos de tela: letreiro, tela branca e tremor.
local M = manopla_infinito

function M.letreiro(jogador, texto, cor, segundos)
	local nome = jogador:get_player_name()
	local id = jogador:hud_add({
		type = "text",
		position = { x = 0.5, y = 0.3 },
		alignment = { x = 0, y = 0 },
		size = { x = 3, y = 3 },
		number = tonumber(cor:sub(2), 16),
		text = texto,
		style = 1,
		z_index = 950,
	})
	core.after(segundos, function()
		local j = core.get_player_by_name(nome)
		if j then
			j:hud_remove(id)
		end
	end)
end

-- Cobre a tela de branco. Devolve a função que faz o branco sumir aos poucos.
function M.tela_branca(nome)
	local jogador = core.get_player_by_name(nome)
	if not jogador then
		return function() end
	end
	local function imagem(opacidade)
		return "manopla_infinito_branco.png^[opacity:" .. opacidade
	end
	local id = jogador:hud_add({
		type = "image",
		position = { x = 0.5, y = 0.5 },
		scale = { x = -100, y = -100 },
		text = imagem(255),
		z_index = 900,
	})
	return function(segundos)
		local passos = 8
		for i = 1, passos do
			core.after(i * segundos / passos, function()
				local j = core.get_player_by_name(nome)
				if not j then
					return
				end
				if i == passos then
					j:hud_remove(id)
				else
					j:hud_change(id, "text", imagem(math.floor(255 * (1 - i / passos))))
				end
			end)
		end
	end
end

-- Treme a câmera um pouquinho, sem mexer na mira. Zero para de tremer.
function M.tremer(jogador, forca)
	local function r()
		return (math.random() - 0.5) * forca
	end
	jogador:set_eye_offset(vector.new(r(), r(), r()), vector.new(r(), r(), r()))
end
