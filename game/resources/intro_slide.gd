class_name IntroSlide
extends Resource

## Um quadro da abertura. Com imagem ou vídeo, o texto aparece como legenda embaixo.
## Sem nenhum dos dois, o fundo fica preto e o texto vai para o meio da tela.

## Imagem de fundo, esticada para cobrir a tela. O que sobra nas bordas é cortado.
@export var image: Texture2D
## Vídeo de fundo, sempre sem som. Com vídeo, a imagem é ignorada.
@export var video: VideoStream
## Texto do quadro.
@export_multiline var text: String = ""
## Mostra a imagem ou o vídeo em tons de cinza.
@export var grayscale: bool = false
## Texto grande no meio da tela, para a cartela com o título.
@export var is_title: bool = false
## Segundos com o quadro parado na tela, sem contar os fades de entrada e de saída.
@export var duration: float = 5.0
