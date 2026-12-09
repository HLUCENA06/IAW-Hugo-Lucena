#!/usr/bin/env bash
# Comprobador de la batería UD8 (el Club de Montaña Las Cumbres, con WP-CLI). Se lanza con: ./bateria.sh comprobar [N]
# WordPress por dentro, con wp-cli desde «admin». Tus scripts, lanzados como tú los lanzarías (en «admin», con tu
# usuario). La web, con curl DESDE «cliente», como un visitante, pasando por Nginx.
# No da la solución: dice qué caso falla, qué ha salido y, si es una trampa conocida, cuál es.
set -u   # sin pipefail: «… | grep -q» corta la tubería al encontrar y daría falsos fallos
cd "$(dirname "$0")/.."
SOLO=${1:-}
VIEJA=https://cumbres.localhost:8454
NUEVA=https://montana.localhost:8454

V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; G=$'\e[90m'; N=$'\e[1m'; X=$'\e[0m'

# ── Acceso a los contenedores ────────────────────────────────────────────────
wp()     { docker compose exec -T admin wp "$@" 2>/dev/null; }
cs()     { docker compose exec -T admin timeout 180 bash /trabajo/cumbres.sh "$@" 2>&1; }      # tu cumbres.sh, desde la carpeta de WordPress
web()    { docker compose exec -T cliente curl -sk --max-time 20 "$@" 2>/dev/null; }
codigo() { web -o /dev/null -w '%{http_code}' "$@"; }

if ! docker compose ps --status running -q cliente 2>/dev/null | grep -q .; then
    echo "${R}✘ La batería no está arrancada.${X} Primero: ${N}./bateria.sh arrancar${X}"; exit 1
fi
if ! docker compose exec -T admin wp core is-installed >/dev/null 2>&1; then
    echo "${R}✘ WordPress no responde o no está instalado.${X} Si lo has roto (una restauración a medias…): ${N}./bateria.sh desde-cero${X}"; exit 1
fi
U=$(wp option get home | tr -d '\r'); U=${U:-$VIEJA}
P=$(wp db prefix | tr -d '\r'); P=${P:-cum_}
COPIAS_ANTES=$(ls -1d trabajo/copias/*/ 2>/dev/null)
echo "${G}→ La web está en $U${X}"

# ── Resultados ────────────────────────────────────────────────────────────────
ok=0; total=0; bok=0; btot=0; primero_dado=0
MSG=""; TRAMPA=""
declare -A EMPEZAR=(
  [1.2]="En cumbres.sh, salidas: una sola orden, la de «Entradas:» del informe 👀, sin el echo ni el texto de alrededor."
  [1.3]="wp user list con --fields=… y --format=csv (apartado 1.4 de la UD8: salidas para scripts)."
  [1.4]="La función wp() de cumbres.sh tiene que decir dónde está WordPress: --path=\"\$WEB\" (como en montar.sh)."
  [2.2]="En montar.sh: wp role exists revisor || wp role create revisor \"Revisor\" --clone=contributor, y después wp cap add revisor edit_others_posts."
  [2.3]="Sale en verde si en el 2.2 clonas un rol que NO publica (el colaborador) y no le añades publish_posts."
  [2.4]="Como el ejemplo 👀 de tesoreria: wp user get revision … || wp user create revision … --role=revisor"
  [2.5]="wp user delete antiguo --reassign=ID --yes (el ID de presidencia: wp user get presidencia --field=ID), dentro de un if que pregunte si antiguo sigue ahí."
  [3.2]="Como el ejemplo 👀 de Hello Dolly, con akismet."
  [3.3]="wp plugin install contact-form-7 --activate, y la página con wp post create --post_type=page --post_name=contacto … (el contenido, en el comentario de montar.sh)."
  [3.4]="Tres wp option update: comment_moderation 1, close_comments_for_old_posts 1 y close_comments_days_old 30."
  [3.5]="wp theme list --status=inactive --field=name te da los que sobran; uno a uno, wp theme delete."
  [3.6]="wp post create --post_type=page … --page_template=page-no-title, si no existe ya (wp post list --post_type=page --name=quienes-somos --field=ID)."
  [4.1]="wp plugin install wordpress-importer --activate"
  [4.2]="wp import /trabajo/salidas-2025.xml --authors=skip --user=presidencia (apartado 7.2 de la UD8)."
  [4.3]="En cumbres.sh, exportar: mkdir -p \"\$DATOS/exportar\" y wp export --dir=… --post_type=post --filename_format=cumbres.xml"
  [4.4]="wp post list --post_type=post --post_status=publish --fields=ID,post_date,post_title --format=csv > \"\$DATOS/exportar/salidas.csv\""
  [5.1]="Dos wp option update en montar.sh: posts_per_rss y rss_use_excerpt."
  [5.2]="Sale solo con las salidas importadas (4.2): cada categoría tiene su feed en /category/<nombre>/feed/."
  [5.3]="Una página avisos con el bloque RSS en el contenido (el comentario de montar.sh). Un feed de fuera que funcione: https://www.boe.es/rss/canal.php?c=ayudas"
  [6.1]="wp db export \"\$destino/cumbres.sql\" y tar -czf \"\$destino/wp-content.tar.gz\" -C \"\$WEB\" wp-content (apartado 9 de la UD8)."
  [6.2]="Busca la última copia (ls -1d …/copias/*/ | tail -n 1), wp db import su .sql y cambia wp-content por el del .tar.gz."
  [6.3]="Antes de tocar nada: [ -s \"\$origen/cumbres.sql\" ] && [ -s \"\$origen/wp-content.tar.gz\" ] || { echo … >&2; exit 1; }"
  [6.4]="En cumbres.sh, actualizar: \"\$0\" copia y después wp plugin update --all y wp theme update --all. Y ./bateria.sh cumbres actualizar"
  [7.1]="Primero, para mirar: wp search-replace '$VIEJA' '$NUEVA' --skip-columns=guid --dry-run. Si te gusta lo que dice, sin --dry-run."
  [7.2]="En trabajo/crontab: minuto hora día mes día-de-la-semana orden. Y >> para añadir al log (con > se borra lo de antes)."
  [7.3]="Lo lanza el comprobador: montar.sh otra vez, sin errores y sin duplicar nada (pregunta antes de crear, como los 👀)."
)

bloque() {  # bloque N "título"
    cierre_bloque
    ACTUAL=$1
    if [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; then echo; echo "${N}Bloque $1 · $2${X}"; fi
}
cierre_bloque() {
    if [ -n "${ACTUAL:-}" ] && { [ -z "$SOLO" ] || [ "$SOLO" = "$ACTUAL" ]; }; then
        echo "  ${G}— bloque $ACTUAL: $bok de $btot${X}"
    fi
    bok=0; btot=0; ACTUAL=""
}
check() {  # check ID TIPO "nombre" funcion
    local id=$1 tipo=$2 nombre=$3; shift 3
    [ -n "$SOLO" ] && [ "$SOLO" != "$ACTUAL" ] && return 0
    total=$((total+1)); btot=$((btot+1)); MSG=""; TRAMPA=""
    if "$@"; then
        ok=$((ok+1)); bok=$((bok+1)); printf '  %s✔%s %-4s %s %s\n' "$V" "$X" "$id" "$tipo" "$nombre"
    else
        printf '  %s✘%s %-4s %s %s\n' "$R" "$X" "$id" "$tipo" "$nombre"
        [ -n "$MSG" ] && printf '         %s\n' "$MSG"
        [ -n "$TRAMPA" ] && printf '         %s⚠️  Error típico: %s%s\n' "$A" "$TRAMPA" "$X"
        if [ -n "${EMPEZAR[$id]:-}" ] && { [ -n "$SOLO" ] || [ "$primero_dado" = 0 ]; }; then
            printf '         %s💡 Para empezar: %s%s\n' "$A" "${EMPEZAR[$id]}" "$X"
            [ -z "$SOLO" ] && primero_dado=1
        fi
    fi
}
pred() {  # pred ID esperado "por qué"
    local id=$1 esperado=$2 porque=$3 resp norm
    resp=$(sed -n "s/^${id//./\\.}[[:space:]]*=[[:space:]]*//p" predicciones.txt 2>/dev/null | head -1 | tr -d '\r')
    norm=$(tr '[:upper:]' '[:lower:]' <<<"$resp" | tr -d " '\"." | sed 's/^sí$/si/')
    [ "$esperado" = sí ] && esperado=si
    if [ -z "$norm" ]; then MSG="Sin contestar: escribe tu respuesta en predicciones.txt, después de «$id =»."; return 1; fi
    if [ "$norm" = "$esperado" ]; then
        [ -n "$SOLO" ] && MSG_OK="$porque"
        return 0
    fi
    MSG="Has puesto «$resp»: no es eso."
    [ -n "$SOLO" ] && MSG="$MSG $porque"
    return 1
}
check_pred() {  # check_pred ID "pregunta" esperado "por qué"
    local id=$1 nombre=$2 esperado=$3 porque=$4
    MSG_OK=""
    check "$id" "🔮" "$nombre" pred "$id" "$esperado" "$porque"
    [ -n "$MSG_OK" ] && printf '         %s%s%s\n' "$G" "$MSG_OK" "$X"
    return 0
}
publicadas() { wp post list --post_type=post --post_status=publish --format=count | tr -d '\r'; }
sin_hacer() { grep -q 'sin hacer' <<<"$1" && MSG="Todavía pone «sin hacer»: es un hueco ✍️ de trabajo/cumbres.sh."; }

# ═════════════ Bloque 1 · WP-CLI y salidas para scripts ═════════════
b1_informe() {
    local s; s=$(cs informe)
    MSG="cumbres.sh informe ha dicho: $(head -n1 <<<"$s")"
    grep -q '^Web: *https://' <<<"$s"
}
b1_salidas() {
    local s n; s=$(cs salidas | tr -d '\r'); n=$(publicadas)
    sin_hacer "$s" && return 1
    MSG="cumbres.sh salidas ha dicho «$(head -n1 <<<"$s")» y hay $n publicadas."
    [ "$s" = "$n" ] && return 0
    grep -q "$n" <<<"$s" && TRAMPA="Solo el número, sin texto alrededor: otro script hará  n=\$(cumbres.sh salidas)  y espera un número."
    return 1
}
b1_usuarios() {
    local s e; s=$(cs usuarios | tr -d '\r'); e=$(wp user list --fields=user_login,roles --format=csv | tr -d '\r')
    sin_hacer "$s" && return 1
    [ "$s" = "$e" ] && return 0
    MSG="Ha salido: $(head -n2 <<<"$s" | paste -sd'|')…  y se esperaba: $(head -n2 <<<"$e" | paste -sd'|')…"
    grep -q $'\t\|+---' <<<"$s" && TRAMPA="Eso es una tabla para personas: para una hoja de cálculo, --format=csv."
    return 1
}
b1_path() {
    local s; s=$(docker compose exec -T -w / admin timeout 60 bash /trabajo/cumbres.sh informe 2>&1)
    grep -q '^Web: *https://' <<<"$s" && return 0
    MSG="Desde la carpeta / ha dicho: $(head -n1 <<<"$s")"
    grep -q 'does not seem to be a WordPress' <<<"$s" && TRAMPA="wp busca WordPress en la carpeta donde estás. En un script (y en cron) nunca sabes dónde estás: --path."
    return 1
}

bloque 1 "WP-CLI y salidas para scripts"
check 1.1 "👀" "cumbres.sh informe: la web de un vistazo" b1_informe
check 1.2 "✍️" "cumbres.sh salidas: solo el número de entradas publicadas" b1_salidas
check 1.3 "✍️" "cumbres.sh usuarios: CSV con user_login y roles" b1_usuarios
check 1.4 "✍️" "cumbres.sh funciona desde cualquier carpeta" b1_path
check_pred 1.a "¿Funciona wp como root (sin --allow-root)?" no "No: «Error: YIKES! It looks like you're running this as root». Como root, lo que cree wp (plugins, subidas) sería de root y PHP-FPM no podría tocarlo. Por eso «admin» trabaja con el usuario 1000, el mismo que PHP."
check_pred 1.b "--role=jefe (un rol que no existe): ¿crea el usuario?" no "No: «Error: Role doesn't exist: jefe» y no crea nada. Los roles que hay: wp role list."
cierre_bloque

# ═════════════ Bloque 2 · Usuarios y perfiles ═════════════
tiene_cap() { wp cap list "$1" --format=list 2>/dev/null | tr -d '\r' | grep -qx "$2"; }
b2_tesoreria() { [ "$(wp user get tesoreria --field=roles | tr -d '\r')" = editor ]; }
b2_rol() {
    wp role exists revisor >/dev/null 2>&1 || { MSG="No existe el rol revisor."; return 1; }
    local f=""
    for c in read edit_posts edit_others_posts; do tiene_cap revisor "$c" || f="$f $c"; done
    MSG="Al rol revisor le falta:${f:- nada}"
    [ -z "$f" ]
}
b2_nopublica() {
    wp role exists revisor >/dev/null 2>&1 || { MSG="Todavía no existe el rol revisor (2.2)."; return 1; }
    local f=""
    for c in publish_posts delete_others_posts edit_published_posts manage_options; do tiene_cap revisor "$c" && f="$f $c"; done
    [ -z "$f" ] && return 0
    MSG="El rol revisor tiene:$f"
    TRAMPA="Has clonado un rol que publica (autor o editor). Se clona el que se parece y NO se pasa: el colaborador, y se le añade solo lo que falta."
    return 1
}
b2_revision() {
    local r; r=$(wp user get revision --field=roles | tr -d '\r')
    MSG="revision: ${r:-no existe}"
    [ "$r" = revisor ]
}
b2_antiguo() {
    local pres n papelera admins
    pres=$(wp user get presidencia --field=ID | tr -d '\r')
    n=$(wp post list --post_type=post --post_status=publish --author="$pres" --name=bienvenidos-a-la-nueva-web --format=count | tr -d '\r')
    n=$((n + $(wp post list --post_type=post --post_status=publish --author="$pres" --name=calendario-de-salidas-de-2026 --format=count | tr -d '\r')))
    admins=$(wp user list --role=administrator --field=user_login | tr -d '\r' | paste -sd' ')
    if wp user get antiguo >/dev/null 2>&1; then MSG="antiguo sigue ahí. Administradores: $admins"; return 1; fi
    MSG="Las 2 entradas de antiguo, publicadas y de presidencia: $n de 2. Administradores: $admins"
    papelera=$(wp post list --post_type=post --post_status=trash --format=count | tr -d '\r')
    [ "${papelera:-0}" -gt 0 ] && TRAMPA="Sin --reassign, sus entradas se van a la papelera. Para recuperarlas: wp post list --post_status=trash, wp post update ID --post_status=publish --post_author=ID-de-presidencia"
    [ "$n" = 2 ] && [ "$admins" = presidencia ]
}

bloque 2 "Usuarios y perfiles"
check 2.1 "👀" "tesoreria, editora (creada solo si no existe)" b2_tesoreria
check 2.2 "✍️" "El rol revisor: escribe y corrige las entradas de los demás" b2_rol
check 2.3 "✍️" "…y no publica" b2_nopublica
check 2.4 "✍️" "revision, con el rol revisor" b2_revision
check 2.5 "✍️" "Fuera antiguo; sus entradas, a presidencia (el único administrador)" b2_antiguo
check_pred 2.a "Si borras a antiguo sin --reassign, ¿se quedan sus entradas?" no "No: wp pregunta «--reassign parameter not passed. All associated posts will be deleted. Proceed?» y, si dices que sí (o con --yes), van a la papelera. Con --reassign=ID pasan a otro usuario."
cierre_bloque

# ═════════════ Bloque 3 · Módulos y plantillas ═════════════
b3_hello() { ! docker compose exec -T admin wp plugin is-installed hello >/dev/null 2>&1; }
b3_akismet() {
    local i; i=$(wp plugin list --status=inactive --field=name | tr -d '\r' | paste -sd' ')
    MSG="Plugins sin activar: ${i:-ninguno}"
    [ -z "$i" ]
}
b3_contacto() {
    wp plugin is-active contact-form-7 >/dev/null 2>&1 || { MSG="Contact Form 7 no está activo."; return 1; }
    local h c; c=$(codigo "$U/contacto/"); h=$(web "$U/contacto/")
    MSG="/contacto/ da $c."
    [ "$c" = 200 ] || return 1
    grep -q 'wpcf7-form' <<<"$h" && return 0
    MSG="/contacto/ da 200, pero no sale el formulario."
    grep -q 'contact-form-7' <<<"$h" && TRAMPA="El código corto está, pero con un id que no existe: wp post list --post_type=wpcf7_contact_form --field=ID"
    return 1
}
b3_comentarios() {
    local a b c
    a=$(wp option get comment_moderation | tr -d '\r'); b=$(wp option get close_comments_for_old_posts | tr -d '\r'); c=$(wp option get close_comments_days_old | tr -d '\r')
    MSG="comment_moderation=$a · close_comments_for_old_posts=$b · close_comments_days_old=$c"
    [ "$a" = 1 ] && [ "$b" = 1 ] && [ "$c" = 30 ]
}
b3_temas() {
    local act todos
    act=$(wp theme list --status=active --field=name | tr -d '\r'); todos=$(wp theme list --field=name | tr -d '\r' | paste -sd' ')
    MSG="Activo: $act · instalados: $todos"
    [ "$act" = twentytwentyfive ] && [ "$todos" = twentytwentyfive ]
}
b3_plantilla() {
    local id t c
    id=$(wp post list --post_type=page --post_status=publish --name=quienes-somos --field=ID | tr -d '\r' | head -n1)
    [ -n "$id" ] || { MSG="No hay una página publicada en /quienes-somos/."; return 1; }
    t=$(wp post meta get "$id" _wp_page_template | tr -d '\r'); c=$(codigo "$U/quienes-somos/")
    MSG="Plantilla: «${t:-la de por defecto}» · /quienes-somos/ da $c."
    [ -z "$t" ] && TRAMPA="Con una plantilla mal escrita, wp avisa («Plantilla de página no válida») pero crea la página igual, sin plantilla. Y como montar.sh ya no la vuelve a crear: wp post update $id --page_template=page-no-title"
    [ "$t" = page-no-title ] && [ "$c" = 200 ]
}

bloque 3 "Módulos y plantillas"
check 3.1 "👀" "Hello Dolly, fuera (solo si sigue instalado)" b3_hello
check 3.2 "✍️" "Akismet fuera: ningún plugin sin usar" b3_akismet
check 3.3 "✍️" "Contact Form 7 activo y su formulario en /contacto/" b3_contacto
check 3.4 "✍️" "Comentarios: a moderación y cerrados a los 30 días" b3_comentarios
check 3.5 "✍️" "Un solo tema: Twenty Twenty-Five" b3_temas
check 3.6 "✍️" "«Quiénes somos» con la plantilla «Página sin título»" b3_plantilla
check_pred 3.a "¿Se puede borrar el tema activo con wp theme delete?" no "No: «Warning: Can't delete the currently active theme» y «Error: No themes deleted.» Primero se activa otro."
cierre_bloque

# ═════════════ Bloque 4 · Importar y exportar ═════════════
b4_importador() { wp plugin is-active wordpress-importer >/dev/null 2>&1 || { MSG="El importador no está activo."; return 1; }; }
b4_importadas() {
    local n aut pres
    n=$(wp post list --post_type=post --category_name=salidas-2025 --post_status=publish --format=count | tr -d '\r')
    aut=$(wp post list --post_type=post --category_name=salidas-2025 --field=post_author | tr -d '\r' | sort -u | paste -sd' ')
    pres=$(wp user get presidencia --field=ID | tr -d '\r')
    MSG="En «Salidas 2025»: ${n:-0} entradas publicadas (de 12) · autor: ${aut:-—} (presidencia es el $pres)."
    [ "$n" = 12 ] && [ "$aut" = "$pres" ]
}
b4_wxr() {
    local s f=trabajo/exportar/cumbres.xml n p pub
    s=$(cs exportar); sin_hacer "$s" && return 1
    [ -s "$f" ] || { MSG="No hay trabajo/exportar/cumbres.xml. cumbres.sh exportar ha dicho: $(tail -n1 <<<"$s")"; return 1; }
    grep -q '<wp:wxr_version>' "$f" || { MSG="cumbres.xml no es un WXR (no tiene <wp:wxr_version>)."; return 1; }
    n=$(grep -cE '<wp:post_type>(<!\[CDATA\[)?post(\]\]>)?</wp:post_type>' "$f"); p=$(grep -cE '<wp:post_type>(<!\[CDATA\[)?page(\]\]>)?</wp:post_type>' "$f"); pub=$(publicadas)
    MSG="cumbres.xml: $n entradas y $p páginas (hay $pub entradas publicadas)."
    [ "$p" -gt 0 ] && TRAMPA="Solo las entradas: --post_type=post."
    [ "$n" -ge "$pub" ] && [ "$p" = 0 ]
}
b4_csv() {
    local f=trabajo/exportar/salidas.csv c pub
    [ -s "$f" ] || { MSG="No hay trabajo/exportar/salidas.csv."; return 1; }
    c=$(head -n1 "$f" | tr -d '\r'); pub=$(publicadas)
    MSG="Cabecera: «$c» · $(($(wc -l <"$f") - 1)) filas (hay $pub entradas publicadas)."
    [ "$c" = "ID,post_date,post_title" ] && [ "$(($(wc -l <"$f") - 1))" = "$pub" ]
}

bloque 4 "Importar y exportar"
check 4.1 "✍️" "El importador de WordPress, activo" b4_importador
check 4.2 "✍️" "Las 12 salidas de 2025, importadas a nombre de presidencia" b4_importadas
check 4.3 "✍️" "cumbres.sh exportar: cumbres.xml, un WXR con las entradas" b4_wxr
check 4.4 "✍️" "…y salidas.csv: ID, post_date y post_title de cada publicada" b4_csv
check_pred 4.a "Importas dos veces el mismo WXR: ¿se duplican las entradas?" no "No: el importador mira título y fecha y dice «Entrada “…” already exists.». Por eso montar.sh puede importar cada vez."
cierre_bloque

# ═════════════ Bloque 5 · Sindicación ═════════════
items() { grep -o '<item>' <<<"$1" | wc -l; }
b5_feed() {
    local f c i e; c=$(codigo "$U/feed/"); f=$(web "$U/feed/"); i=$(items "$f"); e=$(grep -c '<content:encoded>' <<<"$f")
    MSG="/feed/ da $c: $i entradas, $e con el texto entero."
    [ "$c" = 200 ] && [ "$i" = 5 ] && [ "$e" = 0 ]
}
b5_categoria() {
    local f c i; c=$(codigo "$U/category/salidas-2025/feed/"); f=$(web "$U/category/salidas-2025/feed/"); i=$(items "$f")
    MSG="/category/salidas-2025/feed/ da $c, con $i entradas."
    [ "$c" = 200 ] && [ "$i" -ge 1 ]
}
b5_avisos() {
    local id h n
    id=$(wp post list --post_type=page --post_status=publish --name=avisos --field=ID | tr -d '\r' | head -n1)
    [ -n "$id" ] || { MSG="No hay una página publicada en /avisos/."; return 1; }
    wp post get "$id" --field=post_content | grep -q 'wp:rss' || { MSG="La página avisos no tiene el bloque RSS (<!-- wp:rss … /-->)."; return 1; }
    h=$(web "$U/avisos/"); n=$(grep -o "<li class='wp-block-rss__item'>" <<<"$h" | wc -l)
    MSG="/avisos/ muestra $n noticias del feed."
    [ "$n" -ge 1 ] && return 0
    grep -q 'Error de RSS' <<<"$h" && MSG="/avisos/ dice: $(grep -o 'Error de RSS.\{0,140\}' <<<"$h" | sed 's/<[^>]*>//g' | head -n1)"
    grep -q 'self-signed\|certificate' <<<"$h" && TRAMPA="Un feed con un certificado de prueba (como el de esta web) no lo lee: tiene que ser uno de fuera, con un certificado de verdad."
    return 1
}

bloque 5 "Sindicación"
check 5.1 "✍️" "/feed/: las 5 últimas y solo el resumen" b5_feed
check 5.2 "✍️" "El feed de la categoría Salidas 2025" b5_categoria
check 5.3 "✍️" "La página Avisos muestra un feed de fuera" b5_avisos
check_pred 5.a "Con solo el resumen, ¿lleva el feed el texto entero?" no "No: con rss_use_excerpt = 1 el feed no lleva <content:encoded> (el texto entero), solo <description>: un resumen. Quien lo lea tiene que venir a la web."
cierre_bloque

# ═════════════ Bloque 6 · Copias y actualizaciones ═════════════
ultima_copia() { ls -1d trabajo/copias/*/ 2>/dev/null | tail -n1; }
b6_copia() {
    local s d; s=$(cs copia); sin_hacer "$s" && return 1
    d=$(ultima_copia); d=${d%/}
    [ -n "$d" ] || { MSG="No ha creado nada en trabajo/copias/. Ha dicho: $(tail -n1 <<<"$s")"; return 1; }
    MSG="Última copia: $d ($(ls "$d" 2>/dev/null | paste -sd' '))."
    grep -q "CREATE TABLE \`${P}posts\`" "$d/cumbres.sql" 2>/dev/null || { MSG="$MSG cumbres.sql no tiene la tabla ${P}posts."; return 1; }
    docker run --rm -v "$PWD/$d":/c:ro alpine:3.20 tar -tzf /c/wp-content.tar.gz 2>/dev/null | grep -q '^wp-content/plugins/' || {
        MSG="$MSG wp-content.tar.gz no tiene wp-content/ dentro (¿tar -C \"\$WEB\" wp-content?)."; return 1; }
}
b6_restaurar() {
    local marca s v; marca="prueba-$RANDOM"
    wp option update bateria_marca "$marca" >/dev/null
    s=$(cs copia); sin_hacer "$s" && return 1
    wp option delete bateria_marca >/dev/null
    s=$(cs restaurar); sin_hacer "$s" && return 1
    v=$(wp option get bateria_marca | tr -d '\r'); wp option delete bateria_marca >/dev/null
    MSG="Antes de la copia, una marca en la base; después, la marca fuera y cumbres.sh restaurar: la marca $([ "$v" = "$marca" ] && echo 'ha vuelto' || echo 'NO ha vuelto') · la portada da $(codigo "$U/")."
    [ "$v" = "$marca" ] && [ "$(codigo "$U/")" = 200 ] && [ -d www/cumbres/wp-content/plugins ]
}
b6_noexiste() {
    local s rc
    s=$(docker compose exec -T admin timeout 60 bash /trabajo/cumbres.sh restaurar /trabajo/copias/no-existe 2>&1); rc=$?
    sin_hacer "$s" && return 1
    MSG="restaurar de una copia que no existe: código de salida $rc · ha dicho: $(tail -n1 <<<"$s") · la portada da $(codigo "$U/")."
    [ "$rc" != 0 ] || TRAMPA="Tiene que acabar con exit 1 (un error): si no, un cron o otro script creerían que ha ido bien."
    [ "$rc" != 0 ] && [ "$(codigo "$U/")" = 200 ] && [ -d www/cumbres/wp-content/plugins ]
}
b6_al_dia() {
    local p t l
    p=$(wp plugin list --update=available --field=name | tr -d '\r' | paste -sd' '); t=$(wp theme list --update=available --field=name | tr -d '\r' | paste -sd' ')
    l=$(web "$U/" | grep -o '<html lang="[^"]*"' | head -n1)
    MSG="Pendientes: plugins ${p:-ninguno} · temas ${t:-ninguno} · la portada: ${l:-?}"
    [ -z "$p" ] && [ -z "$t" ] && grep -q 'lang="es' <<<"$l"
}

bloque 6 "Copias y actualizaciones"
check 6.1 "✍️" "cumbres.sh copia: la base y wp-content, en una carpeta con la fecha" b6_copia
check 6.2 "✍️" "cumbres.sh restaurar: la web vuelve a como estaba en la copia" b6_restaurar
check 6.3 "✍️" "…y con una copia que no existe, se para sin tocar nada" b6_noexiste
check 6.4 "✍️" "Plugins y temas al día (y la web, en español)" b6_al_dia
check_pred 6.a "Para cambiar la dirección, ¿vale un UPDATE … REPLACE()?" no "No: WordPress guarda muchos ajustes serializados (a:1:{s:4:\"home\";s:32:\"https://…\"}), con la longitud del texto. Si cambias el texto y no la longitud, ese ajuste se rompe. wp search-replace lo entiende y corrige la longitud."
cierre_bloque

# ═════════════ Bloque 7 · Integrador: la web se muda ═════════════
b7_mudanza() {
    local h s c viejas guid
    h=$(wp option get home | tr -d '\r'); s=$(wp option get siteurl | tr -d '\r'); c=$(codigo "$NUEVA/")
    viejas=$(wp db query "SELECT COUNT(*) FROM ${P}posts WHERE post_content LIKE '%cumbres.localhost:8454%'" --skip-column-names | tr -d '\r')
    guid=$(wp db query "SELECT COUNT(*) FROM ${P}posts WHERE guid LIKE '%cumbres.localhost:8454%'" --skip-column-names | tr -d '\r')
    MSG="home=$h · siteurl=$s · $NUEVA/ da $c · contenidos con la dirección vieja: ${viejas:-?}"
    [ "$h" = "$NUEVA" ] && [ "$s" = "$NUEVA" ] && [ "$c" = 200 ] && [ "${viejas:-1}" = 0 ] || {
        [ "$h" = "$NUEVA" ] && [ "${viejas:-0}" -gt 0 ] && TRAMPA="Solo has cambiado los ajustes: los enlaces de dentro de las entradas siguen a la dirección vieja. wp search-replace lo cambia en todas las tablas."
        return 1; }
    [ "${guid:-0}" -gt 0 ] && return 0
    MSG="$MSG · los guid también han cambiado."
    TRAMPA="El guid es el identificador de cada entrada en los feeds: si cambia, los lectores de RSS creen que todas son nuevas. --skip-columns=guid."
    return 1
}
b7_cron() {
    local l; l=$(grep -vE '^[[:space:]]*(#|$)' trabajo/crontab 2>/dev/null)
    [ -n "$l" ] || { MSG="trabajo/crontab no tiene ninguna línea (sin contar los comentarios)."; return 1; }
    MSG="Tu línea: $l"
    grep -qE '^0[[:space:]]+3[[:space:]]+\*[[:space:]]+\*[[:space:]]+\*[[:space:]]+\S*cumbres\.sh[[:space:]]+copia[[:space:]]*>>[[:space:]]*/var/log/cumbres-copia\.log' <<<"$l" && return 0
    grep -qE '^3[[:space:]]+0[[:space:]]' <<<"$l" && TRAMPA="Primero el minuto y después la hora: «3 0» son las 0:03. "
    grep -qE '[^>2]>[^>&]' <<<"$l" && TRAMPA="${TRAMPA}Con > el log se vacía cada noche: >> añade al final."
    return 1
}
b7_idempotente() {
    local a b s rc
    if ! docker compose exec -T admin wp role exists revisor >/dev/null 2>&1 || [ "$(wp post list --post_type=post --category_name=salidas-2025 --format=count | tr -d '\r')" != 12 ]; then
        MSG="Primero, montar.sh con todo lo de los bloques 2 a 5 (el rol revisor, las salidas importadas…)."; return 1
    fi
    a="$(publicadas)/$(wp post list --post_type=page --format=count)/$(wp user list --format=count)/$(wp term list category --format=count)"
    s=$(docker compose exec -T admin timeout 300 bash /trabajo/montar.sh 2>&1); rc=$?
    b="$(publicadas)/$(wp post list --post_type=page --format=count)/$(wp user list --format=count)/$(wp term list category --format=count)"
    MSG="montar.sh otra vez: código $rc · entradas/páginas/usuarios/categorías: antes $a, después $b."
    [ "$rc" = 0 ] || MSG="$MSG Se ha parado en: $(grep -E '^Error' <<<"$s" | head -n1)"
    [ "$rc" = 0 ] && [ "$a" = "$b" ]
}

bloque 7 "Integrador: la web se muda"
check 7.1 "✍️" "La web, en $NUEVA (y los enlaces de dentro también)" b7_mudanza
check 7.2 "✍️" "trabajo/crontab: la copia, todas las noches a las 3:00, con su log" b7_cron
check 7.3 "✍️" "montar.sh, otra vez: sin errores y sin duplicar nada" b7_idempotente
cierre_bloque

# Las copias que ha hecho el comprobador, fuera (las tuyas se quedan)
for d in $(ls -1d trabajo/copias/*/ 2>/dev/null); do grep -qxF "$d" <<<"$COPIAS_ANTES" || rm -rf "${d:?}"; done

echo
if [ -n "$SOLO" ]; then
    echo "${N}Bloque $SOLO: $ok de $total${X}"
else
    echo "${N}Resultado: $ok de $total${X}  ${G}(los 👀 son ejemplos ya resueltos)${X}"
    [ "$ok" -lt "$total" ] && echo "${G}Para ver un bloque con más detalle: ./bateria.sh comprobar N · Pistas: «🆘 ¿Atascado?» en la página de la batería.${X}"
fi
[ "$ok" -eq "$total" ]
