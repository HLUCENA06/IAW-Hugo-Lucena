#!/usr/bin/env bash
# Batería UD8 · El Club de Montaña Las Cumbres, administrado con WP-CLI. El mando a distancia: sin órdenes de Docker.
#   ./bateria.sh arrancar          levanta la web; la 1.ª vez la deja como al final de la batería UD7 y lanza montar.sh
#   ./bateria.sh comprobar [N]     comprueba todo, o solo el bloque N, con pistas
#   ./bateria.sh montar            lanza tu trabajo/montar.sh (en el contenedor «admin», con tu usuario)
#   ./bateria.sh cumbres ORDEN…    lanza tu trabajo/cumbres.sh: ./bateria.sh cumbres informe
#   ./bateria.sh wp ORDEN…         una orden de wp-cli, para probar o mirar: ./bateria.sh wp user list
#   ./bateria.sh terminal          una terminal en «admin» (la de un administrador: wp, bash… exit para salir)
#   ./bateria.sh mariadb           la consola de MariaDB como root, para mirar (EXIT; para salir)
#   ./bateria.sh logs              las últimas líneas del log de errores de Nginx
#   ./bateria.sh parar             lo apaga todo (la base de datos y tus ficheros se conservan)
#   ./bateria.sh desde-cero        la web como al principio (tus scripts de trabajo/ no se tocan; copias/ y exportar/ sí se borran)
set -uo pipefail
cd "$(dirname "$0")"
V=$'\e[32m'; R=$'\e[31m'; N=$'\e[1m'; X=$'\e[0m'
ROOTPW=raiz-de-la-bateria

command -v docker >/dev/null 2>&1 || { echo "${R}✘ No encuentro Docker.${X} Es el mismo de la práctica 1: instálalo (o arranca Docker Desktop) y vuelve a probar."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "${R}✘ Docker no responde.${X} ¿Está arrancado? (en Linux: sudo systemctl start docker)"; exit 1; }
esperar_db() { for _ in $(seq 1 60); do docker compose exec -T db healthcheck.sh --connect --innodb_initialized >/dev/null 2>&1 && return 0; sleep 1; done; echo "${R}✘ MariaDB no arranca:${X} docker compose logs db"; exit 1; }
montar() { docker compose exec -T admin bash /trabajo/montar.sh; }

case "${1:-ayuda}" in
  arrancar)
    mkdir -p www/cumbres logs trabajo
    docker compose up -d --build || exit 1
    esperar_db
    if ! docker compose exec -T admin wp core is-installed >/dev/null 2>&1; then
        bash preparar.sh || exit 1
        echo "Lanzo tu montar.sh una vez (los ejemplos 👀):"; montar
    fi
    echo
    echo "${V}✔ En marcha:${X} https://cumbres.localhost:8454  (presidencia / Presidencia-Cumbres-2026)"
    echo "  El certificado es de prueba: acepta el aviso del navegador."
    echo "  Ahora: ${N}./bateria.sh comprobar${X}  (al principio, solo los ejemplos 👀 en verde: 3 de 36)" ;;
  comprobar)
    bash comprobador/comprobar.sh "${2:-}" ;;
  montar)
    if montar; then echo "${V}✔ montar.sh ha terminado sin errores.${X} Ahora: ./bateria.sh comprobar"
    else echo "${R}✘ montar.sh se ha parado en el error de arriba${X} (set -e: a la primera orden que falla, se para)."; exit 1; fi ;;
  cumbres)
    shift; docker compose exec -T admin bash /trabajo/cumbres.sh "$@" ;;
  wp)
    shift; docker compose exec admin wp "$@" ;;
  terminal)
    docker compose exec admin bash ;;
  mariadb)
    docker compose exec db mariadb -uroot -p"$ROOTPW" cumbres ;;
  logs)
    tail -n 12 logs/cumbres_error.log 2>/dev/null ;;
  parar)
    docker compose down ;;
  desde-cero)
    docker compose down -v
    docker run --rm -v "$PWD":/k alpine:3.20 sh -c 'rm -rf /k/www/cumbres/* /k/www/cumbres/.[!.]* /k/trabajo/copias /k/trabajo/exportar' 2>/dev/null
    touch www/cumbres/.gitkeep
    "$0" arrancar ;;
  *)
    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
