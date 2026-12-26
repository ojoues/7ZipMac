#!/bin/zsh
# Installs /Applications/7-Zip.app (built by build.sh) + Finder context-menu support:
#   1) FinderSync extension embedded in the app  -> top-level "7-Zip" submenu (right-click)
#   2) Quick Actions in ~/Library/Services      -> right-click > Quick Actions > 7-Zip: ...
set -e
cd "$(dirname "$0")"
APP="/Applications/7-Zip.app"
[ -d "$APP" ] || { echo "App nao encontrado em $APP - rode ./build.sh primeiro"; exit 1; }

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

echo "== Quick Actions (~/Library/Services)"
python3 make_workflows.py "$HOME/Library/Services"

echo "== Registrando app e extensao FinderSync"
"$LSREGISTER" -f "$APP" 2>/dev/null || true
for w in "$HOME"/Library/Services/7-Zip*.workflow; do
  [ -e "$w" ] && "$LSREGISTER" -f "$w" 2>/dev/null || true
done
pluginkit -a "$APP/Contents/PlugIns/7ZipFinder.appex" 2>/dev/null || true
# enable the Finder extension for this user (best effort; also in Settings > General >
# Login Items & Extensions > Extensions > Finder)
pluginkit -e use -p com.apple.FinderSync -i com.local.7zipmac.finder 2>/dev/null || true

echo "== Removendo copia antiga da Area de Trabalho"
rm -rf "$HOME/Desktop/7-Zip.app"

echo "== Reiniciando Finder para carregar o menu"
killall Finder 2>/dev/null || true

echo
echo "Instalado:"
echo "  App:            $APP"
echo "  FinderSync:     $(pluginkit -m -p com.apple.FinderSync 2>/dev/null | grep -c 7zipmac || true) registro(s)"
echo "  Quick Actions:  $(ls -d "$HOME"/Library/Services/7-Zip*.workflow 2>/dev/null | wc -l | tr -d ' ') workflow(s) em ~/Library/Services"
echo
echo "Teste: clique com o botao direito num arquivo no Finder -> menu '7-Zip'"
echo "Se o submenu nao aparecer, habilite em Ajustes do Sistema > Geral >"
echo "Itens de Login e Extensoes > Extensoes > Finder > 7ZipFinder."
