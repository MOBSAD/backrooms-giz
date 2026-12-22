#!/usr/bin/env bash
# Uso: ./release.sh 0.6.1 "Ajusta iluminação"
set -euo pipefail

versao="${1:?informe a versão}"
notas="${2:?informe as notas}"

# Não lança com alterações sem commit
if [ -n "$(git status --porcelain)" ]; then
	echo "Faça o commit antes." >&2
	exit 1
fi

# A versão do jogo tem que ser a mesma da release
if ! grep -qF "config/version=\"$versao\"" project.godot; then
	echo "Atualize a versão no project.godot para $versao." >&2
	exit 1
fi

# Versão do Android
if ! grep -qF "version/name=\"$versao\"" export_presets.cfg; then
	echo "Atualize version/name no export_presets.cfg para $versao." >&2
	exit 1
fi
codigo() { grep -m1 '^version/code=' | cut -d= -f2; }
git fetch --tags --quiet
anterior="$(git tag --sort=-v:refname | head -n1)"
if [ -n "$anterior" ]; then
	if [ "$(codigo < export_presets.cfg)" -le "$(git show "$anterior:export_presets.cfg" | codigo)" ]; then
		echo "Aumente version/code (precisa ser maior que o da $anterior)." >&2
		exit 1
	fi
fi

# Apaga os antigos para nunca publicar um build velho
mkdir -p build
rm -f build/jogo.x86_64 build/jogo.exe build/jogo.apk build/*.zip

godot --headless --export-release "Linux" build/jogo.x86_64
godot --headless --export-release "Windows Desktop" build/jogo.exe
godot --headless --export-release "Android" build/jogo.apk

for arquivo in build/jogo.x86_64 build/jogo.exe build/jogo.apk; do
	if [ ! -s "$arquivo" ]; then
		echo "Falhou a exportação: $arquivo" >&2
		exit 1
	fi
done

git push

cd build
zip jogo-linux.zip jogo.x86_64
zip jogo-windows.zip jogo.exe
gh release create "v$versao" jogo-linux.zip jogo-windows.zip jogo.apk \
	--title "v$versao" --notes "$notas"
