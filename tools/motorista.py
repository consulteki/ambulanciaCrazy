#!/usr/bin/env python3
"""Rampa Rush - tela de abertura: nome do motorista, foto (vira desenho) e inicio do jogo.

O Luanti nao tem acesso a camera, entao esta janela tira a foto, transforma em desenho
e entrega para o jogo (textura rr_motorista.png + arquivo jogador.txt na pasta do mundo).
Quando a partida termina ("Novo motorista" na tela de ranking), a janela volta sozinha.

A foto original nunca e gravada: so o desenho (200x200) fica no jogo.

Opcoes (para testes):
  --teste FOTO NOME    so prepara o jogo com essa foto e nome (sem janela, sem abrir o Luanti)
  --foto FOTO          abre a janela ja com essa foto
  --sem-camera         nao liga a camera
  --nao-iniciar        o botao Jogar so prepara os arquivos
  --luanti-config ARQ  abre o Luanti com esse arquivo de configuracao
  --auto NOME          preenche o nome e aperta Jogar sozinho; fecha ao voltar (teste do ciclo completo)
"""
import glob
import io
import os
import re
import shutil
import subprocess
import sys
import threading
import time

import tkinter as tk
from tkinter import filedialog, messagebox

from PIL import Image, ImageDraw, ImageEnhance, ImageOps, ImageTk

import desenho

HOME = os.path.expanduser("~")
GAME = f"{HOME}/.minetest/games/rampa_rush"
WORLD = f"{HOME}/.minetest/worlds/rampa_rush"
TEX = f"{GAME}/mods/rr_game/textures"
NOME_MAX = 14


def limpar_nome(n):
    n = re.sub(r"[\x00-\x1f|]", " ", n or "")
    n = re.sub(r"\s+", " ", n).strip()
    return n[:NOME_MAX].strip()


def preparar_mundo():
    """apaga o mapa salvo se ele for de uma versao antiga do cenario"""
    try:
        versao = re.search(r"P\.VERSION\s*=\s*(\d+)", open(f"{GAME}/mods/rr_game/pista.lua").read()).group(1)
    except Exception:
        return
    marca = f"{WORLD}/mundo.txt"
    atual = None
    if os.path.exists(marca):
        m = re.search(r"versao=(\d+)", open(marca).read())
        atual = m.group(1) if m else None
    if atual != versao:
        for f in glob.glob(f"{WORLD}/map.sqlite*") + [marca]:
            try:
                os.remove(f)
            except FileNotFoundError:
                pass


def salvar_motorista(nome, quadro, launcher=True):
    """quadro: PIL 200x200 ou None (usa o avatar padrao)"""
    if quadro is not None:
        quadro.convert("RGB").save(f"{TEX}/rr_motorista.png")
    os.makedirs(WORLD, exist_ok=True)
    with open(f"{WORLD}/jogador.txt", "w") as f:
        f.write(f"nome={limpar_nome(nome)}\nfoto={1 if quadro is not None else 0}\nlauncher={1 if launcher else 0}\n")
    try:
        os.remove(f"{WORLD}/fim.txt")
    except FileNotFoundError:
        pass


class Camera:
    """le a webcam pelo ffmpeg (sem depender de OpenCV) e guarda o ultimo quadro"""

    def __init__(self):
        self.proc = None
        self.frame = None
        self.erro = None
        self.lock = threading.Lock()

    @staticmethod
    def dispositivos():
        devs = []
        for d in sorted(glob.glob("/dev/video*")):
            idx = f"/sys/class/video4linux/{os.path.basename(d)}/index"
            try:
                if open(idx).read().strip() != "0":
                    continue
            except OSError:
                pass
            devs.append(d)
        return devs

    def iniciar(self, dev):
        self.parar()
        self.frame, self.erro = None, None
        if not shutil.which("ffmpeg"):
            self.erro = "ffmpeg nao encontrado"
            return
        proc = subprocess.Popen(
            ["ffmpeg", "-loglevel", "error", "-f", "v4l2", "-framerate", "15", "-i", dev,
             "-an", "-f", "image2pipe", "-vcodec", "mjpeg", "-q:v", "5", "-"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        self.proc = proc
        threading.Thread(target=self._ler, args=(proc,), daemon=True).start()

    def _ler(self, proc):
        buf = b""
        while True:
            chunk = proc.stdout.read(65536)
            if not chunk:
                break
            buf += chunk
            while True:
                a = buf.find(b"\xff\xd8")
                if a < 0:
                    buf = b""
                    break
                b = buf.find(b"\xff\xd9", a + 2)
                if b < 0:
                    buf = buf[a:]
                    break
                jpg, buf = buf[a:b + 2], buf[b + 2:]
                try:
                    img = Image.open(io.BytesIO(jpg))
                    img.load()
                except Exception:
                    continue
                with self.lock:
                    self.frame = img
        if proc is self.proc:
            err = proc.stderr.read().decode(errors="ignore").strip()
            self.erro = (err.splitlines()[-1] if err else "a camera parou de enviar imagens")

    def ultimo(self):
        with self.lock:
            return self.frame

    def parar(self):
        p, self.proc = self.proc, None
        if p and p.poll() is None:
            p.terminate()
            try:
                p.wait(2)
            except subprocess.TimeoutExpired:
                p.kill()


def encaixar(img, w, h):
    """reduz a imagem para caber em w x h sem distorcer (faixas pretas nas sobras)"""
    f = min(w / img.width, h / img.height)
    img = img.resize((max(1, int(img.width * f)), max(1, int(img.height * f))), Image.BILINEAR)
    fundo = Image.new("RGB", (w, h), (0, 0, 0))
    fundo.paste(img, ((w - img.width) // 2, (h - img.height) // 2))
    return fundo


FUNDO, TEXTO, VERMELHO, AMARELO = "#0B1220", "#E8ECF4", "#E03C46", "#FFD24A"


class App:
    def __init__(self, args):
        self.args = args
        self.cam = Camera()
        self.devs = [] if "--sem-camera" in args else Camera.dispositivos()
        self.dev_i = 0
        self.quadro = None          # desenho pronto (PIL 200x200)
        self.congelado = None       # foto tirada (PIL), enquanto o desenho e mostrado
        self.contagem = 0
        self.proc = None
        self.tk_prev = self.tk_quadro = None

        self.root = tk.Tk()
        self.root.title("Rampa Rush - Equipe de Resgate")
        self.root.configure(bg=FUNDO)
        self.root.resizable(False, False)
        self.root.protocol("WM_DELETE_WINDOW", self.fechar)
        self.montar()

        if "--foto" in args:
            self.usar_arquivo(args[args.index("--foto") + 1])
        elif self.devs:
            self.cam.iniciar(self.devs[self.dev_i])
        self.atualizar_previa()
        if "--auto" in args:
            self.nome.set(args[args.index("--auto") + 1])
            self.root.after(1500, self.jogar)

    # ---------- interface ----------
    def montar(self):
        r = self.root
        tk.Label(r, text="RAMPA RUSH", font=("Helvetica", 30, "bold"), fg=VERMELHO, bg=FUNDO).grid(
            row=0, column=0, columnspan=2, pady=(14, 0))
        tk.Label(r, text="Equipe de Resgate  -  quem chegar mais longe entra no Top 10", font=("Helvetica", 12),
                 fg=TEXTO, bg=FUNDO).grid(row=1, column=0, columnspan=2, pady=(0, 10))

        self.f_setup = tk.Frame(r, bg=FUNDO)
        self.f_setup.grid(row=2, column=0, columnspan=2, padx=18)
        esq = tk.Frame(self.f_setup, bg=FUNDO)
        esq.grid(row=0, column=0, padx=(0, 18))
        self.canvas_prev = tk.Canvas(esq, width=400, height=300, bg="#000", highlightthickness=2,
                                     highlightbackground=AMARELO)
        self.canvas_prev.pack()
        self.lbl_cam = tk.Label(esq, text="", fg=AMARELO, bg=FUNDO, font=("Helvetica", 11))
        self.lbl_cam.pack(pady=(6, 0))

        dir_ = tk.Frame(self.f_setup, bg=FUNDO)
        dir_.grid(row=0, column=1)
        tk.Label(dir_, text="Seu desenho", fg=TEXTO, bg=FUNDO, font=("Helvetica", 12, "bold")).pack()
        self.canvas_q = tk.Canvas(dir_, width=200, height=200, bg="#1B2438", highlightthickness=0)
        self.canvas_q.pack()
        self.lbl_nome_prev = tk.Label(dir_, text="Motorista:", fg=TEXTO, bg=FUNDO, font=("Helvetica", 12))
        self.lbl_nome_prev.pack(pady=(6, 0))

        tk.Label(self.f_setup, text="Seu nome:", fg=TEXTO, bg=FUNDO, font=("Helvetica", 13, "bold")).grid(
            row=1, column=0, sticky="w", pady=(14, 2))
        self.nome = tk.StringVar()
        self.nome.trace_add("write", self.nome_mudou)
        self.entry = tk.Entry(self.f_setup, textvariable=self.nome, font=("Helvetica", 16), width=22)
        self.entry.grid(row=2, column=0, sticky="w")
        self.entry.bind("<Return>", lambda e: self.jogar())

        botoes = tk.Frame(self.f_setup, bg=FUNDO)
        botoes.grid(row=3, column=0, columnspan=2, pady=14, sticky="w")
        self.b_foto = tk.Button(botoes, text="Tirar foto", font=("Helvetica", 13, "bold"), command=self.tirar_ou_refazer)
        self.b_foto.pack(side="left", padx=(0, 8))
        tk.Button(botoes, text="Escolher arquivo...", font=("Helvetica", 12), command=self.escolher_arquivo).pack(
            side="left", padx=(0, 8))
        self.b_cam = tk.Button(botoes, text="Trocar camera", font=("Helvetica", 12), command=self.trocar_camera)
        if len(self.devs) > 1:
            self.b_cam.pack(side="left", padx=(0, 8))
        self.b_jogar = tk.Button(botoes, text="JOGAR!", font=("Helvetica", 15, "bold"), bg="#2BA84A", fg="white",
                                 activebackground="#38C85C", padx=24, command=self.jogar)
        self.b_jogar.pack(side="left", padx=(24, 0))

        self.f_jogo = tk.Frame(r, bg=FUNDO)
        self.lbl_jogo = tk.Label(self.f_jogo, text="", fg=TEXTO, bg=FUNDO, font=("Helvetica", 15), justify="center")
        self.lbl_jogo.pack(pady=(30, 12))
        tk.Button(self.f_jogo, text="Parar o jogo", font=("Helvetica", 12), command=self.parar_jogo).pack(pady=(0, 30))
        self.mostrar_quadro_padrao()

    def nome_mudou(self, *_):
        n = self.nome.get()
        if len(n) > NOME_MAX:
            self.nome.set(n[:NOME_MAX])
            return
        self.lbl_nome_prev.config(text="Motorista: " + limpar_nome(n))

    # ---------- foto ----------
    def mostrar_quadro_padrao(self):
        try:
            img = Image.open(f"{TEX}/rr_motorista_padrao.png")
        except Exception:
            img = Image.new("RGB", (200, 200), "#1B2438")
        self.tk_quadro = ImageTk.PhotoImage(img)
        self.canvas_q.create_image(100, 100, image=self.tk_quadro)

    def mostrar_quadro(self):
        self.tk_quadro = ImageTk.PhotoImage(self.quadro)
        self.canvas_q.create_image(100, 100, image=self.tk_quadro)

    def atualizar_previa(self):
        if self.proc is None:
            img = self.congelado
            ao_vivo = img is None
            if ao_vivo:
                img = self.cam.ultimo()
                if img is not None:
                    img = ImageOps.mirror(img.convert("RGB"))
            if img is not None:
                box = desenho.caixa(*img.size)
                if ao_vivo or self.congelado is not None:
                    esc = ImageEnhance.Brightness(img).enhance(0.45)
                    esc.paste(img.crop(box), box[:2])
                    ImageDraw.Draw(esc).rectangle(box, outline=(255, 210, 74), width=3)
                    img = esc
                self.tk_prev = ImageTk.PhotoImage(encaixar(img, 400, 300))
                self.canvas_prev.create_image(200, 150, image=self.tk_prev)
            if self.contagem:
                self.canvas_prev.delete("cont")
                self.canvas_prev.create_text(200, 150, text=str(self.contagem), fill="white",
                                             font=("Helvetica", 96, "bold"), tags="cont")
            else:
                self.canvas_prev.delete("cont")
            if not self.devs and self.congelado is None:
                msg = "Sem camera: use 'Escolher arquivo...' ou jogue sem foto"
            elif self.cam.erro and self.congelado is None:
                msg = "Camera indisponivel (" + self.cam.erro[:60] + ")"
            elif self.congelado is not None:
                msg = "Gostou? Clique em 'Refazer foto' ou em JOGAR!"
            elif self.cam.ultimo() is None:
                msg = "Ligando a camera..."
            else:
                msg = "Enquadre o rosto no quadro amarelo"
            self.lbl_cam.config(text=msg)
        self.root.after(66, self.atualizar_previa)

    def tirar_ou_refazer(self):
        if self.congelado is not None:
            self.congelado, self.quadro = None, None
            self.mostrar_quadro_padrao()
            self.b_foto.config(text="Tirar foto")
            return
        if self.cam.ultimo() is None:
            messagebox.showinfo("Camera", "A camera ainda nao enviou imagem. Use 'Escolher arquivo...' "
                                "ou jogue sem foto.")
            return
        self.contagem = 3
        self.root.after(1000, self.contar)

    def contar(self):
        self.contagem -= 1
        if self.contagem > 0:
            self.root.after(1000, self.contar)
            return
        img = self.cam.ultimo()
        if img is None:
            return
        self.congelado = ImageOps.mirror(img.convert("RGB"))
        self.processar(self.congelado)
        self.b_foto.config(text="Refazer foto")

    def processar(self, img):
        self.lbl_cam.config(text="Desenhando...")
        self.root.update_idletasks()
        self.quadro = desenho.foto_para_quadro(img)
        self.mostrar_quadro()

    def escolher_arquivo(self):
        f = filedialog.askopenfilename(title="Escolha uma foto",
                                       filetypes=[("Imagens", "*.jpg *.jpeg *.png *.webp *.bmp"), ("Todos", "*.*")])
        if f:
            self.usar_arquivo(f)

    def usar_arquivo(self, f):
        try:
            img = Image.open(f).convert("RGB")
        except Exception as e:
            messagebox.showerror("Foto", f"Nao consegui abrir a imagem:\n{e}")
            return
        self.congelado = img
        self.processar(img)
        self.b_foto.config(text="Refazer foto")

    def trocar_camera(self):
        self.dev_i = (self.dev_i + 1) % len(self.devs)
        self.cam.iniciar(self.devs[self.dev_i])

    # ---------- jogo ----------
    def jogar(self):
        nome = limpar_nome(self.nome.get())
        if not nome:
            messagebox.showinfo("Nome", "Digite o seu nome, motorista!")
            self.entry.focus_set()
            return
        if self.quadro is None and not messagebox.askyesno("Sem foto", "Jogar sem foto (avatar padrao)?"):
            return
        preparar_mundo()
        salvar_motorista(nome, self.quadro)
        if "--nao-iniciar" in self.args:
            self.lbl_cam.config(text="Pronto! (modo teste: o Luanti nao foi aberto)")
            return
        exe = shutil.which("luanti") or shutil.which("minetest")
        extra = []
        if "--luanti-config" in self.args:
            extra = ["--config", self.args[self.args.index("--luanti-config") + 1]]
        if not exe:
            messagebox.showerror("Luanti", "Nao encontrei o programa 'luanti'.")
            return
        env = {k: v for k, v in os.environ.items()
               if k not in ("LD_LIBRARY_PATH", "LD_PRELOAD", "PYTHONPATH", "PYTHONHOME")}
        self.cam.parar()
        self.proc = subprocess.Popen([exe, "--go", "--worldname", "Rampa Rush", "--gameid", "rampa_rush"] + extra,
                                     env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.f_setup.grid_remove()
        self.f_jogo.grid(row=2, column=0, columnspan=2, padx=40)
        self.lbl_jogo.config(text=f"Motorista {nome} na pista!\n\nQuando a partida acabar, escolha\n"
                                  "'Novo motorista' no ranking para voltar aqui.")
        self.vigiar()

    def vigiar(self):
        if self.proc is None:
            return
        fim = f"{WORLD}/fim.txt"
        if self.proc.poll() is not None:
            return self.voltar()
        if os.path.exists(fim):
            time.sleep(0.8)          # deixa o jogo terminar de gravar o ranking
            self.matar_jogo()
            return self.voltar()
        self.root.after(500, self.vigiar)

    def matar_jogo(self):
        p, self.proc = self.proc, None
        if p and p.poll() is None:
            p.terminate()
            try:
                p.wait(6)
            except subprocess.TimeoutExpired:
                p.kill()

    def parar_jogo(self):
        self.matar_jogo()
        self.voltar()

    def voltar(self):
        self.proc = None
        for f in (f"{WORLD}/fim.txt", f"{WORLD}/jogador.txt"):
            try:
                os.remove(f)
            except FileNotFoundError:
                pass
        self.f_jogo.grid_remove()
        self.f_setup.grid()
        self.nome.set("")
        self.quadro = self.congelado = None
        self.b_foto.config(text="Tirar foto")
        self.mostrar_quadro_padrao()
        if self.devs:
            self.cam.iniciar(self.devs[self.dev_i])
        self.entry.focus_set()
        if "--auto" in self.args:
            print("VOLTOU para a tela de nome e foto", flush=True)
            self.root.after(500, self.fechar)

    def fechar(self):
        self.matar_jogo()
        self.cam.parar()
        self.root.destroy()

    def rodar(self):
        self.entry.focus_set()
        self.root.mainloop()


def main():
    args = sys.argv[1:]
    if "--teste" in args:
        i = args.index("--teste")
        foto, nome = args[i + 1], args[i + 2]
        preparar_mundo()
        quadro = desenho.foto_para_quadro(Image.open(foto))
        salvar_motorista(nome, quadro, launcher=False)
        print(f"ok: {nome} / {foto}")
        return
    App(args).rodar()


if __name__ == "__main__":
    main()
