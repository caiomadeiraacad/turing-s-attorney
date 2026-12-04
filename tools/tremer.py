"""Gera um GIF de 3 quadros que treme, a partir de um quadro parado.

Uso: python3 -I tremer.py entrada.gif saida.gif [amplitude] [semente]
O quadro 0 é o desenho original. Os quadros 1 e 2 são o mesmo desenho
deslocado por um campo de ruído suave (cada região anda até `amplitude`
pixels). A cor de cada pixel é copiada de um pixel vizinho do original,
então nenhuma cor nova aparece: a paleta continua a mesma.
"""
import sys
import numpy as np
from PIL import Image

RECORTE_DA_AREA_DE_DESENHO = (5, 22, 360, 283)  # dentro da moldura, na gravação de tela 512x342
ESPACO_ENTRE_PONTOS_DO_RUIDO = 14               # pixels entre os pontos sorteados do campo de deslocamento


def carregar_quadro(caminho):
    imagem = Image.open(caminho)
    imagem.seek(0)
    quadro = imagem.convert("RGB")
    if quadro.size == (512, 342):  # gravação da tela inteira do WigglyPaint: pega só o desenho
        quadro = quadro.crop(RECORTE_DA_AREA_DE_DESENHO)
    return np.asarray(quadro)


def campo_de_deslocamento(altura, largura, amplitude, gerador):
    linhas = altura // ESPACO_ENTRE_PONTOS_DO_RUIDO + 2
    colunas = largura // ESPACO_ENTRE_PONTOS_DO_RUIDO + 2
    pontos = gerador.uniform(-amplitude, amplitude, (linhas, colunas)).astype(np.float32)
    # amplia os pontos sorteados até o tamanho da imagem, com transição suave entre eles
    suave = Image.fromarray(pontos, mode="F").resize(
        (colunas * ESPACO_ENTRE_PONTOS_DO_RUIDO, linhas * ESPACO_ENTRE_PONTOS_DO_RUIDO), Image.BILINEAR)
    return np.asarray(suave)[:altura, :largura]


def tremer(pixels, amplitude, gerador):
    altura, largura, _ = pixels.shape
    deslocamento_x = campo_de_deslocamento(altura, largura, amplitude, gerador)
    deslocamento_y = campo_de_deslocamento(altura, largura, amplitude, gerador)
    linhas, colunas = np.mgrid[0:altura, 0:largura]
    origem_x = np.clip(np.rint(colunas + deslocamento_x), 0, largura - 1).astype(int)
    origem_y = np.clip(np.rint(linhas + deslocamento_y), 0, altura - 1).astype(int)
    return pixels[origem_y, origem_x]


def main():
    entrada, saida = sys.argv[1], sys.argv[2]
    amplitude = float(sys.argv[3]) if len(sys.argv) > 3 else 1.5
    semente = int(sys.argv[4]) if len(sys.argv) > 4 else 7
    gerador = np.random.default_rng(semente)
    original = carregar_quadro(entrada)
    quadros = [original, tremer(original, amplitude, gerador), tremer(original, amplitude, gerador)]
    imagens = [Image.fromarray(q) for q in quadros]
    imagens[0].save(saida, save_all=True, append_images=imagens[1:], duration=100, loop=0)


if __name__ == "__main__":
    main()
