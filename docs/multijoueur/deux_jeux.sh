#!/bin/sh
# Essai multijoueur seul : deux jeux Project Zomboid sur ce Mac, sans Steam (test_multijoueur.md, façon A).
#
#   sh deux_jeux.sh preparer [mod…]  crée ~/ZomboidA et ~/ZomboidB : copie des mods, réglages recopiés
#   sh deux_jeux.sh lancer           lance le jeu A (J1, hôte, -debug), puis le jeu B (J2) 30 secondes après
#   sh deux_jeux.sh lancer-b-debug   lance seulement le jeu B, en -debug (son compte doit être admin)
#   sh deux_jeux.sh debut            garde une copie du journal du serveur au premier lancement, montre le site
#   sh deux_jeux.sh journaux         copie tous les journaux dans ~/Desktop/journaux_essai
#
# Sans mod nommé, preparer prend les 5 mods Knox. Un mod est pris dans ~/Zomboid/Workshop/<mod>/Contents/mods/<mod>,
# sinon dans ~/Zomboid/mods/<mod>, et COPIÉ (pas de lien) dans les deux dossiers : relancez preparer après chaque
# changement d'un mod. Pas de lien symbolique : le serveur (dédié ou HÉBERGER) compare le chemin réel d'un mod et le
# chemin par lequel il le parcourt ; un lien les rend différents, il ne retrouve plus les animations du mod
# (AdvancedAnimator.buildChecksum : « couldn't find … ») et s'arrête au démarrage (vu le 05/12/2026 avec Knox Parachute
# et un autre mod). Votre dossier ~/Zomboid habituel n'est pas modifié.
set -eu

APP="${PZ_APP:-$HOME/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app}"
BASE="${ESSAI_DIR:-$HOME}"
A="$BASE/ZomboidA"
B="$BASE/ZomboidB"
SORTIE="$HOME/Desktop/journaux_essai"
KNOX="KnoxVisitor RetroRayGun PlasmaSaber RayGenerator KnoxParachute"

# Copie un fichier de réglages de ~/Zomboid s'il manque (un réglage déjà changé dans le jeu A ou B est gardé).
copier() {
    if [ -f "$HOME/Zomboid/$1" ] && [ ! -e "$2/$1" ]; then
        mkdir -p "$(dirname "$2/$1")"
        cp "$HOME/Zomboid/$1" "$2/$1"
        echo "   $1 recopié"
        return 0
    fi
    return 1
}

preparer() {
    [ $# -gt 0 ] || set -- $KNOX
    for m in "$@"; do
        src="$HOME/Zomboid/Workshop/$m/Contents/mods/$m"
        [ -f "$src/42/mod.info" ] || src="$HOME/Zomboid/mods/$m"
        [ -f "$src/42/mod.info" ] || { echo "❌ $m introuvable (ni dans Zomboid/Workshop, ni dans Zomboid/mods)"; exit 1; }
    done
    for d in "$A" "$B"; do
        echo "$d"
        mkdir -p "$d/mods"
        for m in "$@"; do
            src="$HOME/Zomboid/Workshop/$m/Contents/mods/$m"
            [ -f "$src/42/mod.info" ] || src="$HOME/Zomboid/mods/$m"
            [ -L "$d/mods/$m" ] && rm "$d/mods/$m"   # ancien lien d'une version précédente du script
            rsync -aL --delete --exclude .DS_Store "$src/" "$d/mods/$m/"
            echo "   mods/$m → $(grep -m1 '^modversion=' "$d/mods/$m/42/mod.info" | cut -d= -f2)"
        done
        # Langue, touches et options des mods comme dans votre jeu ; fenêtre de 1280 × 800 au lieu du plein écran.
        if copier options.ini "$d"; then
            sed -i '' -e 's/^fullScreen=.*/fullScreen=false/' -e 's/^borderless=.*/borderless=false/' \
                -e 's/^width=.*/width=1280/' -e 's/^height=.*/height=800/' "$d/options.ini"
        fi
        copier Lua/keysB42.ini "$d" || true
        copier Lua/ModOptions.ini "$d" || true
    done
    echo "Prêt. Ensuite : sh $0 lancer"
}

lancer() {
    [ -d "$APP" ] || { echo "❌ jeu introuvable : $APP (variable PZ_APP pour un autre chemin)"; exit 1; }
    [ -d "$A/mods" ] && [ -d "$B/mods" ] || { echo "❌ lancez d'abord : sh $0 preparer"; exit 1; }
    if [ "${1:-}" != "b-debug" ]; then
        echo "Jeu A (J1, l'hôte, -debug)…"
        open -n "$APP" --args -nosteam -cachedir="$A" -debug
        echo "Jeu B dans 30 secondes (les deux chargements en même temps demandent trop de mémoire)…"
        sleep 30
        echo "Jeu B (J2)…"
        open -n "$APP" --args -nosteam -cachedir="$B"
    else
        echo "Jeu B (J2, -debug : son compte doit déjà être admin)…"
        open -n "$APP" --args -nosteam -cachedir="$B" -debug
    fi
}

debut() {
    [ -f "$A/coop-console.txt" ] || { echo "❌ pas encore de $A/coop-console.txt : lancez la partie avec HÉBERGER"; exit 1; }
    mkdir -p "$SORTIE"
    cp "$A/coop-console.txt" "$SORTIE/coop-console_debut.txt"
    echo "Copie gardée : $SORTIE/coop-console_debut.txt"
    grep -E "chosen spot|site: plan" "$A/coop-console.txt" || echo "(pas encore de ligne du site : le monde n'est peut-être pas encore créé)"
}

journaux() {
    mkdir -p "$SORTIE"
    for paire in "$A/console.txt:joueur1_console.txt" "$A/coop-console.txt:serveur_coop-console.txt" \
                 "$B/console.txt:joueur2_console.txt" "$A/Server/servertest.ini:servertest.ini" \
                 "$A/Server/servertest_SandboxVars.lua:servertest_SandboxVars.lua"; do
        f="${paire%%:*}"; n="${paire##*:}"
        if [ -f "$f" ]; then cp "$f" "$SORTIE/$n"; echo "   $n"; else echo "   (absent : $f)"; fi
    done
    echo "Dans $SORTIE. servertest.ini peut contenir des mots de passe : regardez-le avant de le partager ailleurs."
}

case "${1:-}" in
    preparer) shift; preparer "$@" ;;
    lancer) lancer ;;
    lancer-b-debug) lancer b-debug ;;
    debut) debut ;;
    journaux) journaux ;;
    *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
