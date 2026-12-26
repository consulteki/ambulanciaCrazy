# Rampa Rush - Ambulancia Crazy

Jogo para o [Luanti](https://www.luanti.org/) (5.x): voce dirige uma **ambulancia** numa pista
de corrida em missao de resgate. Em cada fase pegue a **equipe medica**, depois o **paciente**
e leve ate o **destino** (hospital; na ultima fase, a aldeia do paje), desviando de obstaculos,
saltando rampas e driblando o transito.

## As 5 fases
1. **Cidade** - ruas mais vazias.
2. **Zona litoranea** - beira-mar, barracas na pista.
3. **Centro comercial** - transito intenso: carros na contramao, faixas de pedestres e animais
   (cachorro, gato, porco) atravessando.
4. **Periferia** - estrada de chao com lama, pedras e barris.
5. **Fazenda** - fardos e caixotes, tratores e colheitadeiras na contramao, e bois, cavalos,
   cobras, javalis, ovelhas e galinhas atravessando. A fase termina na **aldeia indigena**,
   com a oca do paje.

O jogo **nao acaba**: depois da fase 5 ele volta para a fase 1, mais dificil a cada rodada, ate
voce perder as 3 vidas. No fim aparece o **ranking Top 10** (quem foi mais longe / mais pontos).

## Como jogar
- Setas ou WASD: acelerar e desviar. Pule (barra de espaco) nas rampas para saltar fossos.
- **Sirene**: liga sozinha quando voce pega a primeira equipe medica da partida. Depois, a tecla
  *Aux1* (padrao do Luanti: `E`; ajuste em Configuracoes > Controles) liga/desliga. Sirene ligada =
  pontos x1,5.
- Bater em obstaculo, carro, pedestre ou animal custa uma vida; cair em fosso tambem.
- Comandos: `/sirene`, `/musica`, `/ranking`, `/reiniciar`, `/fim`, `/piloto` (piloto automatico).

## Instalar
Copie esta pasta para `~/.minetest/games/rampa_rush` (Linux; em outros sistemas, a pasta `games`
do Luanti). Crie um mundo escolhendo o jogo **Rampa Rush** (mapgen `singlenode`).
Na primeira vez o jogo pergunta o nome do motorista.

## Launcher opcional (Linux) - pasta `tools/`
`tools/jogar.sh` abre uma janela onde o jogador digita o nome e tira uma **foto com a webcam**,
que vira um **desenho** exibido no canto direito da tela. A foto original nunca e gravada;
so o desenho 200x200. Precisa de Python 3, Tk, Pillow e ffmpeg. Sem o launcher o jogo funciona
normalmente, com um avatar padrao.

## Desenvolvimento
- `mods/rr_game/pista.lua`: logica pura (fases, geracao, fisica arcade, piloto automatico).
- `mods/rr_game/selftest.lua`: com `rr_selftest = true` num servidor de teste, o piloto
  automatico percorre as rodadas e confere mapa, ranking e trocas de rodada:
  `luanti --server --world /tmp/w --gameid rampa_rush --config teste.conf` (com `rr_selftest = true`).
- `tools/modelos_*.py` e `tools/texturas_*.py` geram os modelos .obj e as texturas (sem Blender).
- Aumente `P.VERSION` em `pista.lua` quando mudar o cenario fixo.

## Licenca
Codigo: MIT. Midia (texturas, modelos, sons): CC BY-SA 4.0. Veja `LICENSE`.
