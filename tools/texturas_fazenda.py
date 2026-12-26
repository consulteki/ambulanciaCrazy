"""Gera as texturas da fase 5 (fazenda e aldeia indigena) em 32x32, no mesmo estilo do jogo.
Roda sem Blender: python3 texturas_fazenda.py
"""
import os
import random

from PIL import Image, ImageDraw

HOME = os.path.expanduser("~")
TEX = f"{HOME}/.minetest/games/rampa_rush/mods/rr_game/textures"
N = 32


def salvar(nome, im):
    im.convert("RGB").save(f"{TEX}/rr_{nome}.png")


def ruido(base, var, semente, tam=N):
    """textura com variacao aleatoria suave de brilho"""
    rnd = random.Random(semente)
    im = Image.new("RGB", (tam, tam))
    px = im.load()
    for y in range(tam):
        for x in range(tam):
            d = rnd.randint(-var, var)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in base)
    return im


def mais(cor, d):
    return tuple(max(0, min(255, c + d)) for c in cor)


# ------------------------------------------------------------------ estrada
def estrada(nome, base, trilha, semente):
    im = ruido(base, 9, semente)
    d = ImageDraw.Draw(im)
    rnd = random.Random(semente + 1)
    for _ in range(14):                       # pedrinhas
        x, y = rnd.randrange(N - 1), rnd.randrange(N - 1)
        d.rectangle([x, y, x + 1, y + 1], fill=mais(base, rnd.choice([-28, 22])))
    if trilha:                                 # sulco de pneu no meio da celula
        d.rectangle([12, 0, 19, N], fill=mais(base, -16))
    salvar(nome, im)


# ------------------------------------------------------------------ lavouras
def milho():
    im = ruido((62, 142, 48), 10, 11)
    d = ImageDraw.Draw(im)
    for x in range(1, N, 6):                   # fileiras de plantas
        d.rectangle([x, 0, x + 2, N], fill=(44, 112, 38))
        d.rectangle([x + 1, 0, x + 1, N], fill=(90, 168, 62))
    rnd = random.Random(5)
    for _ in range(14):                        # espigas amarelas
        x, y = rnd.randrange(N - 2), rnd.randrange(4, N - 6)
        d.rectangle([x, y, x + 1, y + 3], fill=(236, 196, 60))
    salvar("milho", im)
    top = ruido((72, 152, 52), 14, 12)
    dt = ImageDraw.Draw(top)
    for k in range(-N, N, 6):                  # folhas em diagonal
        dt.line([k, 0, k + N, N], fill=(46, 118, 40), width=2)
    salvar("milho_topo", top)


def trigo():
    im = ruido((226, 188, 74), 9, 21)
    d = ImageDraw.Draw(im)
    for x in range(0, N, 4):
        d.line([x, 0, x, N], fill=(196, 150, 48))
        d.line([x + 2, 0, x + 2, N], fill=(244, 212, 108))
    salvar("trigo", im)
    top = ruido((222, 182, 70), 12, 22)
    dt = ImageDraw.Draw(top)
    for y in range(0, N, 4):
        dt.line([0, y, N, y], fill=(200, 156, 52))
    salvar("trigo_topo", top)


# ------------------------------------------------------------------ celeiro e silo
def celeiro():
    im = ruido((176, 42, 34), 7, 31)
    d = ImageDraw.Draw(im)
    for x in range(0, N, 4):
        d.line([x, 0, x, N], fill=(130, 28, 24))
    salvar("celeiro", im)
    x_ = im.copy()                             # portao: moldura branca com X
    dx = ImageDraw.Draw(x_)
    dx.rectangle([0, 0, N - 1, N - 1], outline=(244, 240, 232), width=3)
    dx.line([0, 0, N - 1, N - 1], fill=(244, 240, 232), width=3)
    dx.line([0, N - 1, N - 1, 0], fill=(244, 240, 232), width=3)
    salvar("celeiro_x", x_)
    t = ruido((96, 72, 62), 8, 32)
    dt = ImageDraw.Draw(t)
    for y in range(0, N, 5):
        dt.line([0, y, N, y], fill=(66, 48, 42))
    salvar("celeiro_teto", t)


def silo():
    im = ruido((190, 196, 202), 5, 41)
    d = ImageDraw.Draw(im)
    for y in range(0, N, 8):
        d.line([0, y, N, y], fill=(140, 148, 156), width=2)
    for x in (0, 16):
        d.line([x, 0, x, N], fill=(160, 168, 176))
    salvar("silo", im)
    salvar("silo_topo", ruido((120, 128, 136), 6, 42))


# ------------------------------------------------------------------ obstaculos
def fardo():
    im = ruido((216, 176, 66), 12, 51)
    d = ImageDraw.Draw(im)
    rnd = random.Random(52)
    for _ in range(60):                        # fios de palha
        x, y = rnd.randrange(N - 6), rnd.randrange(N)
        d.line([x, y, x + rnd.randint(3, 6), y], fill=rnd.choice([(188, 146, 44), (238, 204, 96)]))
    for x in (9, 22):                          # barbantes
        d.line([x, 0, x, N], fill=(96, 70, 30), width=2)
    salvar("fardo", im)
    salvar("fardo_topo", ruido((206, 166, 58), 10, 53))


def caixote():
    im = ruido((178, 128, 72), 8, 61)
    d = ImageDraw.Draw(im)
    for y in range(0, N, 8):
        d.line([0, y, N, y], fill=(120, 84, 44))
    d.rectangle([0, 0, N - 1, N - 1], outline=(110, 76, 40), width=3)
    d.line([3, 3, N - 4, N - 4], fill=(120, 84, 44), width=3)
    d.line([3, N - 4, N - 4, 3], fill=(120, 84, 44), width=3)
    salvar("caixote", im)


# ------------------------------------------------------------------ aldeia
def palha():
    im = ruido((190, 152, 78), 10, 71)
    d = ImageDraw.Draw(im)
    rnd = random.Random(72)
    for _ in range(70):                        # feixes de palha caindo
        x, y = rnd.randrange(N), rnd.randrange(N - 7)
        d.line([x, y, x + rnd.randint(-1, 1), y + rnd.randint(4, 8)],
               fill=rnd.choice([(150, 112, 50), (224, 190, 108), (170, 130, 60)]))
    for y in (7, 15, 23, 31):                  # amarras
        d.line([0, y, N, y], fill=(110, 78, 40))
    salvar("palha", im)


def grafismo():
    """faixa de grafismo geometrico (vermelho, preto e branco) sobre fundo de argila"""
    fundo, verm, preto, branco = (232, 214, 178), (176, 40, 30), (30, 26, 24), (248, 244, 236)
    im = Image.new("RGB", (N, N), fundo)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, N, 3], fill=preto)
    d.rectangle([0, N - 4, N, N], fill=preto)
    for x in range(0, N, 8):                   # losangos
        cx = x + 4
        d.polygon([(cx, 6), (cx + 4, 16), (cx, 26), (cx - 4, 16)], fill=verm)
        d.polygon([(cx, 11), (cx + 2, 16), (cx, 21), (cx - 2, 16)], fill=branco)
        d.rectangle([cx - 1, 15, cx, 16], fill=preto)
    salvar("grafismo", im)


def penas():
    for nome, cor in (("vermelha", (204, 34, 44)), ("azul", (34, 112, 204)), ("amarela", (244, 200, 40))):
        im = Image.new("RGB", (N, N), cor)
        d = ImageDraw.Draw(im)
        d.line([N // 2, 0, N // 2, N], fill=mais(cor, 40), width=3)
        for x in (4, 27):
            d.line([x, 0, x, N], fill=mais(cor, -50), width=2)
        salvar(f"pena_{nome}", im)


def fogo():
    rnd = random.Random(81)
    im = Image.new("RGB", (N, N))
    px = im.load()
    for y in range(N):
        for x in range(N):
            t = (y / N) + rnd.uniform(-0.18, 0.18)
            px[x, y] = (255, int(70 + 170 * (1 - t)), int(20 + 40 * (1 - t)))
    salvar("fogo", im)


def porta_oca():
    im = ruido((44, 30, 22), 5, 91)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, N - 1, N - 1], outline=(88, 62, 40), width=2)
    salvar("oca_porta", im)


# ------------------------------------------------------------------ letras D e E (como as outras)
GLIFOS = {
    "D": ["1110", "1001", "1001", "1001", "1001", "1001", "1110"],
    "E": ["1111", "1000", "1000", "1110", "1000", "1000", "1111"],
}


def letras():
    for ch, linhas in GLIFOS.items():
        im = Image.new("RGB", (N, N), (245, 245, 250))
        d = ImageDraw.Draw(im)
        for r, linha in enumerate(linhas):
            for c, v in enumerate(linha):
                if v == "1":
                    d.rectangle([6 + c * 5, 3 + r * 4, 6 + c * 5 + 4, 3 + r * 4 + 3], fill=(205, 25, 25))
        salvar(f"letra_{ch}", im)


def main():
    estrada("estrada_fazenda", (198, 160, 104), False, 1)
    estrada("estrada_fazenda_trilha", (188, 148, 94), True, 2)
    milho()
    trigo()
    celeiro()
    silo()
    fardo()
    caixote()
    palha()
    grafismo()
    penas()
    fogo()
    porta_oca()
    letras()
    print("ok: texturas da fazenda e da aldeia geradas")


if __name__ == "__main__":
    main()
