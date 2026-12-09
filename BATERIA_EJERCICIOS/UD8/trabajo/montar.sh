#!/usr/bin/env bash
# montar.sh — Deja la web del club como la quiere la junta directiva, con órdenes de WP-CLI.
#   ./bateria.sh montar        (se lanza en el contenedor «admin», como tu usuario: nunca root)
# Regla de oro: se tiene que poder lanzar LAS VECES QUE HAGA FALTA y dejar siempre lo mismo (idempotente). Antes de
# crear algo, pregunta si ya existe; antes de borrar algo, pregunta si sigue ahí. Mira cómo lo hacen los ejemplos 👀.
set -euo pipefail
wp() { command wp --path=/var/www/cumbres "$@"; }      # dónde está WordPress, para lanzarlo desde cualquier carpeta

echo "— Bloque 2 · Usuarios y perfiles —"
# 👀 2.1 · tesoreria (editora). Primero se pregunta: «wp user get» falla si no existe, y entonces se crea.
wp user get tesoreria >/dev/null 2>&1 || wp user create tesoreria tesoreria@cumbres.localhost --role=editor \
    --display_name="Tesorería" --user_pass=Tesoreria-Cumbres-2026

# ✍️ 2.2 y 2.3 · El rol «revisor» (nombre visible «Revisor»): como un colaborador, pero además corrige las entradas de
#    los demás (la capacidad edit_others_posts). Publicar, NO. Pista: wp role exists · wp role create … --clone=… · wp cap add

# ✍️ 2.4 · La usuaria «revision» (revision@cumbres.localhost), con el rol revisor

# ✍️ 2.5 · Fuera «antiguo» (el administrador que montó la web y ya no está), pero sus entradas se quedan: pasan a presidencia

echo "— Bloque 3 · Módulos y plantillas —"
# 👀 3.1 · Hello Dolly fuera. Primero se pregunta si sigue instalado.
if wp plugin is-installed hello; then wp plugin delete hello; fi

# ✍️ 3.2 · Akismet fuera también: que no quede ningún plugin sin usar

# ✍️ 3.3 · El formulario de contacto: Contact Form 7 activo y una página «Contacto» (dirección /contacto/) con su
#    formulario. Al activarse crea «Formulario de contacto 1»: su número lo da
#    wp post list --post_type=wpcf7_contact_form --field=ID   y en la página va el código corto [contact-form-7 id="N"]

# ✍️ 3.4 · Los comentarios: siempre a moderación, y se cierran solos en las entradas de más de 30 días
#    (las opciones: comment_moderation, close_comments_for_old_posts y close_comments_days_old)

# ✍️ 3.5 · Un solo tema: Twenty Twenty-Five, activo. Los demás, fuera

# ✍️ 3.6 · La página «Quiénes somos» (/quienes-somos/) con la plantilla «Página sin título» (page-no-title)

echo "— Bloque 4 · Importar —"
# ✍️ 4.1 · El importador de WordPress (wordpress-importer), instalado y activo

# ✍️ 4.2 · Las salidas de 2025 de la web antigua: /trabajo/salidas-2025.xml, a nombre de presidencia

echo "— Bloque 5 · Sindicación —"
# ✍️ 5.1 · El feed: las 5 últimas entradas y solo el resumen (posts_per_rss y rss_use_excerpt)

# ✍️ 5.3 · La página «Avisos» (/avisos/) con el bloque RSS de un feed de fuera, las 5 últimas
#    El bloque, en el contenido: <!-- wp:rss {"feedURL":"https://…","itemsToShow":5} /-->

echo "✔ montar.sh: terminado"
