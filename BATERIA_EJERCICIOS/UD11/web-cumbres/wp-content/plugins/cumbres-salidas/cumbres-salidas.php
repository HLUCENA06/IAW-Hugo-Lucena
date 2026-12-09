<?php
/**
 * Plugin Name: Club Las Cumbres · Salidas
 * Description: La próxima salida del club en el pie ([proxima_salida]) y el estado de la web para quien la vigila (GET /wp-json/cumbres/v1/estado).
 * Version:     1.0.0
 * Requires PHP: 8.1
 * Text Domain: cumbres-salidas
 */

defined( 'ABSPATH' ) || exit;   // nadie entra aquí sin pasar por WordPress

/** 👀 La versión de la web: la pone la imagen (ENV WEB_VERSION del Dockerfile) o el banco de pruebas. */
function cumbres_version(): string {
	return getenv( 'WEB_VERSION' ) ?: 'desconocida';
}

// 👀 [cumbres_version] → «Versión 1.0.0» (lo usa el pie del tema hijo)
add_shortcode( 'cumbres_version', function () {
	return '<span class="cumbres-version">Versión ' . esc_html( cumbres_version() ) . '</span>';
} );

/** La próxima salida: la guarda la junta en la opción cumbres_proxima (wp option update cumbres_proxima "…"). */
function cumbres_proxima(): string {
	return trim( (string) get_option( 'cumbres_proxima', '' ) );
}

// ✍️ 2.4 · [proxima_salida] → <p class="cumbres-salida">Próxima salida: Pico Veleta, 14/3</p>
//    y, si no hay ninguna (la opción vacía), «Próxima salida: por decidir». Escapa el texto con esc_html().

// ✍️ 2.2 y 2.3 · GET /wp-json/cumbres/v1/estado → {"estado":"ok","version":"1.0.0","proxima":"Pico Veleta, 14/3"}
//    En rest_api_init, register_rest_route( 'cumbres/v1', '/estado', … ): GET, pública (permission_callback) y con
//    un callback que pregunta a la base (SELECT 1) y devuelve un WP_REST_Response con estado, version y proxima:
//    200 si la base responde y 503 si no.
