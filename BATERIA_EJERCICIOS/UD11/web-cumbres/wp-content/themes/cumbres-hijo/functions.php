<?php
/**
 * Tema hijo del Club Las Cumbres. WordPress carga este fichero ANTES que el functions.php del padre.
 */

defined( 'ABSPATH' ) || exit;   // si alguien abre este fichero directamente, no hace nada

// ✍️ 1.3 · Un tema de bloques no carga solo el style.css del hijo: hay que pedírselo a WordPress.
//    En la acción wp_enqueue_scripts, encola la hoja de estilos del hijo (get_stylesheet_uri()) con el nombre
//    cumbres-hijo y, como versión, la del tema (wp_get_theme()->get( 'Version' )).
