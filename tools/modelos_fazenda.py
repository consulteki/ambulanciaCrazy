"""Gera os modelos 3D da fase 5 (fazenda): trator, colheitadeira, boi, cavalo, cobra, javali,
ovelha e galinha (blocos coloridos, no estilo do jogo). Sem Blender: python3 modelos_fazenda.py

Mesmas convencoes de modelos_transito.py: o modelo olha para +Z, Y para cima, pes em y=0,
1 unidade = 1/10 de no.
"""
import math

from modelos_transito import espelhar, hexa, obj, paleta

# ---------------------------------------------------------------- trator
# cores: 0 carroceria, 1 preto (pneus/escape), 2 cinza, 3 vidro, 4 amarelo (cubos de roda), 5 farol
TRATOR = espelhar([
    (11, 0, -21, 16, 22, -1, 1),            # pneu traseiro
    (16, 8, -15, 17, 14, -7, 4),            # cubo
    (11, 0, 13, 14, 12, 24, 1),             # pneu dianteiro
    (14, 4, 16, 15, 8, 21, 4),
    (10.5, 22, -21, 16.5, 23.5, 0, 0),      # paralama
    (3, 15, 26.5, 5, 17, 27.6, 5),          # farol
]) + [
    (-8, 6, -16, 8, 12, 10, 1),             # chassi
    (-7, 8, 2, 7, 20, 26, 0),               # capo
    (-6, 9, 26, 6, 18, 27, 2),              # grade
    (-9, 12, -16, 9, 32, 3, 0),             # cabine
    (-9.5, 20, -14, 9.5, 31, 1, 3),         # vidros
    (-10, 32, -17, 10, 33.6, 4, 0),         # teto
    (4, 20, 14, 5.6, 33, 15.6, 1),          # escapamento
    (-6, 12, -22, 6, 20, -16, 2),           # engate traseiro
]
TRATOR_VARIANTES = [
    ("#3C9441", "#1E1E20", "#AEB2B8", "#8FCBE8", "#F0C828", "#FFF2A0"),
    ("#C63A2C", "#1E1E20", "#AEB2B8", "#8FCBE8", "#E8E8E8", "#FFF2A0"),
    ("#2D63B3", "#1E1E20", "#AEB2B8", "#8FCBE8", "#F0C828", "#FFF2A0"),
]

# ---------------------------------------------------------------- colheitadeira
# cores: 0 carroceria, 1 preto, 2 cinza, 3 vidro, 4 amarelo (plataforma), 5 farol
COLHEITADEIRA = espelhar([
    (14, 0, 8, 20, 24, 30, 1),              # pneu dianteiro (grande)
    (20, 8, 14, 21, 16, 24, 2),
    (10, 0, -40, 14, 14, -26, 1),           # pneu traseiro
    (24, 9, 52, 27, 22, 55, 4),             # lateral da plataforma
]) + [
    (-27, 4, 42, 27, 8, 55, 4),             # barra de corte
    (-27, 8, 40, 27, 22, 44, 4),            # fundo da plataforma
    (-27, 18, 46, 27, 26, 54, 0),           # molinete
    (-12, 8, 28, 12, 24, 40, 0),            # esteira de alimentacao
    (-14, 10, -30, 14, 28, 30, 0),          # corpo
    (-13, 28, -26, 13, 38, 4, 0),           # tanque de graos
    (-10, 28, 6, 10, 42, 24, 0),            # cabine
    (-10.4, 30, 8, 10.4, 40, 24, 3),        # vidros
    (-11, 42, 5, 11, 43.6, 25, 4),          # teto
    (-12, 18, -42, 12, 30, -28, 0),         # motor
    (-2, 43.6, 22, 2, 46, 24, 5),           # giroflex/farol
    (11, 30, -26, 14, 33, -6, 2),           # tubo de descarga dos graos
    (5, 30, -44, 7, 44, -42, 1),            # escape
]
COLHEITADEIRA_VARIANTES = [
    ("#3C9441", "#1E1E20", "#AEB2B8", "#8FCBE8", "#F0C828", "#FFF2A0"),
    ("#C63A2C", "#1E1E20", "#AEB2B8", "#8FCBE8", "#E8E8E8", "#FFF2A0"),
    ("#E0B020", "#1E1E20", "#AEB2B8", "#8FCBE8", "#3C9441", "#FFF2A0"),
]

# ---------------------------------------------------------------- boi
# cores: 0 corpo, 1 chifre, 2 escuro (casco/rabo), 3 focinho, 4 olho, 5 mancha
BOI = espelhar([
    (2.6, 0, -13, 5.4, 10, -10.2, 0),
    (2.6, 0, 8, 5.4, 10, 10.8, 0),
    (2.6, 0, -13, 5.4, 1, -10.2, 2),
    (2.6, 0, 8, 5.4, 1, 10.8, 2),
    (3.6, 24, 13, 4.8, 28, 14.2, 1),        # chifre (base)
    (4.8, 27, 13, 6.6, 28.6, 14.2, 1),      # chifre (ponta para fora)
    (4, 21.5, 12, 6.6, 23, 14.4, 0),        # orelha
    (2.2, 21, 21, 3, 22.2, 21.4, 4),        # olho
    (6.4, 13, -8, 6.8, 19, -2, 5),          # mancha
]) + [
    (-6.5, 10, -14, 6.5, 24, 12, 0),        # corpo
    (-4, 24, 2, 4, 27, 10, 0),              # cupim
    (-4.4, 16, 12, 4.4, 25, 21, 0),         # cabeca
    (-3.2, 16, 21, 3.2, 21, 24, 3),         # focinho
    (-0.5, 10, -16, 0.5, 22, -14, 0),       # rabo
    (-0.9, 7, -16.2, 0.9, 12, -14, 2),
]
BOI_VARIANTES = [
    ("#7E5232", "#EBE1C8", "#28201C", "#DEA096", "#101010", "#7E5232"),
    ("#2E2C30", "#EBE1C8", "#18161A", "#DEA096", "#F0F0F0", "#2E2C30"),
    ("#EEEAE2", "#EBE1C8", "#28201C", "#DEA096", "#101010", "#38343A"),
]

# ---------------------------------------------------------------- cavalo
# cores: 0 corpo, 1 focinho, 2 crina/rabo, 3 casco, 4 olho, 5 estrela
CAVALO = espelhar([
    (2.2, 0, -13, 4.8, 17, -10.4, 0),
    (2.2, 0, 6, 4.8, 17, 8.6, 0),
    (2.2, 0, -13, 4.8, 2, -10.4, 3),
    (2.2, 0, 6, 4.8, 2, 8.6, 3),
    (1, 38.5, 11, 2, 41, 12.2, 0),          # orelha
    (2.4, 35.5, 17, 2.6, 36.7, 18, 4),      # olho
]) + [
    (-5, 17, -14, 5, 28, 10, 0),            # corpo
    (-2.5, 26, 7, 2.5, 37, 11.5, 0),        # pescoco
    (-2.4, 31.5, 10, 2.4, 38.5, 21, 0),     # cabeca
    (-2, 31.5, 21, 2, 35.5, 24, 1),         # focinho
    (-0.7, 35, 6.5, 0.7, 39.5, 11, 2),      # crina
    (-0.6, 36, 17, 0.6, 38.4, 21, 5),       # estrela
    (-0.9, 10, -18.5, 0.9, 26, -14, 2),     # rabo
]
CAVALO_VARIANTES = [
    ("#8C5A32", "#BE966E", "#281C16", "#1E1A1A", "#101010", "#F0ECE4"),
    ("#EBEBE6", "#D8C8BE", "#C8C8C8", "#4A4646", "#101010", "#EBEBE6"),
    ("#2A282C", "#46403E", "#141214", "#101010", "#F0F0F0", "#E8E4DC"),
    ("#DEB46E", "#EBCB9A", "#F6ECD6", "#5A4A3A", "#101010", "#F6ECD6"),
]

# ---------------------------------------------------------------- cobra
# cores: 0 corpo, 1 padrao (dorso), 2 olho, 3 lingua
_OFS = [0, 2, 3, 2, 0, -2, -3, -2]
COBRA = []
for _i, _o in enumerate(_OFS):
    _z = -15 + _i * 3.5
    COBRA.append((-1.8 + _o, 0, _z, 1.8 + _o, 4.0, _z + 3.9, 0))
    if _i % 2 == 0:
        COBRA.append((-1.3 + _o, 4.0, _z + 0.4, 1.3 + _o, 4.6, _z + 3.2, 1))
COBRA += [
    (-2.4 + _OFS[-1], 0, 13, 2.4 + _OFS[-1], 5, 17.5, 0),     # cabeca
    (-2.0 + _OFS[-1], 3.4, 16.4, -1.0 + _OFS[-1], 4.4, 17.6, 2),
    (1.0 + _OFS[-1], 3.4, 16.4, 2.0 + _OFS[-1], 4.4, 17.6, 2),
    (-0.3 + _OFS[-1], 0.8, 17.5, 0.3 + _OFS[-1], 1.4, 20.4, 3),  # lingua
]
COBRA_VARIANTES = [
    ("#4E9A3A", "#E2CC4A", "#101010", "#D83A3A"),
    ("#7E5632", "#D2B07A", "#101010", "#D83A3A"),
    ("#C42A2A", "#1E1C1C", "#F0E040", "#E86060"),
]

# ---------------------------------------------------------------- javali
# cores: 0 corpo, 1 focinho, 2 presa, 3 crina/escuro, 4 olho
JAVALI = espelhar([
    (1.8, 0, -8, 4, 6, -5.6, 3),
    (1.8, 0, 4.6, 4, 6, 7, 3),
    (1.6, 8, 17, 2.4, 11.5, 18.2, 2),       # presa
    (2, 14, 8, 3.6, 17, 9.6, 0),            # orelha
    (2.2, 10.6, 15, 3, 11.6, 15.3, 4),      # olho
]) + [
    (-5, 6, -9, 5, 15, 8, 0),               # corpo
    (-4.5, 15, 2, 4.5, 18, 8, 0),           # ombros
    (-3.4, 7, 8, 3.4, 14.5, 16, 0),         # cabeca
    (-2.1, 7.5, 16, 2.1, 11.6, 20.6, 1),    # focinho
    (-0.8, 18, 0, 0.8, 19.6, 8, 3),         # crina
    (-0.5, 10, -11, 0.5, 14, -9, 3),        # rabo
]
JAVALI_VARIANTES = [
    ("#4A3A2E", "#7A6252", "#F4F0E6", "#241C16", "#101010"),
    ("#5E4C3C", "#8A7260", "#F4F0E6", "#2E241C", "#101010"),
]

# ---------------------------------------------------------------- ovelha
# cores: 0 la, 1 rosto, 2 patas, 3 orelha
OVELHA = espelhar([
    (1.6, 0, -6.6, 3.4, 8, -4.8, 2),
    (1.6, 0, 3.2, 3.4, 8, 5, 2),
    (3.2, 12.6, 6.2, 4.8, 14, 7.8, 3),
]) + [
    (-5.5, 8, -8, 5.5, 17, 6, 0),           # la
    (-4.8, 17, -6.6, 4.8, 18.6, 4.6, 0),
    (-2.4, 10, 6, 2.4, 17.4, 12, 1),        # rosto
    (-3, 16.6, 5.4, 3, 19, 10, 0),          # topete de la
    (-0.8, 10, -9.8, 0.8, 13, -8, 0),       # rabo
]
OVELHA_VARIANTES = [
    ("#F2EFE6", "#3A3234", "#3A3234", "#E4A0A8"),
    ("#D8D2C4", "#8A7A6A", "#5A4C42", "#E4A0A8"),
]

# ---------------------------------------------------------------- galinha
# cores: 0 corpo, 1 crista/barbela (vermelho), 2 bico/patas (amarelo), 3 asa
GALINHA = espelhar([
    (0.9, 0, -0.8, 1.6, 5, 0.6, 2),
    (2.5, 6, -2.4, 3, 9.6, 2.4, 3),         # asa
]) + [
    (-2.5, 5, -3.6, 2.5, 11, 3.6, 0),       # corpo
    (-1.2, 10, 2.6, 1.2, 15, 5.4, 0),       # cabeca
    (-0.4, 15, 3, 0.4, 16.6, 5, 1),         # crista
    (-0.4, 8.6, 4.6, 0.4, 10, 5.4, 1),      # barbela
    (-0.5, 11.2, 5.4, 0.5, 12.6, 7.4, 2),   # bico
    (-0.9, 9, -6.4, 0.9, 15, -3.4, 0),      # cauda
]
GALINHA_VARIANTES = [
    ("#F4F0E8", "#D02828", "#EFC030", "#DCD6C8"),
    ("#A8683A", "#D02828", "#EFC030", "#7E4A28"),
]

PECAS = [
    ("trator", TRATOR, 6, TRATOR_VARIANTES),
    ("colheitadeira", COLHEITADEIRA, 6, COLHEITADEIRA_VARIANTES),
    ("boi", BOI, 6, BOI_VARIANTES),
    ("cavalo", CAVALO, 6, CAVALO_VARIANTES),
    ("cobra", COBRA, 4, COBRA_VARIANTES),
    ("javali", JAVALI, 5, JAVALI_VARIANTES),
    ("ovelha", OVELHA, 4, OVELHA_VARIANTES),
    ("galinha", GALINHA, 4, GALINHA_VARIANTES),
]


def main():
    for nome, caixas, ncores, variantes in PECAS:
        obj(f"rr_{nome}", caixas, ncores)
        for i, cores in enumerate(variantes, 1):
            assert len(cores) == ncores, (nome, len(cores), ncores)
            paleta(f"rr_paleta_{nome}_{i}", [hexa(c) for c in cores])
    print("ok: modelos da fazenda gerados:", ", ".join(p[0] for p in PECAS))


if __name__ == "__main__":
    main()
