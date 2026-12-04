"""Desenha um SVG ou abre uma foto como RGBA no tamanho pedido."""
import io
import cairosvg
from PIL import Image


def carregar(caminho, largura, altura):
    if caminho.endswith(".svg"):
        png = cairosvg.svg2png(url=caminho, output_width=largura, output_height=altura)
        return Image.open(io.BytesIO(png)).convert("RGBA")
    return Image.open(caminho).convert("RGBA").resize((largura, altura), Image.LANCZOS)
