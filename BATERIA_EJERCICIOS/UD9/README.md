# Batería UD9 · El espacio de trabajo de la junta del Club Las Cumbres (Nextcloud + Keycloak)

Batería **opcional** de la UD9 de IAW: no se entrega y no cuenta para la nota. Las explicaciones y las pistas están en la
página de la batería, en la web de la asignatura («🏋️ Practicar»).

## Antes de empezar

Solo necesitas **Docker** (el de la práctica 1) y unos **2 GB de memoria libres** (Nextcloud y Keycloak son grandes).

```bash
unzip kit-iaw-bateria-ud9.zip
cd iaw-bateria-ud9
./bateria.sh arrancar        # la 1.ª vez, unos minutos (las imágenes de la UD9; si ya las tienes, no se descargan)
./bateria.sh comprobar       # al principio, solo los ejemplos 👀 en verde: 2 de 30
code .
```

| Orden | Para qué |
|---|---|
| `./bateria.sh arrancar` | Levanta todo: https://nube.localhost:8455 (Nextcloud) y https://sso.localhost:8455 (Keycloak) |
| `./bateria.sh comprobar [N]` | Comprueba todo, o solo el bloque N con más pistas |
| `./bateria.sh recargar` | Aplica `servidor/nginx/espacio.conf` |
| `./bateria.sh sql` | Aplica `sql/bloque2.sql` como root |
| `./bateria.sh nube` · `cuentas` | Lanza tu `trabajo/nube.sh` (en Nextcloud) · tu `trabajo/cuentas.sh` (en Keycloak) |
| `./bateria.sh occ …` · `kc …` | Una orden de `occ` o de `kcadm.sh`, para probar o mirar |
| `./bateria.sh logs` | El log de Nextcloud y el de errores de Nginx |
| `./bateria.sh parar` · `desde-cero` | Lo apaga todo · todo como al principio (tus ficheros se quedan) |

El certificado es de la **CA de pruebas** (`certs/ca.crt`): acepta el aviso del navegador o importa esa CA en él.
Consola de Keycloak: https://sso.localhost:8455/admin (`admin` / `Admin-Sso-2026`).

## Qué tocas tú

| Bloque | Dónde |
|---|---|
| 1 · Un Nginx delante de los dos | `servidor/nginx/espacio.conf` y `predicciones.txt` |
| 2 · Instalar Nextcloud | `sql/bloque2.sql` y `trabajo/nube.sh` |
| 3 · Apps y ajustes | `trabajo/nube.sh` |
| 4 · Las cuentas del club en Keycloak | `trabajo/cuentas.sh` |
| 5 · Conectar Nextcloud con Keycloak | `trabajo/cuentas.sh` y `trabajo/nube.sh` |
| 6 · Integrador: un solo login | Nada nuevo: lo prueba el comprobador |
| ✍️ | `respuestas.md` |
