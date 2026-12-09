#!/usr/bin/env bash
# cumbres.sh — Administra la web del club desde la terminal, con WP-CLI. Se lanza en el contenedor «admin»:
#   ./bateria.sh cumbres informe | salidas | usuarios | exportar | copia | restaurar [carpeta] | actualizar
set -euo pipefail
WEB=/var/www/cumbres         # dónde está WordPress
DATOS=/trabajo               # dónde se guardan copias y exportaciones: FUERA de la carpeta de la web
wp() { command wp "$@"; }    # ✍️ 1.4 · que funcione desde cualquier carpeta (ahora solo va si estás en $WEB)
fecha=$(date +%F-%H%M%S)

case "${1:-}" in

informe)                     # 👀 1.1 · cómo está la web, de un vistazo
    echo "Web:      $(wp option get home) · WordPress $(wp core version)"
    echo "Entradas: $(wp post list --post_type=post --post_status=publish --format=count) publicadas"
    echo "Plugins:  $(wp plugin list --status=active --format=count) activos · $(wp plugin list --status=inactive --format=count) sin activar"
    ;;

salidas)                     # ✍️ 1.2 · SOLO un número: las entradas publicadas (lo usará otro script)
    echo "✘ salidas: sin hacer" >&2; exit 1
    ;;

usuarios)                    # ✍️ 1.3 · CSV con dos columnas, user_login y roles (para abrirlo en una hoja de cálculo)
    echo "✘ usuarios: sin hacer" >&2; exit 1
    ;;

exportar)                    # ✍️ 4.3 y 4.4 · en $DATOS/exportar/: cumbres.xml (WXR de las entradas) y salidas.csv
    # salidas.csv: ID, post_date y post_title de cada entrada publicada
    echo "✘ exportar: sin hacer" >&2; exit 1
    ;;

copia)                       # ✍️ 6.1 · en $DATOS/copias/<fecha>/: cumbres.sql (la base) y wp-content.tar.gz
    echo "✘ copia: sin hacer" >&2; exit 1
    ;;

restaurar)                   # ✍️ 6.2 y 6.3 · la copia que se diga ($2) o la última; ANTES, comprobar que está entera
    echo "✘ restaurar: sin hacer" >&2; exit 1
    ;;

actualizar)                  # ✍️ 6.4 · primero una copia; después plugins y temas al día
    echo "✘ actualizar: sin hacer" >&2; exit 1
    ;;

*)
    echo "Uso: $0 informe | salidas | usuarios | exportar | copia | restaurar [carpeta] | actualizar" >&2; exit 1 ;;
esac
