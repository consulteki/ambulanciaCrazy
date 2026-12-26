#!/bin/bash
# Rampa Rush: abre a tela de nome e foto e depois o jogo.
cd "$(dirname "$(readlink -f "$0")")" || exit 1
exec python3 motorista.py "$@"
