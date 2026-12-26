# Gera as texturas do quadro do motorista: avatar padrao, placa do nome e (copia) rr_motorista.png.
import os
from PIL import Image, ImageDraw

TEX = os.path.expanduser("~/.minetest/games/rampa_rush/mods/rr_game/textures")

def moldura(img, tam=200):
    """foto 180x180 com borda branca (6px) e vermelha (4px) -> 200x200"""
    img = img.convert("RGB").resize((tam - 20, tam - 20), Image.LANCZOS)
    quadro = Image.new("RGB", (tam, tam), (190, 30, 40))
    quadro.paste(Image.new("RGB", (tam - 8, tam - 8), (255, 255, 255)), (4, 4))
    quadro.paste(img, (10, 10))
    return quadro

def avatar():
    S = 400
    im = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(im)
    for y in range(S):                                  # fundo azul degrade
        t = y / S
        d.line([(0, y), (S, y)], fill=(int(120 + 60 * t), int(190 + 30 * t), 245))
    d.ellipse([60, 270, 340, 560], fill=(250, 250, 250), outline=(40, 30, 40), width=8)   # uniforme
    d.rectangle([185, 330, 215, 420], fill=(200, 30, 40))                                  # cruz
    d.rectangle([155, 360, 245, 390], fill=(200, 30, 40))
    d.rectangle([170, 235, 230, 290], fill=(235, 190, 150), outline=(40, 30, 40), width=6) # pescoco
    d.ellipse([110, 90, 290, 270], fill=(244, 200, 160), outline=(40, 30, 40), width=8)    # rosto
    d.pieslice([100, 60, 300, 230], 180, 360, fill=(250, 250, 250), outline=(40, 30, 40), width=8)  # bone
    d.rectangle([100, 140, 300, 160], fill=(200, 30, 40))
    d.ellipse([160, 175, 180, 200], fill=(40, 30, 40))                                     # olhos
    d.ellipse([220, 175, 240, 200], fill=(40, 30, 40))
    d.arc([160, 200, 240, 250], 20, 160, fill=(120, 40, 40), width=7)                      # sorriso
    d.rectangle([185, 76, 215, 128], fill=(200, 30, 40))                                   # cruz do bone
    d.rectangle([174, 90, 226, 114], fill=(200, 30, 40))
    return im

if __name__ == "__main__":
    pad = moldura(avatar())
    pad.save(f"{TEX}/rr_motorista_padrao.png")
    if not os.path.exists(f"{TEX}/rr_motorista.png"):
        pad.save(f"{TEX}/rr_motorista.png")
    Image.new("RGBA", (1, 1), (0, 0, 0, 150)).save(f"{TEX}/rr_placa.png")
    print("ok")
