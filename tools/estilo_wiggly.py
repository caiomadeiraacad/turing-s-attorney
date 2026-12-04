"""Converte uma imagem (SVG ou foto) para o estilo dos desenhos do WigglyPaint do jogo.

O que ele faz, nesta ordem:
1. Desenha a fonte em alta resolução (4x o tamanho final) para achar os contornos.
2. Contornos: bordas da imagem (Canny), engrossadas e levemente tremidas, na cor mais escura.
3. Preenchimento: reduz a imagem ao tamanho final e troca cada pixel por um dos 4 tons
   claros da paleta, pelo brilho, com um pouco de ruído (o pontilhado do WigglyPaint).
4. Textura de marcador: manchinhas um tom mais claro dentro das áreas pintadas.
5. Traço feito à mão: deforma a imagem toda com um ruído suave, para nenhuma linha ficar reta.
6. Três quadros: o quadro 0 e mais dois com as linhas tremendo (como o WigglyPaint).
Cada pixel final é sempre uma das 5 cores da paleta, ou transparente.

Uso: python3 -I estilo_wiggly.py entrada saida.gif largura altura [opções]
  --foto          fonte é foto: simplifica antes de achar contornos
  --alpha         mantém a transparência da fonte (bancadas, objetos de cena)
  --semente N     sorteio do ruído
  --clarear X     soma X ao brilho (de -0.3 a 0.3) antes de escolher os tons
  --previa ARQ    salva também um PNG grande do quadro 0, para conferir
"""
import argparse
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from rasterizar import carregar  # noqa: E402

# Paleta tirada dos desenhos do usuário, do mais claro ao mais escuro.
BRANCO = (255, 255, 255)
VERDE_CLARO = (202, 220, 159)   # #CADC9F
VERDE_MEDIO = (139, 172, 15)    # #8BAC0F
VERDE_ESCURO = (48, 98, 48)     # #306230
CONTORNO = (15, 56, 15)         # #0F380F
TONS = [BRANCO, VERDE_CLARO, VERDE_MEDIO, VERDE_ESCURO, CONTORNO]
COR_TRANSPARENTE = (255, 0, 255)  # só para marcar o índice transparente no GIF

# Limites de brilho (0 = preto, 1 = branco) entre os tons, do claro para o escuro.
LIMITES_DE_BRILHO = [0.78, 0.55, 0.33, 0.13]
CURVA_DE_BRILHO = 0.75           # < 1 clareia os tons médios (os desenhos são quase todos papel branco)
AMPLITUDE_DAS_MANCHAS_FOTO = 0.05  # ruído em manchas somado ao brilho das fotos: bordas de tom irregulares
AMPLITUDE_DO_PONTILHADO = 0.02   # um pouco de ruído pixel a pixel
AMPLITUDE_DO_TREMOR = 2.0        # mesma calibração dos GIFs recuperados
ESPACO_DO_TREMOR = 14
AMPLITUDE_DO_TRACO_A_MAO = 1.6   # deformação fixa que entorta as linhas retas
ESPACO_DO_TRACO_A_MAO = 26
FATOR_DE_DETALHE = 4             # resolução da fonte para achar contornos


def campo_suave(altura, largura, amplitude, espaco, gerador):
    linhas = altura // espaco + 2
    colunas = largura // espaco + 2
    pontos = gerador.uniform(-amplitude, amplitude, (linhas, colunas)).astype(np.float32)
    suave = cv2.resize(pontos, (colunas * espaco, linhas * espaco), interpolation=cv2.INTER_LINEAR)
    return suave[:altura, :largura]


def deformar(indices, amplitude, espaco, gerador):
    """Move cada pixel até `amplitude` pixels, copiando de um vizinho (nenhuma cor nova)."""
    altura, largura = indices.shape
    dx = campo_suave(altura, largura, amplitude, espaco, gerador)
    dy = campo_suave(altura, largura, amplitude, espaco, gerador)
    linhas, colunas = np.mgrid[0:altura, 0:largura]
    origem_x = np.clip(np.rint(colunas + dx), 0, largura - 1).astype(int)
    origem_y = np.clip(np.rint(linhas + dy), 0, altura - 1).astype(int)
    return indices[origem_y, origem_x]


def brilho(rgb):
    return (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0


def simplificar_foto(rgb_detalhe):
    """Foto tem textura demais: alisa várias vezes mantendo as bordas fortes."""
    imagem = rgb_detalhe.astype(np.uint8)
    for _ in range(6):
        imagem = cv2.bilateralFilter(imagem, 9, 50, 9)
    return cv2.medianBlur(imagem, 7)


def achar_contornos(rgb_detalhe, foto):
    imagem = rgb_detalhe.astype(np.uint8)
    if foto:
        bordas = cv2.Canny(cv2.cvtColor(imagem, cv2.COLOR_RGB2GRAY), 40, 110)
        # tira pedacinhos soltos de borda (ruído da foto)
        quantos, rotulos, info, _ = cv2.connectedComponentsWithStats(bordas, connectivity=8)
        tamanho_minimo = 40 * FATOR_DE_DETALHE // 4
        manter = np.zeros(quantos, bool)
        manter[1:] = info[1:, cv2.CC_STAT_AREA] >= tamanho_minimo
        bordas = np.where(manter[rotulos], 255, 0).astype(np.uint8)
    else:
        imagem = cv2.GaussianBlur(imagem, (3, 3), 0)
        bordas = np.zeros(imagem.shape[:2], np.uint8)
        for canal in range(3):  # borda de cor também conta (duas cores com o mesmo brilho)
            bordas |= cv2.Canny(imagem[..., canal], 40, 110)
    return bordas


def estilizar(fonte_rgba_detalhe, largura, altura, foto, usar_alpha, clarear, gerador):
    detalhe = np.asarray(fonte_rgba_detalhe).astype(np.float32)
    rgb_detalhe = detalhe[..., :3]
    alpha_detalhe = detalhe[..., 3] / 255.0
    # fundo transparente da fonte vira branco para não gerar bordas falsas
    rgb_detalhe = rgb_detalhe * alpha_detalhe[..., None] + 255.0 * (1.0 - alpha_detalhe[..., None])

    if foto:
        rgb_detalhe = simplificar_foto(rgb_detalhe).astype(np.float32)

    # 1. contornos em alta resolução, reduzidos para o tamanho final (qualquer borda no bloco conta)
    bordas = achar_contornos(rgb_detalhe, foto)
    if usar_alpha:
        borda_alpha = cv2.Canny((alpha_detalhe * 255).astype(np.uint8), 50, 150)
        bordas |= borda_alpha
    bordas_final = cv2.resize(bordas, (largura, altura), interpolation=cv2.INTER_AREA) > 40
    # engrossa um pouco, de forma irregular (traço de caneta)
    grosso = cv2.dilate(bordas_final.astype(np.uint8), np.ones((2, 2), np.uint8)).astype(bool)
    falhas = gerador.random(grosso.shape) < 0.12
    contorno = (bordas_final | (grosso & ~falhas))

    # 2. tons: imagem reduzida, brilho com contraste esticado + ruído, escolhe o tom
    rgb_final = cv2.resize(rgb_detalhe, (largura, altura), interpolation=cv2.INTER_AREA)
    luz = brilho(rgb_final)
    if foto:  # foto costuma ser apagada: estica o contraste
        baixo, alto = np.percentile(luz, 5), np.percentile(luz, 95)
        luz = np.clip((luz - baixo) / max(alto - baixo, 1e-3), 0, 1)
    luz = np.clip(luz, 0, 1) ** CURVA_DE_BRILHO + clarear
    manchas_de_tom = cv2.GaussianBlur(gerador.standard_normal(luz.shape).astype(np.float32), (0, 0), 1.3)
    manchas_de_tom /= max(float(manchas_de_tom.std()), 1e-6)
    if foto:  # na arte vetorial cada área lisa fica com um tom só; a textura vem das manchinhas
        luz = luz + AMPLITUDE_DAS_MANCHAS_FOTO * manchas_de_tom
        luz = luz + gerador.uniform(-AMPLITUDE_DO_PONTILHADO, AMPLITUDE_DO_PONTILHADO, luz.shape)
    indices = np.zeros(luz.shape, np.int32)  # 0 = branco
    for numero, limite in enumerate(LIMITES_DE_BRILHO):
        indices[luz < limite] = numero + 1
    if foto:  # junta os pontinhos soltos da foto em manchas maiores, como pintura de marcador
        tons = indices.astype(np.uint8)
        for _ in range(2):
            tons = cv2.medianBlur(tons, 3)
        indices = tons.astype(np.int32)

    # 3. textura de marcador: manchinhas um tom mais claro dentro do que foi pintado
    manchas = cv2.GaussianBlur(gerador.random(luz.shape).astype(np.float32), (0, 0), 0.9)
    manchas = manchas > np.percentile(manchas, 93)
    pintado = (indices >= 1) & (indices <= 3)
    indices[pintado & manchas] -= 1

    # 4. contorno por cima
    indices[contorno] = 4

    # 5. transparência (só bancadas e objetos)
    if usar_alpha:
        alpha_final = cv2.resize(alpha_detalhe, (largura, altura), interpolation=cv2.INTER_AREA) > 0.5
        indices[~alpha_final] = 5  # 5 = transparente

    # 6. traço feito à mão: deformação fixa
    return deformar(indices, AMPLITUDE_DO_TRACO_A_MAO, ESPACO_DO_TRACO_A_MAO, gerador)


def para_imagem_p(indices):
    imagem = Image.fromarray(indices.astype(np.uint8), mode="P")
    paleta = []
    for cor in TONS + [COR_TRANSPARENTE]:
        paleta.extend(cor)
    paleta.extend([0, 0, 0] * (256 - len(TONS) - 1))
    imagem.putpalette(paleta)
    return imagem


def main():
    argumentos = argparse.ArgumentParser()
    argumentos.add_argument("entrada")
    argumentos.add_argument("saida")
    argumentos.add_argument("largura", type=int)
    argumentos.add_argument("altura", type=int)
    argumentos.add_argument("--foto", action="store_true")
    argumentos.add_argument("--alpha", action="store_true")
    argumentos.add_argument("--semente", type=int, default=1)
    argumentos.add_argument("--clarear", type=float, default=0.0)
    argumentos.add_argument("--previa")
    a = argumentos.parse_args()

    gerador = np.random.default_rng(a.semente)
    detalhe = carregar(a.entrada, a.largura * FATOR_DE_DETALHE, a.altura * FATOR_DE_DETALHE)
    base = estilizar(detalhe, a.largura, a.altura, a.foto, a.alpha, a.clarear, gerador)
    quadros = [base,
               deformar(base, AMPLITUDE_DO_TREMOR, ESPACO_DO_TREMOR, gerador),
               deformar(base, AMPLITUDE_DO_TREMOR, ESPACO_DO_TREMOR, gerador)]
    imagens = [para_imagem_p(q) for q in quadros]
    opcoes = dict(save_all=True, append_images=imagens[1:], duration=100, loop=0, optimize=False)
    if a.alpha:
        opcoes.update(transparency=5, disposal=2)
    imagens[0].save(a.saida, **opcoes)
    if a.previa:
        previa = imagens[0].convert("RGB").resize((a.largura * 2, a.altura * 2), Image.NEAREST)
        previa.save(a.previa)


if __name__ == "__main__":
    main()
