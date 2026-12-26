"""Transforma uma foto em desenho (cartoon) mantendo a semelhanca com a pessoa.

Passos: recorte quadrado -> suavizacao que preserva bordas (mediana) -> cores em
poucos tons (efeito de tinta/"cel shading") -> contornos escuros nos tracos fortes
-> moldura. So usa Pillow, numpy e scipy.

Uso:  python3 desenho.py foto.jpg saida.png
"""
import sys

import numpy as np
from PIL import Image, ImageFilter, ImageOps
from scipy import ndimage as ndi

TAM = 200          # tamanho final do quadro (px)
TRABALHO = 400     # resolucao em que o efeito e calculado
TINTA = (32, 24, 40)


def caixa(w, h, cx=0.5, cy=0.44, zoom=0.80):
    """quadrado de recorte (esq, topo, dir, base) para uma imagem w x h.
    O launcher desenha esta mesma caixa como guia na previa da camera."""
    s = int(min(w, h) * zoom)
    esq = int(round(min(max(cx * w - s / 2, 0), w - s)))
    topo = int(round(min(max(cy * h - s / 2, 0), h - s)))
    return esq, topo, esq + s, topo + s


def recorte_quadrado(img):
    return img.crop(caixa(*img.size))


def desenhar(img):
    """img: PIL (qualquer tamanho) -> PIL RGB TRABALHOxTRABALHO em estilo desenho"""
    img = ImageOps.exif_transpose(img).convert("RGB")
    img = recorte_quadrado(img).resize((TRABALHO, TRABALHO), Image.LANCZOS)

    # 1. suaviza as texturas (pele, ruido) sem borrar os contornos
    liso = img.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MedianFilter(5))
    liso = liso.filter(ImageFilter.GaussianBlur(1.2))

    # 2. poucos tons de brilho e de cor, mantendo o matiz (semelhanca)
    hsv = np.asarray(liso.convert("HSV"), dtype=np.float32)
    H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    V = ndi.gaussian_filter(V, 1.5)
    V = np.round(V / 255 * 6) / 6 * 255
    S = np.clip(S * 1.3, 0, 255)
    S = np.round(S / 255 * 5) / 5 * 255
    cores = Image.fromarray(np.stack([H, S, V], -1).astype(np.uint8), "HSV").convert("RGB")
    cores = np.asarray(cores, dtype=np.float32)

    # 3. contornos finos: so bordas fortes e tracos escuros pequenos (olhos, sobrancelhas, boca)
    cinza = np.asarray(img.convert("L"), dtype=np.float32)
    suave = ndi.gaussian_filter(cinza, 2.0)
    gx, gy = ndi.sobel(suave, axis=1), ndi.sobel(suave, axis=0)
    borda = np.hypot(gx, gy) > 62
    fino = ndi.gaussian_filter(cinza, 1.2)
    escuro = (ndi.uniform_filter(fino, 17) - fino) > 28
    tracos = borda | escuro
    # tira pontinhos soltos
    rot, n = ndi.label(tracos, structure=np.ones((3, 3)))
    if n:
        tam = ndi.sum(tracos, rot, index=np.arange(1, n + 1))
        tracos = np.isin(rot, np.nonzero(tam >= 40)[0] + 1)

    saida = cores.copy()
    saida[tracos] = TINTA
    return Image.fromarray(saida.astype(np.uint8))


def moldura(img, tam=TAM):
    """foto com borda branca (6 px) e vermelha (4 px) -> tam x tam"""
    img = img.convert("RGB").resize((tam - 20, tam - 20), Image.LANCZOS)
    quadro = Image.new("RGB", (tam, tam), (190, 30, 40))
    quadro.paste(Image.new("RGB", (tam - 8, tam - 8), (255, 255, 255)), (4, 4))
    quadro.paste(img, (10, 10))
    return quadro


def foto_para_quadro(img):
    return moldura(desenhar(img))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    foto_para_quadro(Image.open(sys.argv[1])).save(sys.argv[2])
    print("ok:", sys.argv[2])
