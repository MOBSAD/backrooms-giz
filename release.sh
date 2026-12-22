#!/usr/bin/env bash
# Uso: ./release.sh 0.3.1 "Corrige marcas falsas"
set -euo pipefail

versao="${1:?informe a versão}"
notas="${2:?informe as notas}"

# Não lança com alterações sem commit
if [ -n "$(git status --porcelain)" ]; then
	echo "Faça o commit antes." >&2
	exit 1
fi
git push

cd build
rm -f ./*.zip
zip jogo-linux.zip jogo.x86_64
zip jogo-windows.zip jogo.exe
gh release create "v$versao" jogo-linux.zip jogo-windows.zip jogo.apk \
	--title "v$versao" --notes "$notas"
