# Referência da API

API dos scripts em `game/` para Godot 4.7. A cena principal é `res://game/scenes/game.tscn`, em 1280×720. O Dialogic desenha o texto. Estes tipos aplicam ao jogo o que a timeline pede.

A ordem no `project.godot` é a ordem de inicialização. Um autoload enxerga os que foram registrados antes dele.

1. `Dialogic`
2. `GameState`
3. `Inventory`
4. `SceneRouter`
5. `DialogueDirector`

`DialogueDirector` é o único script que chama `Dialogic.start()`.

A raiz de `game.tscn` chama `SceneRouter.register_host()` com `%LocationHost`, abre `res://game/scenes/locations/abertura/abertura.tscn` e liga o botão Inventário a `InventoryPanel.toggle()`. A abertura só toca quando o jogo abre: "Reiniciar o jogo" (`game_restart.gd`) volta direto ao escritório. O botão "Ir ao tribunal" fica no canto inferior direito e abre um `ConfirmationDialog`. "Ir" chama `SceneRouter.go_to()` com `locations/tribunal/tribunal.tscn`. "Ficar" e Esc cancelam. Ele só aparece depois que o jogador fecha a ficha do caso (`leu_dossie`). Em `dialogue_started`, esconde o painel, fecha a confirmação e desativa os dois botões. Em `dialogue_finished`, ativa de novo, salvo com a nota aberta. O botão some na abertura, na casa, no tribunal, no veredito e no fim de jogo. Na abertura e na casa, só a camada `HUD` fica invisível (somem o Inventário e o "Ir ao tribunal"); a nota continua funcionando, porque o formulário da casa abre no leitor. No fim de jogo e no veredito, as camadas `HUD`, `ConvictionLayer`, `NoteLayer` e `ToastLayer` ficam invisíveis: some o inventário, a barra de convicção, a nota e o aviso de item. O layout do Dialogic, se ainda estiver na árvore, também some. `CanvasLayer.visible` não muda o `visible` de cada filho, então ao sair da tela o que já estava escondido continua escondido.

O ponteiro do mouse é a imagem em `display/mouse_cursor/custom_image` do `project.godot`.

`game.tscn` também tem a `ConvictionLayer` (camada 50) com a `ConvictionBar`, a barra de convicção do julgamento.

O caminho do jogo, fase por fase, está em [Fluxo do jogo](#fluxo-do-jogo), no fim deste arquivo.

## Classes

| Classe | Herda | Resumo |
| --- | --- | --- |
| [GameState](#gamestate) | `Node` | Flags da história |
| [Inventory](#inventory) | `Node` | Catálogo e itens do jogador |
| [SceneRouter](#scenerouter) | `Node` | Troca de local |
| [DialogueDirector](#dialoguedirector) | `Node` | Timelines e sinais do Dialogic |
| [ItemData](#itemdata) | `Resource` | Definição de um item |
| [IntroSlide](#introslide) | `Resource` | Um quadro da abertura |
| [PassageLock](#passagelock) | `Resource` | Condição para atravessar uma saída |
| [ItemLock](#itemlock) | `PassageLock` | Passagem que exige um item |
| [Location](#location) | `Control` | Raiz de um local |
| [Interaction](#interaction) | `Button` | Troca o cursor ao passar o ponteiro |
| [Hotspot](#hotspot) | `Interaction` | Objeto clicável que abre uma timeline |
| [SceneExit](#sceneexit) | `Interaction` | Saída para outro local |
| [ExitArrow](#exitarrow) | `SceneExit` | Seta para outro local |
| [NoteInteraction](#noteinteraction) | `Interaction` | Nota clicável que abre no leitor |
| [AnimatedTextureRect](#animatedtexturerect) | `TextureRect` | Textura estática ou animação `SpriteFrames` (`.gif`) |
| [FlagProp](#flagprop) | `AnimatedTextureRect` | Elemento visual controlado por flags |
| [InventoryPanel](#inventorypanel) | `Control` | Painel do inventário |
| [ItemToast](#itemtoast) | `PanelContainer` | Aviso de item ou argumento |
| [ConvictionBar](#convictionbar) | `Control` | Barra de convicção no julgamento |
| [SpeakerLayer](#speakerlayer) | `DialogicLayoutLayer` | Só o retrato de quem fala, e a câmera do tribunal |

---

# GameState

**Herda:** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Autoload:** `GameState`

**Script:** `res://game/autoload/game_state.gd`

Flags da história que não são itens do inventário, e a convicção do juiz no julgamento.

## Descrição

Guarda pares de nome e valor booleano, por exemplo `got_badge` e `met_witness`. A primeira chamada a `set_flag()` cria a flag. Hotspots e setas escutam `flag_changed` para aparecer ou sumir.

Uma condição do Dialogic pode ler a flag direto:

```gdscript
if GameState.has_flag("met_witness"):
	witness: Eu já contei o que vi.
else:
	witness: Vi alguém sair às pressas.
```

A linha de dentro da condição leva tab.

`has_flag()` devolve `true` quando o valor guardado é `true`. Uma flag ausente e uma flag gravada como `false` devolvem `false`.

`conviction` é o placar do julgamento, a barra que vai de HUMANO a IA. Começa em `0`. Um argumento bom soma (`+1` ou `+3`), um argumento fraco tira `1`. O placar não desce de `CONVICTION_MIN`, e a timeline confere quando o promotor perdeu a credibilidade:

```gdscript
[signal arg="add_conviction:-1"]
if GameState.is_discredited():
	jump sem_credibilidade
```

Acima de `CONVICTION_MAX` o placar continua somando; só a barra para de crescer. Ao encerrar a acusação, `is_convinced()` decide: balanço positivo vence.

As falas do julgamento ficam em `ARGUMENTS`. Cada fala é liberada por um ou mais itens do `Inventory` e só pode ser dita uma vez por tentativa. `ARGUMENT_GROUPS` diz em qual menu ela aparece.

## Constantes

### int CONVICTION_MIN = -5

Ponta HUMANO da barra. Chegar aqui encerra o caso.

### int CONVICTION_MAX = 5

Ponta IA da barra. O placar pode passar deste valor; a barra só fica cheia.

### Dictionary ARGUMENTS

Fala do julgamento para a lista de ids do `Inventory` que a liberam. Basta ter um dos itens.

| Fala | Itens |
| --- | --- |
| `tempo_trabalho` | `denuncia` |
| `estilos` | `polaroids` |
| `pessoas` | `denuncia` |
| `agua` | `galoes_agua` |
| `ar_condicionado` | `ar_condicionado` |
| `janela` | `janela` |
| `anomalias` | `olho_magico`, `tapete_em_pe`, `porta_sozinha`, `termostato`, `almofadas` |
| `capas_livros` | `capas_livros` |
| `cartas` | `cartas` |
| `porta_secreta` | `porta_secreta` |
| `rtx` | `rtx_9040` |

### Dictionary ARGUMENT_GROUPS

Menu do julgamento para as falas dele: `denuncia` (`tempo_trabalho`, `estilos`, `pessoas`), `apartamento` (`agua`, `ar_condicionado`, `janela`, `anomalias`) e `escondido` (`capas_livros`, `cartas`, `porta_secreta`, `rtx`).

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| int | conviction | `0` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | set_flag(flag: String, value: bool = true) |
| bool | has_flag(flag: String) |
| void | clear_flag(flag: String) |
| void | set_conviction(value: int) |
| void | add_conviction(amount: int) |
| bool | is_discredited() |
| bool | is_convinced() |
| void | clear_spoken_arguments() |
| void | speak_argument(argument_id: String) |
| bool | can_speak(argument_id: String) |
| bool | has_argument_in(group: String) |
| void | reset() |

## Sinais

### flag_changed(flag: String, value: bool)

Emitido depois que `set_flag()` grava a flag. `value` é o valor novo. `clear_flag()` também emite este sinal, com `false`.

### conviction_changed(value: int, delta: int)

Emitido depois que `set_conviction()` ou `add_conviction()` gravam `conviction`. `delta` é o quanto `add_conviction()` mudou o placar; `set_conviction()` emite com `0`. `ConvictionBar` escuta este sinal e só pisca quando `delta` não é `0`.

---

## Descrições dos métodos

### void set_flag(flag: String, value: bool = true)

Grava `flag` com `value` e emite `flag_changed`. Um nome vazio é ignorado e o sinal não é emitido.

Uma timeline marca a flag com o evento `[signal arg="set_flag:met_witness"]`. Esse caminho chama `set_flag()` com o valor padrão `true`.

### bool has_flag(flag: String)

Devolve `true` quando `flag` está guardada como `true`.

### void clear_flag(flag: String)

Equivale a `set_flag(flag, false)`.

### void set_conviction(value: int)

Grava `conviction` com `value`, sem descer de `CONVICTION_MIN`, e emite `conviction_changed` com `delta` `0`. A timeline do julgamento chama com `[signal arg="set_conviction:0"]` ao começar, então tentar de novo volta ao meio da barra.

### void add_conviction(amount: int)

Soma `amount` a `conviction`, sem descer de `CONVICTION_MIN`, e emite `conviction_changed` com a diferença. A timeline chama com `[signal arg="add_conviction:3"]` ou `[signal arg="add_conviction:-1"]`.

### bool is_discredited()

`true` quando `conviction` chegou a `CONVICTION_MIN`: o promotor perdeu toda a credibilidade.

### bool is_convinced()

`true` quando `conviction` é maior que `0`: a acusação teve mais argumentos válidos que inválidos.

### void clear_spoken_arguments()

Apaga as flags `falou_` de cada fala em `ARGUMENTS`. Não mexe nas flags da investigação nem nos itens. `julgamento.dtl` chama com `do GameState.clear_spoken_arguments()` ao abrir o tribunal, então "Tentar o julgamento de novo" devolve as falas.

### void speak_argument(argument_id: String)

Grava `falou_` mais o id. Um id fora de `ARGUMENTS` gera um aviso e não grava nada. A timeline chama com `do GameState.speak_argument("cartas")` no começo da escolha.

### bool can_speak(argument_id: String)

`true` quando a fala está em `ARGUMENTS`, ainda não foi dita nesta tentativa, e o jogador tem um dos itens que a liberam.

### bool has_argument_in(group: String)

`true` se ainda dá para dizer alguma fala do menu `group`, uma chave de `ARGUMENT_GROUPS`. O menu principal do julgamento esconde os grupos sem fala.

### void reset()

Apaga todas as flags e volta `conviction` a `0`. Emite `flag_changed` com `false` para cada flag que existia, e `conviction_changed`. O botão "Reiniciar o jogo", nas telas de fim de jogo e de veredito, chama este método.

---

# Inventory

**Herda:** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Autoload:** `Inventory`

**Script:** `res://game/autoload/inventory.gd`

Itens que o jogador está carregando.

## Descrição

No `_ready`, lê cada `ItemData` em `ITEMS_DIR` e monta um catálogo pelo campo `id`. A lista do jogador começa vazia. `get_items()` devolve os itens na ordem em que foram ganhos.

Um arquivo sem `id`, ou que não seja `ItemData`, fica de fora do catálogo. Em exportação, o sufixo `.remap` é removido antes de carregar o `.tres`.

## Constantes

### String ITEMS_DIR = "res://game/data/items/"

Pasta varrida na inicialização. Cada item novo é um `.tres` nesta pasta.

---

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | add(item_id: String) |
| void | clear() |
| bool | remove(item_id: String) |
| bool | has(item_id: String) |
| Array[ItemData] | get_items() |
| ItemData | get_item(item_id: String) |

## Sinais

### changed()

Emitido depois que `add()`, `remove()` ou `clear()` alteram a lista do jogador. `InventoryPanel` escuta este sinal para redesenhar a lista.

### item_added(item: ItemData)

Emitido depois de um `add()` bem-sucedido. `item` é a definição do catálogo. `ItemToast` escuta este sinal.

---

## Descrições dos métodos

### bool add(item_id: String)

Coloca `item_id` na lista do jogador, uma vez. Emite `changed` e `item_added`. Devolve `true` quando o item entra na lista.

Devolve `false` quando o id está ausente do catálogo, ou quando o jogador já carrega esse item. Um id desconhecido também gera um aviso.

Uma timeline entrega o item com `[signal arg="give_item:attorneys_badge"]`.

### void clear()

Esvazia a lista do jogador e emite `changed`. Não emite `item_added`. Se a lista já está vazia, não faz nada. O botão "Reiniciar o jogo" chama este método.

### bool remove(item_id: String)

Tira `item_id` da lista e emite `changed`. Devolve `false` quando o jogador não está com o item.

Uma timeline remove o item com `[signal arg="remove_item:attorneys_badge"]`.

### bool has(item_id: String)

Devolve `true` quando o jogador está com `item_id`.

### Array[ItemData] get_items()

Devolve os `ItemData` que o jogador carrega, na ordem em que `add()` os inseriu.

### ItemData get_item(item_id: String)

Devolve a definição do catálogo. O jogador pode ainda não ter o item. Devolve `null` quando o id não está no catálogo.

---

# SceneRouter

**Herda:** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Autoload:** `SceneRouter`

**Script:** `res://game/autoload/scene_router.gd`

Troca o local sob um nó hospedeiro para o HUD continuar na tela.

## Descrição

`register_host()` recebe o `LocationHost` de `game.tscn`. `go_to()` substitui o filho desse nó pela cena pedida. O HUD, irmão do host, permanece.

A troca é adiada com `call_deferred`, para o botão que emitiu `pressed` não ser liberado no meio do sinal. Se `go_to()` for chamado de novo antes da troca rodar, vale o último caminho.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | current_scene_path | `""` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | register_host(host: Node) |
| void | go_to(scene_path: String) |

## Sinais

### location_changed(scene_path: String)

Emitido depois que o local novo entra no host. `scene_path` é o caminho que ficou em `current_scene_path`.

---

## Descrições das propriedades

### String current_scene_path = ""

Caminho da cena instanciada no host. Fica vazio até a primeira troca concluir.

---

## Descrições dos métodos

### void register_host(host: Node)

Define o nó que recebe o local atual. A cena principal chama este método no `_ready`, com `%LocationHost`.

### void go_to(scene_path: String)

Agenda a troca para `scene_path`. Um caminho vazio é ignorado.

Na troca, cada filho do host é removido e liberado, e a cena nova é instanciada no lugar. Em seguida grava `current_scene_path` e emite `location_changed`.

Gera um erro quando o host ainda não foi registrado, quando o arquivo não existe, ou quando o recurso não é uma `PackedScene`.

`SceneExit` chama este método no clique, quando a passagem está aberta. O sinal `change_scene` de uma timeline também chega aqui, depois que a timeline termina, sem consultar a trava. Veja `DialogueDirector`.

---

# DialogueDirector

**Herda:** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Autoload:** `DialogueDirector`

**Script:** `res://game/autoload/dialogue_director.gd`

Inicia timelines do Dialogic e aplica os sinais delas ao jogo.

## Descrição

`start()` aceita um caminho `res://` terminado em `.dtl`, ou o nome registrado pelo Dialogic, como `intro`. No `_ready`, chama `DialogicResourceUtil.update()` para o Dialogic encontrar os `.dch` e `.dtl` do projeto.

Enquanto `is_running` é `true`, `Location` desliga os botões do local, e a cena principal fecha o inventário.

O identificador de uma fala é o nome do arquivo `.dch`, sem a extensão, com as mesmas maiúsculas: `Pericles`, `Testemunha`, `Juiz` e `Enzo`. O Dialogic grava esses nomes em `dialogic/directories/dch_directory` do `project.godot` quando o editor abre. Um caminho como `Pericles/Pericles` não é encontrado, e a fala sai sem retrato. O nome exibido vem do `display_name` do `.dch`: `Testemunha` aparece como "Porteiro" e `Enzo` como "Enzo João".

```text
Pericles: Este é o escritório. Quieto, por enquanto.
```

A pose fica entre parênteses, antes dos dois-pontos. Sem pose, uma conversa nova começa na pose padrão do personagem, e a mesma pessoa falando de novo mantém a pose anterior. Não use `join`, `leave` nem `update`: quem aparece na tela é sempre quem fala. Veja [SpeakerLayer](#speakerlayer).

```text
Pericles (objecao): PROTESTO!
Juiz (bravo): Ordem no tribunal!
```

Um evento Signal do Dialogic manda o texto `ação:valor`. O diretor separa no primeiro `:`.

| Argumento | Efeito |
| --- | --- |
| `give_item:attorneys_badge` | `Inventory.add()` |
| `remove_item:attorneys_badge` | `Inventory.remove()` |
| `set_flag:met_witness` | `GameState.set_flag()` com `true` |
| `change_scene:res://game/scenes/locations/lobby.tscn` | `SceneRouter.go_to()` quando a timeline acabar |
| `add_conviction:3` | `GameState.add_conviction()`; aceita negativo, como `add_conviction:-1` |
| `set_conviction:0` | `GameState.set_conviction()` |

`change_scene` espera `timeline_ended`. A fala segue até o fim, e o local só troca depois. Vários `change_scene` na mesma timeline deixam o último caminho.

Um argumento que não é `String`, sem os dois lados do `:`, ou com uma ação desconhecida, gera um aviso e é ignorado.

```text
Pericles: Meu distintivo de promotor. Vou levá-lo comigo.
[signal arg="give_item:attorneys_badge"]
[signal arg="set_flag:pegou_dossie"]
```

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| bool | is_running | `false` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | start(timeline: String) |

## Sinais

### dialogue_started()

Emitido no começo de `start()`, depois que a timeline foi encontrada e antes de `Dialogic.start()`.

### dialogue_finished()

Emitido quando a timeline que este diretor abriu termina. Se havia um `change_scene` pendente, `SceneRouter.go_to()` roda em seguida.

---

## Descrições das propriedades

### bool is_running = false

`true` do `start()` bem-sucedido até `timeline_ended`. `Hotspot`, `SceneExit` e `Location` leem esta propriedade para ignorar cliques.

---

## Descrições dos métodos

### bool start(timeline: String)

Abre a timeline e devolve `true`. Devolve `false` quando já existe diálogo, quando `timeline` está vazio, ou quando o arquivo não existe. Nesse caso, `is_running` permanece `false` e `dialogue_started` não é emitido.

Um caminho com `://` é usado como está, se o arquivo existir. Qualquer outra string é resolvida como identificador `.dtl` do Dialogic.

---

# ItemData

**Herda:** [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) **<** [RefCounted](https://docs.godotengine.org/en/stable/classes/class_refcounted.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/resources/item_data.gd`

Definição de um item do inventário.

## Descrição

Cada arquivo em `res://game/data/items/` é um recurso desta classe. `Inventory` indexa pelo `id`. O exemplo do distintivo está em `res://game/data/items/attorneys_badge.tres`.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | id | `""` |
| String | display_name | `""` |
| String | description | `""` |
| Texture2D | icon | |
| Kind | kind | `Kind.ITEM` |

---

## Descrições das propriedades

### String id = ""

Identificador usado em `Inventory.add()`, `give_item` e `remove_item`. O jogador vê `display_name`. Um recurso com `id` vazio fica de fora do catálogo.

### String display_name = ""

Nome mostrado na lista do painel e no aviso de item ou argumento.

### String description = ""

Texto do detalhe, quando o jogador seleciona o item no `InventoryPanel`.

### Texture2D icon

Ícone ao lado do nome e no detalhe. Pode ficar vazio. O painel e o aviso escondem a imagem quando o valor é `null`.

### Kind kind = Kind.ITEM

`ITEM` entra na aba Itens. `ARGUMENT` entra na aba Argumentos. `Inventory.has()` e o julgamento enxergam os dois do mesmo jeito.

Distintivo, ficha do caso (`dossie`), chave do apartamento, pincel-chave e caixa com cadeado são `ITEM`. Tudo que vira fala no julgamento é `ARGUMENT`: a denúncia da vizinha, as cinco anomalias (olho mágico, tapete na vertical, porta que abre sozinha, geladeira a 76 °C, almofadas invertidas), galões de água, fotos de quadros famosos, capas de livros, cartas, janela, ar-condicionado, RTX 9040, porta secreta, máscaras e a carta da missão. `office_key` fica como `ITEM`, mas nenhuma timeline entrega esse recurso.

---

# IntroSlide

**Herda:** [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) **<** [RefCounted](https://docs.godotengine.org/en/stable/classes/class_refcounted.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/resources/intro_slide.gd`

Um quadro da abertura.

## Descrição

A abertura (`res://game/scenes/locations/abertura/abertura.tscn`, script `res://game/scripts/abertura.gd`) guarda uma lista destes recursos no export `slides`, editável no inspetor como as páginas de uma nota. Os quadros entram na ordem da lista, com fade de entrada e de saída (`fade_time`) e um zoom lento (`zoom`) na imagem ou no vídeo.

Com `image` ou `video`, o texto aparece como legenda, numa faixa escura embaixo. Sem nenhum dos dois, o fundo fica preto e o texto vai para o meio da tela. `grayscale` aplica `res://game/shaders/grayscale.gdshader`.

O `VideoStreamPlayer` da abertura toca sempre com `volume = 0`: o vídeo das frutas tem trilha de áudio, e a abertura é muda. Um quadro com vídeo também passa para o próximo se o vídeo acabar antes de `duration`.

Clique, Enter e Espaço fecham o quadro atual. Esc e o botão "Pular abertura" vão direto para `next_scene`, a casa do Pericles. A cena só é aberta pelo `game.gd` quando o jogo começa.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| Resource | image | `null` |
| VideoStream | video | `null` |
| String | text | `""` |
| bool | grayscale | `false` |
| bool | is_title | `false` |
| float | duration | `5.0` |

---

## Descrições das propriedades

### Resource image = null

Imagem de fundo: uma imagem comum (`Texture2D`) ou um `.gif` (importado como `SpriteFrames`). A imagem comum é esticada para cobrir a tela, e o que sobra nas bordas é cortado. O GIF aparece inteiro, na altura da tela, com faixas pretas dos lados e sem o zoom lento (cortaria as bordas do desenho). GIFs da abertura ficam com o fundo branco: `remover_fundo_branco` só vem ligado na pasta de personagens.

### VideoStream video = null

Vídeo de fundo, sempre sem som. Com vídeo, `image` é ignorada.

### String text = ""

Legenda do quadro, ou o texto no meio de uma cartela preta.

### bool grayscale = false

Mostra a imagem ou o vídeo em tons de cinza.

### bool is_title = false

Numa cartela preta, desenha o texto em tamanho de título.

### float duration = 5.0

Segundos com o quadro parado na tela, sem contar os dois fades.

---

# PassageLock

**Herda:** [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) **<** [RefCounted](https://docs.godotengine.org/en/stable/classes/class_refcounted.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/resources/passage_lock.gd`

Condição para atravessar uma saída.

## Descrição

`SceneExit` guarda um recurso desta classe em `lock`. Sem recurso, a passagem está livre. Uma subclasse devolve `false` em `is_open()` enquanto a condição falta.

O recurso fica no inspetor do nó. O export tipado como `PassageLock` lista esta classe e as subclasses, como `ItemLock`. `class_name` registra a classe para o editor criar o recurso no próprio nó.

A trava não esconde a saída e não desativa o botão. `required_flag` continua sendo a regra que torna a área invisível. Uma porta fechada permanece clicável; o clique recusa a viagem.

`SceneRouter.go_to()` não lê esta classe. Uma timeline com `change_scene` troca de local mesmo com a trava fechada.

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | is_open() |

---

## Descrições dos métodos

### bool is_open()

Devolve `true` quando a passagem pode ser usada. Nesta classe, o retorno é sempre `true`.

---

# ItemLock

**Herda:** [PassageLock](#passagelock) **<** [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) **<** [RefCounted](https://docs.godotengine.org/en/stable/classes/class_refcounted.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/resources/item_lock.gd`

Passagem que só abre com um item do inventário.

## Descrição

`is_open()` devolve `Inventory.has(item_id)`. O item continua com o jogador: atravessar não chama `Inventory.remove()`.

Um `item_id` vazio deixa a passagem aberta.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | item_id | `""` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | is_open() |

---

## Descrições das propriedades

### String item_id = ""

Id do catálogo, o mesmo de `Inventory.has()` e `give_item`. Vazio, `is_open()` devolve `true`.

---

## Descrições dos métodos

### bool is_open()

Devolve `true` quando `item_id` está vazio ou o jogador carrega esse item.

---

# Location

**Herda:** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/location.gd`

Raiz de cada cena em `res://game/scenes/locations/`.

## Descrição

No `_ready`, estica o controle para preencher o host (`Control.PRESET_FULL_RECT`) e escuta `dialogue_started` e `dialogue_finished`. Se o nó do grupo `note_viewer` já está na árvore, também escuta `opened` e `closed`.

A cada um desses sinais, percorre os `BaseButton` descendentes. Quem tem `refresh_state()` se atualiza sozinho. Os demais ficam com `disabled` igual a `DialogueDirector.is_running`. Se `is_input_locked()` for verdadeiro, todo botão fica desativado.

Um local novo reutiliza este script na raiz. A saída para outra cena é um `SceneExit` filho, com `target_scene` apontando para o `.tscn` do outro local. `ExitArrow` é essa saída com uma seta.

Com `enter_timeline` preenchido, o local abre essa timeline assim que entra na tela. A casa, o escritório, a portaria, o corredor e o apartamento usam isso para a fala de chegada, com `enter_timeline_once`. O tribunal usa para o julgamento inteiro, sem `enter_timeline_once`, para tocar de novo depois do fim de jogo.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | enter_timeline | `""` |
| bool | enter_timeline_once | `false` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | is_input_locked(tree: SceneTree) |

---

## Descrições das propriedades

### String enter_timeline = ""

Timeline aberta quando o local entra na tela, com `DialogueDirector.start()`, um frame depois do `_ready`. O export aceita arquivos `*.dtl`. Vazia, nada abre.

### bool enter_timeline_once = false

Com `true`, a timeline de entrada toca só na primeira visita. A visita fica guardada na flag `entrou:<caminho da timeline>` do `GameState`.

---

## Descrições dos métodos

### bool is_input_locked(tree: SceneTree)

Método estático. Devolve `true` quando `DialogueDirector.is_running` é `true`, ou quando o nó do grupo `note_viewer` está visível. Com `tree` nulo e sem diálogo, devolve `false`.

`SceneExit.refresh_state()` usa este método. Ganhar um item atualiza a saída sem reativar o botão enquanto a nota está aberta.

---

# Interaction

**Herda:** [Button](https://docs.godotengine.org/en/stable/classes/class_button.html) **<** [BaseButton](https://docs.godotengine.org/en/stable/classes/class_basebutton.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/interaction.gd`

Botão que troca o cursor do mouse enquanto o ponteiro está em cima.

## Descrição

`Hotspot` e `SceneExit` herdam esta classe. `ExitArrow` herda `SceneExit`. `Hotspot` usa a troca de cursor; `ExitArrow` sobrescreve esse comportamento para manter o cursor padrão e desenhar sua seta no próprio botão.

No `_ready`, o botão fica com `focus_mode` em `FOCUS_NONE`. Enter e Espaço avançam as falas do Dialogic; com foco, o último ponto clicado seria apertado de novo quando a fala acaba.

Com o ponteiro em cima, e o botão ativo, o cursor passa a ser `icon_texture`, redimensionado para `proportions` com filtro nearest. O ponto de clique é `hotspot`, em pixels da textura original, escalado na mesma proporção. Nada é desenhado sobre o botão. Com o botão desativado, ou sem textura, o cursor volta à seta do projeto.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| Texture2D | icon_texture | `null` |
| Vector2 | proportions | `Vector2(64, 64)` |
| Vector2 | hotspot | `Vector2(0, 0)` |

---

## Descrições das propriedades

### Texture2D icon_texture = null

Cursor mostrado sobre este controle. Vazio, o ponteiro permanece a seta do projeto.

### Vector2 proportions = Vector2(64, 64)

Largura e altura do cursor, em pixels. A textura é redimensionada para este tamanho.

### Vector2 hotspot = Vector2(0, 0)

Ponto de clique, em pixels de `icon_texture`. Se `proportions` diferir do tamanho da textura, este ponto escala junto.

---

# Hotspot

**Herda:** [Interaction](#interaction) **<** [Button](https://docs.godotengine.org/en/stable/classes/class_button.html) **<** [BaseButton](https://docs.godotengine.org/en/stable/classes/class_basebutton.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/hotspot.gd`

Botão que abre uma timeline do Dialogic.

## Descrição

As propriedades ficam no inspetor. O clique chama `DialogueDirector.start()` com a timeline escolhida. Uma conversa nova é um `.dtl` em `res://game/dialogue/timelines/`, colocado em `timeline`.

`texture` desenha um asset no retângulo do nó. Posicione e redimensione o controle no editor; a imagem preenche essa área e acompanha o tamanho. Sem textura, o botão não desenha caixa nem imagem, e o clique continua na área. O script é `@tool`, então a imagem aparece no editor ao atribuir a textura. Se o nó ainda não tem tamanho, o retângulo assume o tamanho da imagem. Se `animated_frames` estiver preenchido (um `.gif` importado ou `SpriteFrames` `.tres`), a animação substitui `texture` e toca no editor e no jogo.

O cursor de `Interaction` troca enquanto o ponteiro está dentro do botão. A cor do ícone fica branca em todo estado, inclusive com o botão desativado durante o diálogo.

A mesa do escritório usa `timeline` = `pegar_distintivo.dtl`. A testemunha do saguão usa `timeline` = `conversa_testemunha.dtl`.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| Texture2D | texture | `null` |
| SpriteFrames | animated_frames | `null` |
| StringName | animation_name | `&"default"` |
| float | animation_speed_scale | `1.0` |
| String | timeline | `""` |
| String | timeline_if_flag | `""` |
| String | flag | `""` |
| String | required_flag | `""` |
| bool | one_shot | `false` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | refresh_state() |

---

## Descrições das propriedades

### Texture2D texture = null

Imagem deste ponto de interação. O retângulo do controle é o quadro: arraste o nó para posicionar e puxe as bordas para escalar. A textura estica para preencher o retângulo.

Vazia, nada é desenhado. A área definida pelos offsets continua clicável.

### String timeline = ""

Caminho ou identificador da timeline padrão. É o argumento de `DialogueDirector.start()` quando `timeline_if_flag` não se aplica.

O export aceita arquivos `*.dtl`.

### String timeline_if_flag = ""

Timeline usada quando `flag` já está definida em `GameState`. Vazia, o clique usa sempre `timeline`.

### String flag = ""

Nome da flag que troca o clique para `timeline_if_flag`. A troca exige `flag` e `timeline_if_flag` preenchidos, e `GameState.has_flag(flag)` verdadeiro.

### String required_flag = ""

Enquanto `GameState` não tiver esta flag, o botão fica invisível e desativado. Vazia, o botão nasce disponível.

### bool one_shot = false

Com `true`, o botão desativa depois do primeiro clique que conseguiu abrir uma timeline. Um `start()` que devolve `false` deixa o botão utilizável.

---

## Descrições dos métodos

### void refresh_state()

Atualiza `visible` e `disabled` a partir de `required_flag`, `one_shot` e `DialogueDirector.is_running`. Com o botão desativado, o cursor volta à seta do projeto.

`Location` chama este método quando o diálogo abre ou fecha. O próprio botão também chama, no `_ready` e em `GameState.flag_changed`.

---

# SceneExit

**Herda:** [Interaction](#interaction) **<** [Button](https://docs.godotengine.org/en/stable/classes/class_button.html) **<** [BaseButton](https://docs.godotengine.org/en/stable/classes/class_basebutton.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/scene_exit.gd`

Área que troca de local.

## Descrição

O clique chama `SceneRouter.go_to(target_scene)` quando a passagem está aberta. `required_flag` e `lock` são regras diferentes. A flag ausente esconde a área e desativa o botão. A trava fechada deixa a área visível e habilitada: um botão desativado não emite `pressed`, e a porta precisa receber o clique para recusar.

Com a trava fechada, o clique chama `_on_locked()`. Se `locked_timeline` estiver preenchida, esse método abre a timeline. Vazia, o clique não faz nada. Uma porta futura estende esta classe, desenha o asset e sobrescreve `_on_locked()`; chamar o método da base preserva a timeline.

Durante o diálogo, ou com o leitor de notas visível, o clique não viaja. `refresh_state()` também escuta `Inventory.changed`, para o desenho acompanhar o item sem reativar o botão enquanto a nota está aberta.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | target_scene | `""` |
| String | required_flag | `""` |
| PassageLock | lock | `null` |
| String | locked_timeline | `""` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| bool | is_passage_open() |
| void | refresh_state() |
| void | _on_locked() |

---

## Descrições das propriedades

### String target_scene = ""

Cena aberta no clique, passada a `SceneRouter.go_to()`. O export aceita arquivos `*.tscn`.

### String required_flag = ""

Enquanto `GameState` não tiver esta flag, a área fica invisível e desativada. Vazia, a área nasce visível. Isto não é a trava da porta.

### PassageLock lock = null

Condição para atravessar. `null`, ou `is_open()` verdadeiro, libera `SceneRouter.go_to()`. Fechada, a área continua clicável.

### String locked_timeline = ""

Timeline de `DialogueDirector.start()` quando o clique encontra a trava fechada. O export aceita arquivos `*.dtl`. Vazia, a recusa é silenciosa.

---

## Descrições dos métodos

### bool is_passage_open()

Devolve `true` quando `lock` é `null` ou `lock.is_open()` é `true`.

### void refresh_state()

Atualiza `visible` e `disabled` a partir de `required_flag` e `Location.is_input_locked()`. A trava não entra nesse cálculo.

`Location` chama este método quando o diálogo ou a nota abrem ou fecham. A saída também chama, no `_ready`, em `GameState.flag_changed` e em `Inventory.changed`.

### void _on_locked()

Roda no clique com a passagem fechada. Abre `locked_timeline` quando o caminho não está vazio. Uma subclasse que substituir este método chama a base para manter essa timeline.

---

# ExitArrow

**Herda:** [SceneExit](#sceneexit) **<** [Interaction](#interaction) **<** [Button](https://docs.godotengine.org/en/stable/classes/class_button.html) **<** [BaseButton](https://docs.godotengine.org/en/stable/classes/class_basebutton.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/exit_arrow.gd`

Seta sobre uma `SceneExit`.

## Descrição

O botão nasce sem caixa e sem texto (`flat`, estilos vazios, `focus_mode` em `FOCUS_NONE`). Ao passar o mouse sobre a área, a seta aparece centralizada no botão; `direction` escolhe para onde ela aponta. O cursor permanece a seta padrão do projeto. O clique, a flag e a trava ficam em `SceneExit`.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| Direction | direction | `Direction.RIGHT` |

## Enumerações

### enum Direction

| Valor | Nome |
| --- | --- |
| `0` | LEFT |
| `1` | RIGHT |
| `2` | UP |
| `3` | DOWN |

**LEFT** marca uma saída para a esquerda.

**RIGHT** marca uma saída para a direita.

**UP** marca uma saída para cima.

**DOWN** marca uma saída para baixo.

---

## Descrições das propriedades

### Direction direction = Direction.RIGHT

Lado para o qual aponta a seta exibida no centro do botão durante o hover.

---

# NoteInteraction

**Herda:** [Interaction](#interaction) **<** [Button](https://docs.godotengine.org/en/stable/classes/class_button.html) **<** [BaseButton](https://docs.godotengine.org/en/stable/classes/class_basebutton.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/note_interaction.gd`

Nota clicável que abre as páginas no leitor de notas (`NoteViewer`, na `NoteLayer` de `game.tscn`).

## Descrição

O clique abre `pages` no leitor, salvo durante um diálogo ou com outra nota aberta. Cada página é um `NotePage` com textura e texto; o texto é cortado no fim do papel, então páginas longas viram duas.

Na primeira vez em que o jogador fecha o leitor depois de abrir esta nota, grava `read_flag` e abre `read_timeline`. O formulário da casa usa `read_timeline` = `formulario_assinado.dtl`, que leva ao escritório. A ficha do caso usa `read_flag` = `leu_dossie` e `read_timeline` = `ficha_lida.dtl`, que anota a denúncia da vizinha.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| Array[NotePage] | pages | `[]` |
| SpriteFrames | animated_frames | `null` |
| StringName | animation_name | `&"default"` |
| float | animation_speed_scale | `1.0` |
| String | required_flag | `""` |
| String | read_flag | `""` |
| String | read_timeline | `""` |

---

## Descrições das propriedades

### Array[NotePage] pages = []

Páginas da nota, na ordem em que o leitor as mostra.

### String required_flag = ""

Enquanto `GameState` não tiver esta flag, a nota fica invisível e desativada.

### String read_flag = ""

Gravada quando o jogador fecha o leitor pela primeira vez depois de abrir esta nota. Com a flag já gravada, fechar de novo não faz nada.

### String read_timeline = ""

Timeline aberta com `DialogueDirector.start()` junto com `read_flag`. O export aceita arquivos `*.dtl`. Com `read_flag` vazia, abre a cada vez que o leitor fecha.

---

# AnimatedTextureRect

**Herda:** [TextureRect](https://docs.godotengine.org/en/stable/classes/class_texturerect.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/animated_texture_rect.gd`

`TextureRect` com suporte opcional a `SpriteFrames` (como arquivos `.gif` importados pelo plugin `addons/gif_importer/`).

## Descrição

Quando `animated_frames` está vazio, comporta-se como um `TextureRect` comum exibindo `texture`. Quando `animated_frames` recebe um `.gif` importado ou um `SpriteFrames` `.tres`, avança os quadros automaticamente (pausando quando o nó fica invisível). Usado nos fundos dos locais (`casa`, `office`, `lobby`, `corredor`, `apartamento`, `tribunal`), nas câmeras do tribunal (`CourtBackground`/`CourtDesk`) e como base de `FlagProp` e `TextureHotspot` (incluindo o `Porteiro` em `lobby.tscn`).

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| SpriteFrames | animated_frames | `null` |
| StringName | animation_name | `&"default"` |
| float | animation_speed_scale | `1.0` |
| bool | autoplay | `true` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | set_visual(resource: Resource) |
| void | play_animation() |
| void | stop_animation() |

---

# FlagProp

**Herda:** [AnimatedTextureRect](#animatedtexturerect) **<** [TextureRect](https://docs.godotengine.org/en/stable/classes/class_texturerect.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/flag_prop.gd`

Elemento visual de um local cuja visibilidade segue flags do `GameState`. Aceita `texture` estática ou `animated_frames` (`.gif` / `SpriteFrames`). Ignora cliques (`MOUSE_FILTER_IGNORE`) para não bloquear hotspots.

## Descrição

No `_ready`, escuta `GameState.flag_changed` e atualiza `visible` a partir de `show_flag` e `hide_flag`. O corredor usa este script no nó `ChaveTapete` (`chave_tapete.svg`), com `hide_flag = "pegou_chave"`, para a chave sumir assim que o jogador a pega.

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | show_flag | `""` |
| String | hide_flag | `""` |

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | refresh_state() |

---

# InventoryPanel

**Herda:** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/inventory_panel.gd`

**Cena:** `res://game/scenes/ui/inventory_panel.tscn`

Painel com as abas Itens e Argumentos.

## Descrição

Começa oculto. Um [TabBar](https://docs.godotengine.org/en/stable/classes/class_tabbar.html) no cabeçalho tem as abas "Itens" e "Argumentos". `tab_changed` e `Inventory.changed` redesenham a lista da aba atual, filtrando `Inventory.get_items()` por `ItemData.kind`. O ícone da lista tem tamanho fixo de 48×48.

Selecionar uma entrada mostra `icon`, `display_name` e `description`. Com a aba Itens vazia, o título fica "Itens" e o texto fica "Nada aqui ainda.". Com a aba Argumentos vazia, o título fica "Argumentos" e o texto fica "Nenhum argumento anotado.".

O botão Fechar e um clique no fundo escuro chamam `hide()`.

## Métodos

| Tipo de retorno | Método |
| --- | --- |
| void | toggle() |

---

## Descrições dos métodos

### void toggle()

Alterna `visible`. Ao abrir, relê a aba atual e seleciona a primeira entrada dela.

A cena principal liga o botão Inventário a este método. `dialogue_started` esconde o painel por `hide()`, sem passar por `toggle()`.

---

# ItemToast

**Herda:** [PanelContainer](https://docs.godotengine.org/en/stable/classes/class_panelcontainer.html) **<** [Container](https://docs.godotengine.org/en/stable/classes/class_container.html) **<** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/item_toast.gd`

Aviso temporário de item ou argumento.

## Descrição

Começa oculto e ignora o mouse (`MOUSE_FILTER_IGNORE`). Escuta `Inventory.item_added`.

Quando uma entrada chega ao inventário, mostra o `icon`. Um `ITEM` usa o texto "Item {display_name} adquirido". Um `ARGUMENT` usa "Argumento anotado: {display_name}". O aviso permanece 2,6 segundos e some em 0,35 segundos. Uma entrada nova nesse intervalo reinicia a contagem e mantém o aviso visível.

---

# ConvictionBar

**Herda:** [Control](https://docs.godotengine.org/en/stable/classes/class_control.html) **<** [CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/scripts/conviction_bar.gd`

Barra de convicção do juiz, no canto superior esquerdo durante o julgamento, abaixo do botão Inventário.

## Descrição

Desenha com `_draw()`, sem imagem, a palavra "HUMANO", `GameState.CONVICTION_MAX` segmentos de cada lado de um traço no meio, e a palavra "IA". O meio é o placar `0`. Com `GameState.conviction` negativo, os segmentos da esquerda se acendem em vermelho a partir do meio; com o placar positivo, os da direita se acendem em azul. Acima de `CONVICTION_MAX` a direita fica cheia.

Escuta `GameState.conviction_changed`. Quando `delta` é positivo, a barra pisca em verde; quando é negativo, em vermelho. `set_conviction()` não faz piscar.

Fica invisível até o `GameState` ter a flag `show_flag`. A timeline do julgamento grava `em_julgamento` no começo. Ignora o mouse (`MOUSE_FILTER_IGNORE`).

## Propriedades

| Tipo | Propriedade | Valor padrão |
| --- | --- | --- |
| String | show_flag | `"em_julgamento"` |
| Vector2 | segment_size | `Vector2(24, 22)` |
| float | spacing | `4.0` |
| int | label_font_size | `16` |

---

# SpeakerLayer

**Herda:** `DialogicLayoutLayer` (Dialogic) **<** [Node](https://docs.godotengine.org/en/stable/classes/class_node.html) **<** [Object](https://docs.godotengine.org/en/stable/classes/class_object.html)

**Script:** `res://game/dialogic/styles/speaker_layer.gd`

**Cena:** `res://game/dialogic/styles/speaker_layer.tscn`

Camada do estilo `textbox.tres` que mostra só o retrato de quem está falando, como no Ace Attorney.

## Descrição

A cena tem três nós, de baixo para cima: `CourtBackground` (fundo do tribunal), `SpeakerPortrait` (container do Dialogic no modo `SPEAKER`) e `CourtDesk` (bancada na frente do retrato). O Dialogic troca o retrato do `SpeakerPortrait` sozinho a cada fala. Fica entre a camada de retratos do Dialogic e a caixa de texto.

Com a flag `em_julgamento` no `GameState`, a camada escuta `Dialogic.Text.speaker_updated` e troca fundo e bancada pelo personagem que fala, conforme `COURT_CAMERAS`. Fora do julgamento, fundo e bancada ficam escondidos e o retrato aparece por cima do local.

As trocas são cortes secos: `dialogic/animations/join_default_length`, `leave_default_length` e `cross_fade_default_length` estão em `0.0` no `project.godot`.

## Constantes

### Dictionary COURT_CAMERAS

Câmera de cada personagem no julgamento. A chave é o nome do `.dch`; o valor é `[fundo, bancada]`, como caminhos. O arquivo é carregado com `load()` na hora em que a câmera aparece. Cada caminho pode ser `Texture2D` (PNG/SVG) ou `SpriteFrames` (`.gif` importado / `.tres`). Com `.gif`, `preload` daria erro de parse na primeira vez que o projeto abre, porque o script é lido antes de o Godot importar o `.gif`.

| Personagem | Fundo | Bancada |
| --- | --- | --- |
| Juiz | `tribunal/camera_juiz.png` | `tribunal/bancada_juiz.png` |
| Pericles | `tribunal/camera_promotoria.png` | `tribunal/bancada_promotoria.png` |
| Enzo | `tribunal/camera_reu.png` | `tribunal/bancada_reu.png` |

Os caminhos ficam em `res://game/scenes/locations/`. As câmeras são mais claras que as bancadas de propósito (`--clarear 0.5`, veja [Estilo WigglyPaint](#estilo-wigglypaint)): fundo claro atrás, personagem no meio, bancada mais escura na frente.

### String COURT_FLAG = "em_julgamento"

Flag que liga as câmeras.

## Poses

Cada pose pode ser uma imagem estática (PNG/SVG/WebP/JPG) ou uma animação (`.gif` importado pelo plugin `addons/gif_importer/` ou `SpriteFrames` `.tres`) na pasta do personagem, registrada no `.dch`:

| Personagem | Poses (a primeira é a padrão) |
| --- | --- |
| Pericles | `normal`, `objecao`, `sem_graca`, `pensando` (cada uma com o seu `.gif`), `teste` (`pericles_teste.gif`) |
| Juiz | `normal`, `bravo`, `tenso` (`.gif`; `tenso` ainda não aparece em nenhuma fala), `satisfeito` (`.png`) |
| Enzo | `normal`, `abalado` |
| Testemunha | `normal`, `nervoso` (`.gif`) |

Os retratos do Enzo (`enzo_normal.png` e `enzo_abalado.png`) ainda são a arte provisória herdada do réu anterior.

A cena padrão de retratos do Dialogic é `res://game/dialogic/portraits/animated_portrait.tscn` (`dialogic/portraits/default_portrait` no `project.godot`). O retrato é escalado para a altura da tela (720) e alinhado embaixo, no centro. Os PNGs atuais têm 1280×720, com o personagem já enquadrado.

Para criar ou trocar uma pose com `.gif`:
1. Coloque o `.gif` na pasta do personagem — o plugin `GIF Importer` (`addons/gif_importer/`) importa o arquivo automaticamente como `SpriteFrames` (com opções de `remover_fundo_branco`, `loop_mode`, `default_frame_delay` e `speed_scale` no dock Import).
   - `remover_fundo_branco` já vem ligado para todo `.gif` dentro de `res://game/dialogic/characters/` (desligado no resto, como cenários). O WigglyPaint exporta o desenho em fundo branco; com a opção ligada, o branco que encosta nas laterais esquerda e direita do GIF fica transparente, e o tribunal ou o local aparece atrás. O branco cercado pelo traço (rosto, roupa) continua branco. A borda de cima não conta, porque o cabelo costuma ser cortado por ela. Um pixel só some se for fundo em todos os quadros, então um traço tremido não faz o corpo piscar.
   - Para o recorte funcionar, feche o contorno do personagem e deixe ele encostar na borda de baixo (busto cortado embaixo, como os retratos do Ace Attorney). Se alguma parte de dentro sumir, o contorno tem uma fresta nos três quadros: feche o traço no WigglyPaint e exporte de novo.
   - O GIF é ampliado até a altura da tela (720) e alinhado embaixo, no centro. Recorte o desenho no WigglyPaint mais ou menos do tamanho do personagem: sobra branca em cima vira espaço vazio acima da cabeça.
2. No editor de personagens do Dialogic, selecione o `.gif` no campo `Image` da pose (ou aponte o caminho no `.dch`).
3. Opcionalmente, na seção `Settings` da pose, configure:
   - `animate_only_while_talking`: `false` (padrão) toca em loop contínuo; `true` anima apenas enquanto o texto da fala está sendo revelado e pausa no `idle_frame` ao terminar (estilo Ace Attorney).
   - `idle_frame`: quadro exibido quando pausado entre falas.
   - `animation_name`: animação do `SpriteFrames` (em GIFs importados é `"default"`).
   - `speed_scale`: multiplicador de velocidade para aquela pose.

Nota: o formato `.gif` limita cada quadro a 256 cores e transparência binária (1 bit, sem semitransparência suave nas bordas). Quando uma animação precisar de canal alpha completo, basta usar um `SpriteFrames` `.tres` com quadros PNG no mesmo campo `Image`.

## Estilo WigglyPaint

Os desenhos usam 5 cores: branco, `#CADC9F`, `#8BAC0F`, `#306230` e `#0F380F` (contorno). Os personagens, os quadros da abertura e o logo são GIFs de 3 quadros de 100 ms que tremem.

Os cenários não tremem: são PNGs parados, na resolução da tela, com o desenho original recolorido na paleta pelo `tools/paleta_cenario.py`. Isso vale para os fundos dos locais, as câmeras e bancadas do tribunal, a parede aberta, a chave no tapete, o formulário e o dossiê na mesa. Cada cor troca pelo brilho: do mais escuro (`#0F380F`) ao mais claro (branco), misturando duas cores vizinhas da paleta entre elas, para as bordas continuarem suaves. Os originais (SVG/foto) continuam nas pastas, ao lado do `.png`. Para refazer um cenário depois de mudar o original:

```
pip install cairosvg numpy pillow
python3 tools/paleta_cenario.py game/scenes/locations/corredor/corredor.svg game/scenes/locations/corredor/corredor.png 1280
```

- `1280`: largura final. Fundos e câmeras usam 1280; objetos de cena usam o dobro do tamanho em que aparecem na tela.
- `--clarear 0.5`: empurra os tons para o lado claro (câmeras do tribunal).

`tools/tremer.py` faz o tremor do WigglyPaint a partir de um quadro só. Foi usado nos desenhos que vieram como gravação da tela do WigglyPaint, com um único quadro do desenho.

---

# Fluxo do jogo

Quatro fases: a abertura, o caso chega, a investigação e o julgamento. O roteiro é o de "Turing's Judgment": o Pericles, promotor-investigador da Operação PessoIA, investiga o Enzo João, um artista de 1 ano de idade denunciado por ser uma Pessoa-IA.

## Fase 0: abertura e casa

| Local | Cena | O que acontece |
| --- | --- | --- |
| Abertura | `locations/abertura/abertura.tscn` | Só quando o jogo abre. Quadros com legenda (veja [IntroSlide](#introslide)): data center, incêndio e o copo d'água (`assets/images/datacenter_intro.gif`, `incendio_intro.gif` e `agua_intro.gif`, em cores), o vídeo das frutas (sem som) em preto e branco, duas cartelas pretas e o logo (`assets/images/logo.gif`, com `remover_fundo_branco` ligado no `.import`, sobre o fundo preto). Clique avança; Esc ou "Pular abertura" vão direto para a casa. O HUD fica escondido. |
| Casa do Pericles | `locations/casa/casa.tscn` | `casa_entrada.dtl` na chegada. Janela, celular e cama só têm falas de ambientação. O formulário da Operação PessoIA, na mesa, abre no leitor de notas; ao fechar, `formulario_assinado.dtl` grava `assinou_formulario` e leva ao escritório. O HUD continua escondido. |

## Fase 1: o caso chega

| Local | Cena | O que acontece |
| --- | --- | --- |
| Escritório | `locations/office/office.tscn` | `intro.dtl` toca na chegada: primeiro dia na Operação PessoIA. A mesa (`timeline_1.dtl`) entrega `attorneys_badge` e `dossie` (a ficha do caso) e grava `pegou_dossie`. A ficha aparece ao lado da mesa e abre no leitor de notas. Ao fechar, grava `leu_dossie` e `ficha_lida.dtl` anota o argumento `denuncia`. A saída para a portaria tem `ItemLock` com `dossie`. |

## Fase 2: investigação

| Local | Cena | O que acontece |
| --- | --- | --- |
| Portaria | `locations/lobby/lobby.tscn` | `portaria_entrada.dtl` na chegada. O porteiro (`timeline_2.dtl`) pode ser pressionado: conta que a denúncia veio da Dona Rosinha, do 9, e fala dos galões de água e dos quadros. Só grava `pressionou_porteiro`; não vira argumento. |
| Corredor | `locations/corredor/corredor.tscn` | `corredor_entrada.dtl` traz a dica: o ambiente de uma Pessoa-IA tem anomalias. Olho mágico (`olho_magico.dtl`) rende `olho_magico`. O tapete deitado na vertical em frente à porta (`tapete.dtl`) rende `chave_apartamento` e `tapete_em_pe`. Porta (`porta.dtl`): sem a chave, parece trancada; com a chave, abre sozinha, rende `porta_sozinha`, grava `abriu_porta` e entra no apartamento. |
| Apartamento | `locations/apartamento/apartamento.tscn` | A porta inteira sai para o corredor. Os objetos estão na tabela abaixo. |

| Objeto | Timeline | Rende |
| --- | --- | --- |
| Geladeira | `geladeira.dtl` | `termostato` (76 °C, anomalia) e `galoes_agua`. Atrás dos galões há um botão: "Apertar" grava `abriu_parede`; "Deixar quieto" pergunta de novo no próximo clique. |
| Quadros na parede | `quadros.dtl` | Nada. Só ambientação. |
| Gaveta 1 | `gaveta_1.dtl` | `polaroids` |
| Gaveta 2 | `gaveta_2.dtl` | `capas_livros` e `cartas` |
| Gaveta 3 | `gaveta_3.dtl` | `pincel_chave` |
| Cama | `cama.dtl` | `almofadas` (anomalia) e `caixa_cadeado`. Com o pincel-chave, a caixa abre: troca `caixa_cadeado` por `rtx_9040` e grava `abriu_caixa`. |
| Mesa de jantar | `mesa_jantar.dtl` | Nada. Garfo de sete dentes e cadeira de cinco pernas não viram argumento. |
| Janela | `janela.dtl` | `janela`. Se o jogador já viu o ar-condicionado, o Pericles entende que é para o frio não escapar. |
| Ar-condicionado | `ar_condicionado.dtl` | `ar_condicionado` (0 °C, barulho de mosquito gigante). |
| Parede falsa | `parede_falsa.dtl` | Só aparece com `abriu_parede`. Rende `porta_secreta`, `mascaras` e `carta_missao`, e o Pericles avisa que já dá para ir ao tribunal. A flag não trava a viagem. |

A ficha só abre com `pegou_dossie`. Depois de `leu_dossie`, o botão "Ir ao tribunal" aparece no canto inferior direito, no escritório, na portaria, no corredor e no apartamento. O clique abre a confirmação. "Ir" muda para o tribunal. "Ficar" e Esc ficam na investigação. O botão some na abertura, na casa, no tribunal, no veredito e no fim de jogo, e fica desligado durante diálogo e nota.

## Fase 3: julgamento

`locations/tribunal/tribunal.tscn` abre `julgamento.dtl`. A timeline grava `em_julgamento` e `set_conviction:0`, e a barra de convicção aparece (veja [ConvictionBar](#convictionbar)). A partir daí, cada fala troca a câmera para quem fala (veja [SpeakerLayer](#speakerlayer)).

O juiz pede um argumento. O menu principal mostra os grupos que ainda têm fala (`GameState.has_argument_in()`) e "Encerrar a acusação", sempre disponível. Cada submenu tem "Voltar". Cada fala entra uma vez por tentativa e só aparece com o item que a libera (`GameState.ARGUMENTS`).

| Menu | Fala | Pontos |
| --- | --- | --- |
| Denúncia da vizinha | Ele não para de trabalhar | -1 |
| Denúncia da vizinha | Os quadros de estilos diferentes (com `polaroids`) | -1: o réu não está sendo julgado por roubo |
| Denúncia da vizinha | As pessoas diferentes que entram no apartamento | +1 com `mascaras`; -1 sem elas ("muito estranho" não é prova) |
| Apartamento | Os galões de água | -1: o Enzo estoca água por causa dos vídeos de apocalipse |
| Apartamento | O ar-condicionado | +1 |
| Apartamento | A janela que não abre | +1 se o jogador tem `ar_condicionado`; -1 sem ele |
| Apartamento | As anomalias do apartamento | +3. O Pericles lista as anomalias que achou |
| O que estava escondido | As capas de livros | +3 |
| O que estava escondido | As cartas com pedidos | +3: parecem prompts |
| O que estava escondido | A porta secreta | -1: humanos também escondem coisas |
| O que estava escondido | A RTX 9040 debaixo da cama | -1: o juiz também esconderia uma placa dessas |

Depois de cada fala, se `GameState.is_discredited()`, a timeline pula para `sem_credibilidade` e vai para `locations/fim_de_jogo/fim_de_jogo.tscn`.

"Encerrar a acusação" pede confirmação ("Ainda não" volta aos argumentos). Com balanço menor ou igual a `0`, o caso acaba em `reu_livre`, no fim de jogo. Com balanço positivo, o Enzo faz a última defesa:

| Escolha | Resultado |
| --- | --- |
| Apresentar a carta da missão | Só com `carta_missao`. Cena especial: PROTESTO!, a carta lida em voz alta, o Enzo admite que seguia instruções. Veredito em `locations/veredito/veredito.tscn` |
| Deixar o juiz decidir | O juiz pesa o balanço e declara o réu culpado. Mesmo veredito |

No fim de jogo e no veredito o HUD some. O botão "Tentar o julgamento de novo" volta ao tribunal com o placar em `0` e com as falas liberadas de novo; os itens continuam no inventário. O botão "Reiniciar o jogo", nessa tela e no veredito, apaga flags e itens e abre o escritório de novo, sem a abertura e sem a casa.
