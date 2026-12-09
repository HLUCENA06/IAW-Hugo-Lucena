#!/usr/bin/env bash
# club.sh — La cuenta de AWS del club, escrita. Se lanza en «cli»:  ./bateria.sh club ORDEN
#   quien [perfil] · cuenta · crear · inventario · limpiar
# Como montar.sh en la UD8: se tiene que poder lanzar LAS VECES QUE HAGA FALTA. Lo que ya está, lo deja.
# Funciona igual en el Learner Lab (quitando AWS_ENDPOINT_URL), salvo lo de IAM, que allí está cerrado.
set -euo pipefail
cd /trabajo
BUCKET=cumbres-fotos
AULA=203.0.113.0/24
existe() { "$@" >/dev/null 2>&1; }
perfil() {
    grep -q "^\[$1\]" .aws/credentials 2>/dev/null && aws --profile "$1" sts get-caller-identity >/dev/null 2>&1 && return
    read -r id secreto < <(aws iam create-access-key --user-name "$1" --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
    printf '[%s]\naws_access_key_id = %s\naws_secret_access_key = %s\n' "$1" "$id" "$secreto" >> .aws/credentials
    grep -q "^\[profile $1\]" .aws/config || printf '[profile %s]\nregion = us-east-1\noutput = table\n' "$1" >> .aws/config
}

quien() {          # 👀 1.1 · ¿quién soy? Solo el ARN, para usarlo en otro script:  ./bateria.sh club quien tesoreria
    aws --profile "${1:-admin}" sts get-caller-identity --query Arn --output text
}
cuenta() {         # ✍️ 1.2 · SOLO el número de la cuenta (12 cifras), sin nada más
    echo "✘ cuenta: sin hacer" >&2; exit 1
}

crear() {
    echo "— IAM —"
    # 👀 2.1 · El grupo junta, con la política de AWS que le toca. Primero se pregunta si existe.
    existe aws iam get-group --group-name junta || aws iam create-group --group-name junta >/dev/null
    aws iam attach-group-policy --group-name junta --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

    # ✍️ 2.2 · Los grupos web (AmazonEC2FullAccess) y fotos (la política propia del 3.1)

    # ✍️ 3.1 · La política FotosClub, desde politicas/fotos.json (si no existe), y asignada al grupo fotos.
    #    Su ARN: arn:aws:iam::NÚMERO-DE-LA-CUENTA:policy/FotosClub  (el número te lo da tu función cuenta)

    # ✍️ 2.3 y 2.6 · Las personas, cada una en su grupo, con la etiqueta Departamento=<su grupo> y contraseña de
    #    consola que tienen que cambiar al entrar: presidencia (junta), webmaster (web) y tesoreria (fotos)

    # ✍️ 2.4 · La política de contraseñas de la cuenta: 12 caracteres, mayúsculas, minúsculas, números y símbolos, que
    #    cada uno pueda cambiar la suya, caducan a los 90 días y no se pueden repetir las 5 últimas

    # ✍️ 2.5 · presidencia (todos los permisos) con doble factor: un MFA virtual (el QR, en mfa-presidencia.png) y
    #    activarlo con dos códigos (aquí, cualquiera: 123456 y 654321)

    # ✍️ 3.3 · Una clave y un perfil para webmaster y otro para tesoreria (la función perfil ya está hecha)

    echo "— S3 —"
    # ✍️ 4.1 a 4.3 · El bucket cumbres-fotos (si no existe): con versiones, sin nada público y con las etiquetas
    #    Proyecto=club y Responsable=tesoreria

    echo "— EC2 —"
    # ✍️ 5.1 · El security group web-club (si no existe): 80 y 443 para todo el mundo y 22 solo desde el aula ($AULA)

    # ✍️ 5.2 · La llave «club» (si no existe), guardada en club.pem con permisos 400

    # ✍️ 5.3 a 5.5 · La instancia web-club (si no hay ninguna): la lanza WEBMASTER con su perfil, Amazon Linux 2023,
    #    t3.micro, con la llave club y el security group web-club, y las etiquetas Name, Proyecto y Responsable

    echo "✔ Cuenta del club al día"
}

inventario() {     # ✍️ 6.1 · inventario.csv (tipo,nombre,id,estado,responsable) de las instancias, el security group y
                   #    los buckets; y tesoreria lo sube a s3://cumbres-fotos/inventario/inventario.csv
    echo "✘ inventario: sin hacer" >&2; exit 1
}

limpiar() {        # ✍️ 6.3 · Lo que no tiene dueño, alguien lo paga: termina las instancias sin la etiqueta Responsable
    echo "✘ limpiar: sin hacer" >&2; exit 1
}

case "${1:-}" in
    quien) quien "${2:-admin}" ;;
    cuenta) cuenta ;;
    crear) crear ;;
    inventario) inventario ;;
    limpiar) limpiar ;;
    *) echo "Uso: $0 quien [perfil] | cuenta | crear | inventario | limpiar" >&2; exit 1 ;;
esac
