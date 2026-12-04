extends Node

## Flags da história que não são itens do inventário.
## Também guarda a convicção do juiz no julgamento (a barra de HUMANO a IA).

signal flag_changed(flag: String, value: bool)
## delta é o quanto add_conviction() mudou o placar. set_conviction() emite com delta 0.
signal conviction_changed(value: int, delta: int)

## Ponta HUMANO da barra. Chegar aqui encerra o caso: o promotor perdeu a credibilidade.
const CONVICTION_MIN := -5
## Ponta IA da barra. O placar passa deste valor; a barra só fica cheia.
const CONVICTION_MAX := 5

## Falas do julgamento. Cada uma só pode ser dita uma vez por tentativa.
## O valor lista os ids do Inventory que liberam a fala: basta ter um deles.
const ARGUMENTS := {
	"tempo_trabalho": ["denuncia"],
	"estilos": ["polaroids"],
	"pessoas": ["denuncia"],
	"agua": ["galoes_agua"],
	"ar_condicionado": ["ar_condicionado"],
	"janela": ["janela"],
	"anomalias": ["olho_magico", "tapete_em_pe", "porta_sozinha", "termostato", "almofadas"],
	"capas_livros": ["capas_livros"],
	"cartas": ["cartas"],
	"porta_secreta": ["porta_secreta"],
	"rtx": ["rtx_9040"],
}

## Menus do julgamento. Cada grupo lista as falas que aparecem nele.
const ARGUMENT_GROUPS := {
	"denuncia": ["tempo_trabalho", "estilos", "pessoas"],
	"apartamento": ["agua", "ar_condicionado", "janela", "anomalias"],
	"escondido": ["capas_livros", "cartas", "porta_secreta", "rtx"],
}

var conviction := 0

var _flags: Dictionary = {}


func set_flag(flag: String, value: bool = true) -> void:
	if flag.is_empty():
		return
	_flags[flag] = value
	flag_changed.emit(flag, value)


func has_flag(flag: String) -> bool:
	return bool(_flags.get(flag, false))


func clear_flag(flag: String) -> void:
	set_flag(flag, false)


## Grava o placar sem animar a barra. O julgamento chama com 0 ao começar.
func set_conviction(value: int) -> void:
	conviction = maxi(value, CONVICTION_MIN)
	conviction_changed.emit(conviction, 0)


## Soma ao placar: positivo puxa para IA, negativo para HUMANO. Não passa de CONVICTION_MIN.
func add_conviction(amount: int) -> void:
	var previous := conviction
	conviction = maxi(conviction + amount, CONVICTION_MIN)
	conviction_changed.emit(conviction, conviction - previous)


## A barra chegou à ponta HUMANO.
func is_discredited() -> bool:
	return conviction <= CONVICTION_MIN


## Balanço positivo: mais argumentos válidos que inválidos.
func is_convinced() -> bool:
	return conviction > 0


## Apaga as falas desta tentativa. A timeline do julgamento chama ao começar, inclusive no "tentar de novo".
func clear_spoken_arguments() -> void:
	for argument_id in ARGUMENTS:
		clear_flag(_spoken_flag(argument_id))


## Marca a fala como já dita. Uma fala desconhecida é ignorada.
func speak_argument(argument_id: String) -> void:
	if not ARGUMENTS.has(argument_id):
		push_warning("GameState: unknown argument '%s'" % argument_id)
		return
	set_flag(_spoken_flag(argument_id))


## A fala ainda não foi dita nesta tentativa, e o jogador tem um dos itens que a liberam.
func can_speak(argument_id: String) -> bool:
	if not ARGUMENTS.has(argument_id) or has_flag(_spoken_flag(argument_id)):
		return false
	for item_id in ARGUMENTS[argument_id]:
		if Inventory.has(item_id):
			return true
	return false


## Ainda há fala disponível no menu [param group], uma chave de ARGUMENT_GROUPS.
func has_argument_in(group: String) -> bool:
	for argument_id in ARGUMENT_GROUPS.get(group, []):
		if can_speak(argument_id):
			return true
	return false


func _spoken_flag(argument_id: String) -> String:
	return "falou_" + argument_id


## Volta flags e placar ao começo da partida.
func reset() -> void:
	var names: Array = _flags.keys()
	_flags.clear()
	for flag in names:
		flag_changed.emit(str(flag), false)
	set_conviction(0)
