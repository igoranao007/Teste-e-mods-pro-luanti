-- A tela onde o jogador escreve o desejo.
local M = manopla_infinito
local TELA = "manopla_infinito:desejo"

-- Ideias para tocar, sem precisar digitar no celular.
local IDEIAS = {
	"Quero 10 diamantes",
	"Lua gigante",
	"Quero um castelo",
	"Exército de monstros",
	"Tudo vira ouro",
	"Quero ser gigante",
	"Ilha voadora com casa",
	"Chuva de meteoros",
	"Um planeta só meu",
	"Incursão",
	"Recomeçar o universo",
	"Uma dimensão nova",
}

function M.abrir_desejo(jogador)
	local fs = {
		"formspec_version[6]size[16,10.6]",
		"bgcolor[#1d1a2eee;neither]",
		"background9[0,0;16,10.6;manopla_infinito_painel.png;false;6]",
		"style_type[button;bgcolor=#4a4560;textcolor=#ffffff]",
		"style_type[label;font=bold;font_size=*1.3]",
		"label[0.5,0.8;" .. core.formspec_escape(core.colorize("#ffd45e", "O que você deseja?")) .. "]",
		"button_exit[14.2,0.3;1.3,1;sair;X]",
		"style[texto;font_size=*1.4]",
		"field[0.5,1.6;15,1.4;texto;;]",
		"style[realizar;bgcolor=#c9a227;font=bold;font_size=*1.4]",
		"button[0.5,3.3;10.3,1.4;realizar;REALIZAR]",
		"button[11,3.3;4.5,1.4;desfazer;Desfazer]",
		"label[0.5,5.3;" .. core.formspec_escape(core.colorize("#ffd45e", "Ideias")) .. "]",
	}
	for i, ideia in ipairs(IDEIAS) do
		local coluna, linha = (i - 1) % 3, math.floor((i - 1) / 3)
		fs[#fs + 1] = ("button[%f,%f;4.9,1.1;ideia_%d;%s]"):format(0.5 + coluna * 5.05, 5.8 + linha * 1.18, i, ideia)
	end
	core.show_formspec(jogador:get_player_name(), TELA, table.concat(fs))
end

core.register_on_player_receive_fields(function(jogador, formname, campos)
	if formname ~= TELA then
		return false
	end
	if campos.sair or not M.pode_desejar(jogador) then
		return true
	end
	local texto = campos.desfazer and "desfazer"
	for i, ideia in ipairs(IDEIAS) do
		texto = campos["ideia_" .. i] and ideia or texto
	end
	if not texto and (campos.realizar or campos.key_enter_field == "texto") then
		texto = campos.texto
	end
	if texto and texto:trim() ~= "" then
		core.close_formspec(jogador:get_player_name(), TELA)
		M.desejar(jogador, texto)
	end
	return true
end)
