#!/usr/bin/env bash
# Batería UD11 · La web del Club de Montaña Las Cumbres, en contenedores. El mando a distancia.
#   ./bateria.sh arrancar          el banco de pruebas (bloques 1 y 2) con tu tema y tu plugin → http://localhost:8098
#   ./bateria.sh comprobar [N]     comprueba todo, o solo el bloque N, con pistas
#   ./bateria.sh wp …              una orden de wp en el banco: ./bateria.sh wp theme list
#   ./bateria.sh construir         (bloque 3 en adelante) construye TUS imágenes y arranca TU web → http://localhost:8099
#   ./bateria.sh estado · logs     cómo están tus contenedores · lo que dice instalar y lo último de cada uno
#   ./bateria.sh parar             lo apaga todo (los datos se quedan)
#   ./bateria.sh desde-cero        todo como al principio: borra los datos del banco y de tu web (tus ficheros se quedan)
set -uo pipefail
cd "$(dirname "$0")"
V=$'\e[32m'; R=$'\e[31m'; N=$'\e[1m'; X=$'\e[0m'
command -v docker >/dev/null 2>&1 || { echo "${R}✘ No encuentro Docker.${X} Es el mismo de la práctica 1: instálalo (o arranca Docker Desktop) y vuelve a probar."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "${R}✘ Docker no responde.${X} ¿Está arrancado? (en Linux: sudo systemctl start docker)"; exit 1; }
banco() { docker compose -f banco/compose.yaml "$@"; }
web()   { docker compose --project-directory web-cumbres "$@"; }
wp()    { banco run --rm -T cli wp "$@" 2>&1 | grep -v "^ *Container "; return "${PIPESTATUS[0]}"; }

case "${1:-ayuda}" in
  arrancar)
    banco up -d || exit 1
    echo "Esperando a WordPress…"
    for _ in $(seq 60); do wp core version >/dev/null 2>&1 && break; sleep 2; done
    if ! wp core is-installed >/dev/null 2>&1; then
        wp core install --url=http://localhost:8098 --title="Banco de pruebas del club" --admin_user=admin \
            --admin_password=banco-de-pruebas --admin_email=junta@cumbres.example --skip-email >/dev/null
        wp rewrite structure '/%postname%/' >/dev/null
        wp option update cumbres_proxima "Pico Veleta, 14/3" >/dev/null
    fi
    echo "── Tu tema hijo ──"
    wp theme activate cumbres-hijo | sed -e "s/<[^>]*>//g"
    echo "── Tu plugin ──"
    wp plugin activate cumbres-salidas | tail -1
    echo
    echo "${V}✔ Banco en marcha:${X} http://localhost:8098 (escritorio: /wp-admin, admin / banco-de-pruebas)"
    echo "Ahora: ${N}./bateria.sh comprobar${X}  (al principio, solo los ejemplos 👀 en verde: 3 de 30)" ;;
  comprobar) bash comprobador/comprobar.sh "${2:-}" ;;
  wp) shift; wp "$@" ;;
  construir)
    [ -f web-cumbres/.env ] || { echo "${R}✘ Falta web-cumbres/.env${X}: cópialo de .env.ejemplo y cambia las dos contraseñas (bloque 4)."; exit 1; }
    web up -d --build --wait --wait-timeout 180 && { echo "${V}✔ Tu web, en marcha:${X} http://localhost:8099"; web ps -a; exit 0; }
    echo "${R}✘ No ha arrancado.${X} Mira el primer error de arriba, ./bateria.sh estado y ./bateria.sh logs"; exit 1 ;;
  estado) web ps -a ;;
  logs) web logs --tail 15 ;;
  parar) web down 2>/dev/null; banco --profile cli stop ;;
  desde-cero) web down -v 2>/dev/null; banco --profile cli down -v; echo "Ahora: ./bateria.sh arrancar" ;;
  *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
