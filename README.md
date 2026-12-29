# Teste-e-mods-pro-luanti
Mods feito por luanti

## Manopla do Infinito

| Joia | Poder |
|---|---|
| Poder (roxa) | Raio que explode e joga todos para longe |
| Espaço (azul) | Num bloco: teleporta. Numa criatura: agarra no ar, e de novo arremessa |
| Realidade (vermelha) | Numa parede: abre uma passagem por 8 segundos. Numa criatura: vira pilha de blocos |
| Mente (amarela) | A criatura luta por você durante 20 segundos |
| Tempo (verde) | Para tudo por 8 segundos, menos você. Use de novo para voltar 6 segundos no tempo |
| Alma (laranja) | Puxa a vida das criaturas próximas e cura você |
| **As seis juntas** | **Estalo:** metade das criaturas em volta vira pó. Custa 4 de vida |

### Desejos

Com as seis joias, escolha **DESEJO** no menu e escreva o que você quer. Alguns exemplos:

| Nível | Exemplos |
|---|---|
| Leve | `Quero 10 diamantes`, `Lua gigante`, `Quero que fique de noite`, `Céu roxo` |
| Médio | `Quero um castelo`, `Exército de zumbis lutando por mim`, `Quero uma floresta`, `Quero um vulcão` |
| Impossível | `Transforma tudo em ouro`, `Quero ser gigante`, `Ilha voadora com castelo`, `Chuva de meteoros` |
| Extraordinário | `Cria um planeta só meu`, `Faz uma incursão`, `Recomeça o universo`, `Cria uma dimensão nova` |

**Incursão:** outra Terra cai em cima da nossa e o mundo renasce.
**Recomeço:** o tempo acelera até o fim do universo, que nasce de novo quase igual: as criaturas voltam trocadas.

- Os dois devolvem o terreno original, uns 50 blocos para cada lado. **Tudo que foi construído ali some, até baús.**
- Antes, o mod guarda uma cópia num arquivo na pasta do mundo. Escreva `desfaz` para trazer tudo de volta, até depois de fechar o jogo.
- As criaturas e os itens caídos no chão não voltam com o `desfaz`.

**Dimensão Astral:** um portal leva para ilhas sem fim, com quatro criaturas novas.

| Criatura | Como é |
|---|---|
| Golem de Cristal | Forte e lento. Ataca |
| Rastejante do Vazio | Fraco e rápido. Ataca |
| Medusa Astral | Flutua, mansa |
| Saltitante | Pula e foge, manso |

Para voltar, use o portal no centro da dimensão ou escreva `me leva para casa`.

- Serve para qualquer bloco ou item do jogo, e para as criaturas mais conhecidas.
- Dá para pedir várias coisas juntas: `quero ser gigante, um castelo e chuva de ovelhas`.
- **Desfazer** (ou escrever `desfaz`) volta o último desejo. `Desfaz tudo` volta os últimos sete.
- O mundo muda até 40 blocos em volta de você.
- O jogo não tem inteligência artificial: ele procura palavras conhecidas. Se não entender, avisa no chat.
- Depois de sair do jogo, só dá para desfazer a incursão e o recomeço. Fora esses dois, os desejos não mexem em baús. Áreas protegidas nunca são alteradas.

| Combo | O que faz |
|---|---|
| Poder + Tempo | **Raios Parados:** dispare com o tempo parado e tudo explode quando ele voltar |
| Espaço + Mente | **Buraco Negro:** puxa todas as criaturas e depois explode |
| Realidade + Mente | **Virar Ovelha:** os monstros viram ovelhas mansas por 12 segundos |

Precisa do Luanti 5.10 ou mais novo. Testado no 5.18.1 com Minetest Game e VoxeLibre.

### Instalar no Android

1. Baixe o `manopla_infinito.zip` e extraia no celular.
2. No gerenciador de arquivos, copie a pasta `manopla_infinito` (a que tem o `init.lua` dentro) para:
   `Armazenamento interno/Android/data/net.minetest.minetest/files/Minetest/mods`
3. No Luanti, selecione o mundo, toque em **Selecionar Mods**, ative a Manopla do Infinito e jogue.

Alguns celulares bloqueiam a pasta `Android/data`. A entrada "Luanti" do app Arquivos do Android serve só para ler, não para copiar mods.

### Usar

- **Toque curto** (ou botão esquerdo): usa o poder.
- **Toque longo** (ou botão direito): abre o menu para encaixar joias e escolher combos.
- **Agachar + usar:** passa para a próxima joia, sem abrir o menu.
- **Receita:** 6 barras de ouro em volta de 1 diamante, no formato da manopla (três em cima, uma de cada lado e uma embaixo).
- As joias vêm de minérios brilhantes no subsolo: abaixo de y = 0 no VoxeLibre e de y = -100 no Minetest Game.
- **Para testar rápido:** no modo criativo, digite `/manopla` no chat. Fora dele, digite antes `/grantme give`.

### Sobre

Mod de fã, sem ligação com a Marvel. As texturas, os modelos e os sons são originais, gerados pelos scripts da pasta `ferramentas`.
