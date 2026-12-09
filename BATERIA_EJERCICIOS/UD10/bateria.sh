#!/usr/bin/env bash
# Batería UD10 · La cuenta de AWS del Club de Montaña Las Cumbres (en un AWS de mentira: moto). El mando a distancia.
#   ./bateria.sh arrancar          levanta el simulador, deja la cuenta vacía (solo el administrador) y lanza club.sh crear
#   ./bateria.sh comprobar [N]     comprueba todo, o solo el bloque N, con pistas
#   ./bateria.sh club ORDEN…       lanza tu trabajo/club.sh: ./bateria.sh club crear · club quien tesoreria
#   ./bateria.sh aws ORDEN…        una orden de aws, para probar o mirar: ./bateria.sh aws iam list-users
#                                  con otro perfil: ./bateria.sh aws --profile tesoreria s3 ls
#   ./bateria.sh terminal          una terminal en «cli» (exit para salir)
#   ./bateria.sh desde-cero        la cuenta vacía otra vez y club.sh crear (tus ficheros no se tocan)
#   ./bateria.sh parar             lo apaga todo (⚠️ la cuenta se pierde: arrancar la rehace con tu script)
set -uo pipefail
cd "$(dirname "$0")"
# Tu usuario, para que lo que escriben los contenedores siga siendo tuyo. Con Docker Desktop o con Docker sin root,
# dentro del contenedor tú eres root (0:0): con otro usuario, ni Git ni las copias podrían escribir en tus carpetas.
if docker info --format '{{.OperatingSystem}} {{.SecurityOptions}}' 2>/dev/null | grep -qE 'Docker Desktop|rootless'; then
    export YO=0:0
else
    export YO="$(id -u):$(id -g)"
fi
V=$'\e[32m'; R=$'\e[31m'; N=$'\e[1m'; X=$'\e[0m'
command -v docker >/dev/null 2>&1 || { echo "${R}✘ No encuentro Docker.${X} Es el mismo de la práctica 1: instálalo (o arranca Docker Desktop) y vuelve a probar."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "${R}✘ Docker no responde.${X} ¿Está arrancado? (en Linux: sudo systemctl start docker)"; exit 1; }
club() { docker compose exec -T cli bash /trabajo/club.sh "$@"; }
rehacer() {
    bash preparar.sh || exit 1
    echo "Lanzo tu club.sh crear:"
    club crear || echo "${R}✘ club.sh crear se ha parado en el error de arriba${X} (set -e: a la primera orden que falla, se para)."
}
case "${1:-ayuda}" in
  arrancar)
    docker compose up -d || exit 1
    if docker compose exec -T cli aws sts get-caller-identity >/dev/null 2>&1; then echo "${V}✔ La cuenta sigue en marcha.${X}"; else rehacer; fi
    echo
    echo "${V}✔ En marcha.${X} Ahora: ${N}./bateria.sh comprobar${X}  (al principio, solo los ejemplos 👀 en verde: 2 de 30)" ;;
  comprobar) bash comprobador/comprobar.sh "${2:-}" ;;
  club)
    shift
    if club "$@"; then [ "${1:-}" = crear ] && echo "${V}✔ club.sh crear ha terminado sin errores.${X}"; exit 0
    else echo "${R}✘ club.sh se ha parado en el error de arriba.${X}"; exit 1; fi ;;
  aws) shift; docker compose exec cli aws "$@" ;;
  terminal) docker compose exec cli bash ;;
  desde-cero) rehacer ;;
  parar) docker compose down ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
