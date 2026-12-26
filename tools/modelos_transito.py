"""Gera os modelos 3D do transito da fase 3 (sem precisar do Blender):
pedestre, cachorro, gato e porco (blocos coloridos, no estilo do jogo) e as paletas
de cores do carro da contramao (o carro vermelho do v0, em outras cores).

Convencoes do Luanti: o modelo olha para +Z, o eixo Y e para cima, os pes ficam em y=0
e 1 unidade do modelo = 1/10 de no (visual_size 1 = tamanho real em decimetros).
"""
import os
import shutil

from PIL import Image

HOME = os.path.expanduser("~")
MOD = f"{HOME}/.minetest/games/rampa_rush/mods/rr_game"
MODELS, TEX = f"{MOD}/models", f"{MOD}/textures"
V0_CARRO = f"{HOME}/.minetest/games/rampa_rush_v0/mods/rr_game/models/rr_carro.obj"
CELL = 16


def hexa(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def paleta(nome, cores):
    """faixa horizontal de celulas de cor: a celula i fica em u=(i+.5)/n"""
    im = Image.new("RGB", (CELL * len(cores), CELL))
    for i, c in enumerate(cores):
        im.paste(Image.new("RGB", (CELL, CELL), c), (i * CELL, 0))
    im.save(f"{TEX}/{nome}.png")


def obj(nome, caixas, n_cores):
    """caixas: (x0,y0,z0, x1,y1,z1, indice_da_cor)"""
    v, vt, vn, f = [], [], [], []
    normais = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
    for (x0, y0, z0, x1, y1, z1, c) in caixas:
        u = (c + 0.5) / n_cores
        vt.append((u, 0.5))
        t = len(vt)
        cantos = {
            0: [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],
            1: [(x0, y0, z1), (x0, y1, z1), (x0, y1, z0), (x0, y0, z0)],
            2: [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)],
            3: [(x0, y0, z1), (x0, y0, z0), (x1, y0, z0), (x1, y0, z1)],
            4: [(x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z1)],
            5: [(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)],
        }
        for k, nrm in enumerate(normais):
            vn.append(nrm)
            ni = len(vn)
            base = len(v) + 1
            v.extend(cantos[k])
            f.append((base, base + 1, base + 2, t, ni))
            f.append((base, base + 2, base + 3, t, ni))
    with open(f"{MODELS}/{nome}.obj", "w") as o:
        o.write(f"# {nome}: gerado por modelos_transito.py\n")
        for p in v:
            o.write("v %.3f %.3f %.3f\n" % p)
        for p in vt:
            o.write("vt %.4f %.4f\n" % p)
        for p in vn:
            o.write("vn %d %d %d\n" % p)
        for a, b, c, t, n in f:
            o.write(f"f {a}/{t}/{n} {b}/{t}/{n} {c}/{t}/{n}\n")


def espelhar(caixas):
    """acrescenta a copia espelhada em x de cada caixa"""
    out = list(caixas)
    for (x0, y0, z0, x1, y1, z1, c) in caixas:
        out.append((-x1, y0, z0, -x0, y1, z1, c))
    return out


# ---------------------------------------------------------------- pedestre
# cores: 0 pele, 1 cabelo, 2 camisa, 3 calca, 4 sapato, 5 olho
PEDESTRE = espelhar([
    (0.4, 0, -1.7, 3.6, 1.2, 2.7, 4),        # sapato
    (0.4, 1.2, -1.5, 3.6, 8.2, 1.5, 3),      # perna
    (4.0, 9.2, -1.2, 6.0, 15, 1.2, 2),       # braco (manga)
    (4.0, 7.8, -1.1, 6.0, 9.2, 1.1, 0),      # mao
]) + [
    (-4.0, 8.0, -2.0, 4.0, 15.2, 2.0, 2),    # tronco
    (-2.6, 15.2, -2.6, 2.6, 20.4, 2.6, 0),   # cabeca
    (-2.9, 19.0, -2.9, 2.9, 21.0, 2.9, 1),   # cabelo (topo)
    (-2.9, 15.6, -2.9, 2.9, 19.2, -1.6, 1),  # cabelo (nuca)
    (-1.7, 17.4, 2.6, -0.8, 18.4, 2.8, 5),   # olho
    (0.8, 17.4, 2.6, 1.7, 18.4, 2.8, 5),
]
PED_VARIANTES = [
    ("#E8B58C", "#3A2A1C", "#E03C46", "#2B4D9C", "#202020", "#1A1A1A"),
    ("#C98B62", "#1B1B1B", "#F2C230", "#4A6FB5", "#F0F0F0", "#1A1A1A"),
    ("#F2CBA8", "#B5651D", "#3AA655", "#333840", "#5A3A22", "#1A1A1A"),
    ("#8D5A3B", "#101010", "#8E4BC8", "#C9B27C", "#202020", "#F0F0F0"),
]

# ---------------------------------------------------------------- cachorro
# cores: 0 pelo, 1 claro (focinho/peito), 2 escuro (nariz/orelha), 3 olho
CACHORRO = espelhar([
    (0.6, 0, -4.8, 2.0, 3.6, -3.4, 0),       # pata de tras
    (0.6, 0, 1.6, 2.0, 3.6, 3.0, 0),         # pata da frente
    (-2.3, 8.6, 3.4, -1.5, 11.2, 5.0, 2),    # orelha
    (0.9, 9.0, 6.9, 1.5, 9.8, 7.2, 3),       # olho
]) + [
    (-2.2, 3.5, -5.0, 2.2, 8.2, 3.6, 0),     # corpo
    (-1.9, 3.6, 1.6, 1.9, 5.4, 3.7, 1),      # peito claro
    (-2.1, 6.0, 3.0, 2.1, 10.6, 7.0, 0),     # cabeca
    (-1.2, 6.0, 7.0, 1.2, 8.4, 9.4, 1),      # focinho
    (-0.6, 7.4, 9.4, 0.6, 8.4, 9.9, 2),      # nariz
    (-0.45, 7.0, -6.8, 0.45, 10.6, -5.0, 0), # rabo
]
CAO_VARIANTES = [
    ("#9A6B3F", "#F1E2C8", "#2A1B10", "#101010"),
    ("#2B2B2F", "#D9D9D9", "#101010", "#F0F0F0"),
]

# ------------------------------------------------------------------- gato
# cores: 0 pelo, 1 claro, 2 rosa (nariz/orelha), 3 olho
GATO = espelhar([
    (0.4, 0, -4.2, 1.6, 3.2, -3.0, 0),
    (0.4, 0, 1.0, 1.6, 3.2, 2.2, 0),
    (-2.0, 9.4, 3.0, -0.7, 11.8, 4.4, 0),    # orelha
    (0.8, 7.6, 5.4, 1.5, 8.4, 5.7, 3),       # olho
]) + [
    (-1.7, 3.0, -4.6, 1.7, 7.0, 2.6, 0),     # corpo
    (-1.5, 3.1, 0.8, 1.5, 4.6, 2.7, 1),      # peito
    (-2.1, 6.2, 2.2, 2.1, 9.8, 5.6, 0),      # cabeca
    (-0.5, 6.6, 5.6, 0.5, 7.3, 6.0, 2),      # nariz
    (-0.5, 3.4, -7.0, 0.5, 4.4, -4.6, 0),    # rabo (base)
    (-0.5, 4.2, -7.0, 0.5, 11.0, -6.0, 0),   # rabo (ponta para cima)
]
GATO_VARIANTES = [
    ("#E8923A", "#FBE3BD", "#E88FA0", "#3AB05A"),
    ("#8A8F98", "#E6E8EC", "#E88FA0", "#E8C23A"),
    ("#1E1E22", "#5A5A62", "#E88FA0", "#E8C23A"),
]

# ------------------------------------------------------------------ porco
# cores: 0 rosa, 1 rosa escuro (focinho/orelha/casco), 2 olho
PORCO = espelhar([
    (1.8, 0, -6.6, 4.0, 3.8, -4.2, 0),
    (1.8, 0, 2.6, 4.0, 3.8, 5.0, 0),
    (1.8, -0.0, -6.6, 4.0, 0.6, -4.2, 1),    # casco
    (1.8, -0.0, 2.6, 4.0, 0.6, 5.0, 1),
    (-3.1, 10.2, 6.0, -1.7, 12.4, 7.6, 1),   # orelha
    (1.4, 8.8, 9.8, 2.2, 9.7, 10.1, 2),      # olho
]) + [
    (-4.0, 3.6, -7.2, 4.0, 10.6, 5.2, 0),    # corpo
    (-3.1, 5.0, 5.0, 3.1, 10.6, 10.0, 0),    # cabeca
    (-1.9, 5.8, 10.0, 1.9, 8.8, 11.8, 1),    # focinho
    (-0.5, 9.0, -8.4, 0.5, 10.6, -7.2, 1),   # rabinho
]
PORCO_VARIANTES = [("#F4A6B5", "#E07A92", "#1A1A1A")]

# -------------------------------------------------------- carros da contramao
CARRO_COR = [("azul", "#2A6FDB"), ("amarelo", "#F0C419"), ("verde", "#2FA24F"), ("branco", "#E6E9EF")]


def main():
    os.makedirs(MODELS, exist_ok=True)
    obj("rr_pedestre", PEDESTRE, 6)
    obj("rr_cachorro", CACHORRO, 4)
    obj("rr_gato", GATO, 4)
    obj("rr_porco", PORCO, 3)
    for nome, vars_ in (("ped", PED_VARIANTES), ("cachorro", CAO_VARIANTES), ("gato", GATO_VARIANTES),
                        ("porco", PORCO_VARIANTES)):
        for i, cores in enumerate(vars_, 1):
            paleta(f"rr_paleta_{nome}_{i}", [hexa(c) for c in cores])

    # o carro vermelho do v0 serve de carro da contramao: so troca a cor da carroceria
    shutil.copy(V0_CARRO, f"{MODELS}/rr_carro.obj")
    base = Image.open(f"{HOME}/.minetest/games/rampa_rush_v0/mods/rr_game/textures/rr_paleta.png").convert("RGB")
    for i, (nome, cor) in enumerate(CARRO_COR, 1):
        im = base.copy()
        im.paste(Image.new("RGB", (10, 10), hexa(cor)), (0, 0))
        im.save(f"{TEX}/rr_paleta_carro_{i}.png")
    print("ok: modelos e paletas gerados em", MOD)


if __name__ == "__main__":
    main()
