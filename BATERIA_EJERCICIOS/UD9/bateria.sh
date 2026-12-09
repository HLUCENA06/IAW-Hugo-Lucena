#!/usr/bin/env bash
# Batería UD9 · El espacio de trabajo de la junta del Club Las Cumbres (Nextcloud + Keycloak). El mando a distancia.
#   ./bateria.sh arrancar          levanta todo (la 1.ª vez tarda: unos 3 min) y lanza tu cuentas.sh una vez
#   ./bateria.sh comprobar [N]     comprueba todo, o solo el bloque N, con pistas
#   ./bateria.sh recargar          aplica servidor/nginx/espacio.conf (nginx -t + recarga)
#   ./bateria.sh sql               aplica sql/bloque2.sql como root, dentro del servidor de base de datos
#   ./bateria.sh nube              lanza tu trabajo/nube.sh dentro de «nube» (occ, como www-data)
#   ./bateria.sh cuentas           lanza tu trabajo/cuentas.sh dentro de «sso» (kcadm.sh)
#   ./bateria.sh occ ORDEN…        una orden de occ, para probar o mirar: ./bateria.sh occ app:list
#   ./bateria.sh kc ORDEN…         una orden de kcadm.sh, para mirar: ./bateria.sh kc get users -r cumbres
#   ./bateria.sh logs              las últimas líneas del log de Nextcloud y del de errores de Nginx
#   ./bateria.sh parar             lo apaga todo (Nextcloud, Keycloak y la base se conservan)
#   ./bateria.sh desde-cero        todo como al principio (tus ficheros no se tocan)
set -uo pipefail
cd "$(dirname "$0")"
V=$'\e[32m'; R=$'\e[31m'; N=$'\e[1m'; X=$'\e[0m'
ROOTPW=raiz-de-la-bateria

command -v docker >/dev/null 2>&1 || { echo "${R}✘ No encuentro Docker.${X} Es el mismo de la práctica 1: instálalo (o arranca Docker Desktop) y vuelve a probar."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "${R}✘ Docker no responde.${X} ¿Está arrancado? (en Linux: sudo systemctl start docker)"; exit 1; }
esperar() {   # MariaDB, Keycloak (unos 20 s) y Nextcloud (la 1.ª vez copia su código: hasta 1 min)
    for _ in $(seq 90); do
        docker compose exec -T sso bash -c 'exec 3<>/dev/tcp/localhost/8080' >/dev/null 2>&1 &&
        docker compose exec -T nube test -f /var/www/html/occ >/dev/null 2>&1 &&
        docker compose exec -T nube test -f /var/www/html/version.php >/dev/null 2>&1 && return 0
        sleep 2
    done; echo "${R}✘ Keycloak o Nextcloud no arrancan:${X} docker compose logs sso nube"; exit 1
}
kclogin() { docker compose exec -T sso /opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user admin --password Admin-Sso-2026 >/dev/null 2>&1; }
cuentas() { docker compose exec -T sso bash /trabajo/cuentas.sh; }
recargar() { docker compose exec -T nginx nginx -t && docker compose exec -T nginx nginx -s reload && echo "${V}✔ Nginx recargado${X}"; }

case "${1:-ayuda}" in
  arrancar)
    mkdir -p logs
    docker compose up -d --build || exit 1
    echo "Esperando a Keycloak y a Nextcloud (la 1.ª vez, hasta 3 min)…"; esperar
    kclogin; if ! docker compose exec -T sso /opt/keycloak/bin/kcadm.sh get realms/cumbres >/dev/null 2>&1; then
        echo "Lanzo tu cuentas.sh una vez (el ejemplo 👀):"; cuentas; fi
    echo
    echo "${V}✔ En marcha:${X} https://nube.localhost:8455 (Nextcloud, sin instalar: lo instalas tú) y https://sso.localhost:8455 (Keycloak, en el bloque 1)"
    echo "  El certificado es de la CA de pruebas (certs/ca.crt): acepta el aviso del navegador o importa esa CA."
    echo "  Ahora: ${N}./bateria.sh comprobar${X}  (al principio, solo los ejemplos 👀 en verde: 2 de 30)" ;;
  comprobar) bash comprobador/comprobar.sh "${2:-}" ;;
  recargar)  recargar ;;
  sql)
    if docker compose exec -T db mariadb -uroot -p"$ROOTPW" < sql/bloque2.sql; then echo "${V}✔ Aplicado.${X} Ahora: ./bateria.sh comprobar 2"
    else echo "${R}✘ MariaDB ha parado en el error de arriba${X} («at line NN»: la línea de sql/bloque2.sql)."; exit 1; fi ;;
  nube)
    if docker compose exec -T -u www-data nube bash /trabajo/nube.sh; then echo "${V}✔ nube.sh ha terminado sin errores.${X}"
    else echo "${R}✘ nube.sh se ha parado en el error de arriba${X} (set -e: a la primera orden que falla, se para)."; exit 1; fi ;;
  cuentas)
    if cuentas; then echo "${V}✔ cuentas.sh ha terminado sin errores.${X}"
    else echo "${R}✘ cuentas.sh se ha parado en el error de arriba.${X}"; exit 1; fi ;;
  occ) shift; docker compose exec -u www-data nube php occ "$@" ;;
  kc)  shift; kclogin; docker compose exec sso /opt/keycloak/bin/kcadm.sh "$@" ;;
  logs)
    echo "${N}── Nextcloud (data/nextcloud.log)${X}"
    docker compose exec -T nube sh -c 'tail -n 5 /var/www/html/data/nextcloud.log 2>/dev/null' | cut -c1-400
    echo "${N}── Nginx${X}"; tail -n 8 logs/error.log 2>/dev/null ;;
  parar) docker compose down ;;
  desde-cero)
    docker compose down -v; "$0" arrancar ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
