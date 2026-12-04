"""Recolore um cenário (SVG ou foto) com a paleta verde do jogo, sem pixelar e sem tremer.

Cada pixel troca de cor pelo brilho: do mais escuro (#0F380F) ao mais claro (branco),
passando por #306230, #8BAC0F e #CADC9F. Entre duas cores da paleta, o tom é a mistura
das duas, para as bordas continuarem suaves. A transparência da fonte é mantida.

Uso: python3 -I paleta_cenario.py entrada saida.png largura [--clarear X]
  largura    largura final em pixels (a altura segue a proporção da fonte)
  --clarear  de 0 a 1: empurra os tons para o lado claro (0.35 deixa o mais escuro em
             #306230). Usado nas câmeras do tribunal, para o personagem aparecer na frente.
"""
import argparse
import io

import cairosvg
import numpy as np
from PIL import Image

# brilho (0 = preto, 1 = branco) -> cor da paleta
PARADAS_DE_BRILHO = [0.00, 0.30, 0.55, 0.80, 1.00]
CORES = np.array([
    (15, 56, 15),      # #0F380F
    (48, 98, 48),      # #306230
    (139, 172, 15),    # #8BAC0F
    (202, 220, 159),   # #CADC9F
    (255, 255, 255),   # branco
], np.float32)


def carregar(caminho, largura):
    if caminho.endswith(".svg"):
        png = cairosvg.svg2png(url=caminho, output_width=largura)
        return Image.open(io.BytesIO(png)).convert("RGBA")
    imagem = Image.open(caminho).convert("RGBA")
    altura = round(imagem.height * largura / imagem.width)
    return imagem.resize((largura, altura), Image.LANCZOS)


def recolorir(imagem, clarear):
    pixels = np.asarray(imagem).astype(np.float32)
    brilho = (0.299 * pixels[..., 0] + 0.587 * pixels[..., 1] + 0.114 * pixels[..., 2]) / 255.0
    brilho = clarear + (1.0 - clarear) * brilho
    saida = np.empty_like(pixels)
    for canal in range(3):
        saida[..., canal] = np.interp(brilho, PARADAS_DE_BRILHO, CORES[:, canal])
    saida[..., 3] = pixels[..., 3]
    return Image.fromarray(np.clip(saida, 0, 255).astype(np.uint8), "RGBA")


def main():
    argumentos = argparse.ArgumentParser()
    argumentos.add_argument("entrada")
    argumentos.add_argument("saida")
    argumentos.add_argument("largura", type=int)
    argumentos.add_argument("--clarear", type=float, default=0.0)
    a = argumentos.parse_args()
    recolorir(carregar(a.entrada, a.largura), a.clarear).save(a.saida)


if __name__ == "__main__":
    main()
