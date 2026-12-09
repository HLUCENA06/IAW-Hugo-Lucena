#!/usr/bin/env bash
# Comprobador de la batería UD10 (la cuenta de AWS del Club Las Cumbres, en el simulador). ./bateria.sh comprobar [N]
# Mira la cuenta como el administrador (perfil admin) y prueba lo que cada persona PUEDE y NO PUEDE hacer con su
# propio perfil. Los bloques 1 y 6 lanzan TU club.sh. No da la solución: dice qué falla, qué ha salido y por qué suele ser.
set -u
cd "$(dirname "$0")/.."
SOLO=${1:-}
BK=cumbres-fotos
CTA=123456789012
V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; G=$'\e[90m'; X=$'\e[0m'; B=$'\e[1m'

aws()  { docker compose exec -T cli aws "$@" 2>/dev/null | tr -d '\r'; }
como() { local p=$1; shift; docker compose exec -T cli aws --profile "$p" "$@" >/dev/null 2>&1; }      # ¿le deja?
club() { docker compose exec -T cli timeout 300 bash /trabajo/club.sh "$@" 2>&1 | tr -d '\r'; }

docker compose ps --status running -q aws 2>/dev/null | grep -q . || { echo "${R}✘ La batería no está arrancada.${X} Primero: ${B}./bateria.sh arrancar${X}"; exit 1; }
[ "$(aws sts get-caller-identity --query Arn --output text)" = "arn:aws:iam::$CTA:user/administrador" ] ||
    { echo "${R}✘ El perfil admin no funciona${X} (¿se ha parado el simulador?). ${B}./bateria.sh desde-cero${X} la rehace con tu club.sh."; exit 1; }

ok=0; total=0; bok=0; btot=0; primero_dado=0; MSG=""; TRAMPA=""
declare -A EMPEZAR=(
  [1.2]="Como el ejemplo 👀 de quien: aws sts get-caller-identity, pero con --query Account (apartado 3.2 de la UD10)."
  [2.2]="Como el ejemplo 👀 de junta: existe aws iam get-group … || aws iam create-group …, y aws iam attach-group-policy (apartado 4.1)."
  [2.3]="Un bucle con las tres personas: create-user (si no existe), add-user-to-group y create-login-profile --password-reset-required (apartado 4.2)."
  [2.4]="aws iam update-account-password-policy --minimum-password-length 12 --require-symbols … (apartado 4.3)."
  [2.5]="create-virtual-mfa-device --outfile … --bootstrap-method QRCodePNG y enable-mfa-device con dos códigos (apartado 7). Solo si aún no tiene uno."
  [2.6]="En create-user: --tags Key=Departamento,Value=<su grupo>."
  [3.1]="Rellena politicas/fotos.json y en club.sh: aws iam create-policy --policy-name FotosClub --policy-document file://politicas/fotos.json, y attach-group-policy al grupo fotos (apartado 8)."
  [3.2]="Nada de \"Resource\": \"*\" ni de \"s3:*\": solo el bucket cumbres-fotos y lo que hace falta."
  [3.3]="perfil webmaster; perfil tesoreria (la función ya está en club.sh)."
  [3.4]="Sale solo con el 3.1 bien y tesoreria en el grupo fotos. Pruébalo: ./bateria.sh aws --profile tesoreria s3 ls s3://cumbres-fotos/"
  [3.5]="Sale solo con webmaster en el grupo web. Pruébalo: ./bateria.sh aws --profile webmaster ec2 describe-instances"
  [4.1]="aws s3api create-bucket --bucket cumbres-fotos (si no existe: head-bucket) y put-bucket-versioning … Status=Enabled (apartado 9)."
  [4.2]="aws s3api put-public-access-block --bucket … --public-access-block-configuration BlockPublicAcls=true,…"
  [4.3]="aws s3api put-bucket-tagging --bucket … --tagging 'TagSet=[{Key=Proyecto,Value=club},{Key=Responsable,Value=tesoreria}]'"
  [5.1]="create-security-group --group-name web-club … y authorize-security-group-ingress con 80, 443 y 22 (este, solo desde \$AULA). Apartado 10.1."
  [5.2]="aws ec2 create-key-pair --key-name club --query KeyMaterial --output text > club.pem y chmod 400 club.pem (apartado 10.2)."
  [5.3]="aws --profile webmaster ec2 run-instances --image-id … --instance-type t3.micro --key-name club --security-group-ids … --tag-specifications … (apartado 10.2)."
  [6.1]="Como inventario.csv en el laboratorio de la UD10: describe-instances, describe-security-groups y list-buckets, y aws --profile tesoreria s3 cp …"
  [6.2]="Lo lanza el comprobador: club.sh crear otra vez. Mira la primera línea con «error» que sale."
  [6.3]="describe-instances con --query para las que no tienen Responsable, y terminate-instances (apartado 12)."
)

bloque() { cierre_bloque; ACTUAL=$1; if [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; then echo; echo "${B}Bloque $1 · $2${X}"; fi; }
cierre_bloque() {
    if [ -n "${ACTUAL:-}" ] && { [ -z "$SOLO" ] || [ "$SOLO" = "$ACTUAL" ]; }; then echo "  ${G}— bloque $ACTUAL: $bok de $btot${X}"; fi
    bok=0; btot=0; ACTUAL=""
}
check() {
    local id=$1 tipo=$2 nombre=$3; shift 3
    [ -n "$SOLO" ] && [ "$SOLO" != "$ACTUAL" ] && return 0
    total=$((total+1)); btot=$((btot+1)); MSG=""; TRAMPA=""
    if "$@"; then ok=$((ok+1)); bok=$((bok+1)); printf '  %s✔%s %-4s %s %s\n' "$V" "$X" "$id" "$tipo" "$nombre"
    else
        printf '  %s✘%s %-4s %s %s\n' "$R" "$X" "$id" "$tipo" "$nombre"
        [ -n "$MSG" ] && printf '         %s\n' "$MSG"
        [ -n "$TRAMPA" ] && printf '         %s⚠️  Error típico: %s%s\n' "$A" "$TRAMPA" "$X"
        if [ -n "${EMPEZAR[$id]:-}" ] && { [ -n "$SOLO" ] || [ "$primero_dado" = 0 ]; }; then
            printf '         %s💡 Para empezar: %s%s\n' "$A" "${EMPEZAR[$id]}" "$X"; [ -z "$SOLO" ] && primero_dado=1
        fi
    fi
}
pred() {
    local id=$1 esperado=$2 porque=$3 resp norm
    resp=$(sed -n "s/^${id//./\\.}[[:space:]]*=[[:space:]]*//p" predicciones.txt 2>/dev/null | head -1 | tr -d '\r')
    norm=$(tr '[:upper:]' '[:lower:]' <<<"$resp" | tr -d " '\"." | sed 's/^sí$/si/'); [ "$esperado" = sí ] && esperado=si
    [ -n "$norm" ] || { MSG="Sin contestar: escribe tu respuesta en predicciones.txt, después de «$id =»."; return 1; }
    if [ "$norm" = "$esperado" ]; then [ -n "$SOLO" ] && MSG_OK="$porque"; return 0; fi
    MSG="Has puesto «$resp»: no es eso."; [ -n "$SOLO" ] && MSG="$MSG $porque"; return 1
}
check_pred() { MSG_OK=""; check "$1" "🔮" "$2" pred "$1" "$3" "$4"; [ -n "$MSG_OK" ] && printf '         %s%s%s\n' "$G" "$MSG_OK" "$X"; return 0; }
sin_hacer() { grep -q 'sin hacer' <<<"$1" && MSG="Todavía pone «sin hacer»: es un hueco ✍️ de trabajo/club.sh."; }
pol() { aws iam list-attached-group-policies --group-name "$1" --query 'AttachedPolicies[].PolicyName' --output text; }

# ═════════════ Bloque 1 · ¿Quién soy? ═════════════
b1_quien() { local s; s=$(club quien); MSG="club.sh quien ha dicho: $s"; [ "$s" = "arn:aws:iam::$CTA:user/administrador" ]; }
b1_cuenta() {
    local s; s=$(club cuenta); sin_hacer "$s" && return 1
    MSG="club.sh cuenta ha dicho: «$(tr '\n' ' ' <<<"$s" | cut -c1-120)»"
    [ "$s" = "$CTA" ] && return 0
    grep -qE "$CTA|GetCallerIdentity" <<<"$s" && TRAMPA="Solo el número: con --output text, sin la tabla (la salida por defecto del perfil es table)."
    return 1
}

bloque 1 "¿Quién soy? La CLI y los perfiles"
check 1.1 "👀" "club.sh quien: el ARN del perfil, solo eso" b1_quien
check 1.2 "✍️" "club.sh cuenta: solo el número de la cuenta" b1_cuenta
check_pred 1.a "¿Un perfil que no existe usa el de admin?" no "No: «The config profile (nadie) could not be found» y no hace nada. Mejor así: nunca harías algo como otra persona sin darte cuenta."
check_pred 1.b "¿Hay que crear los usuarios en cada región?" no "No: IAM es global, de la cuenta entera. S3 y EC2 sí van por regiones (aquí, us-east-1, la del Learner Lab)."
cierre_bloque

# ═════════════ Bloque 2 · IAM: grupos y personas ═════════════
b2_junta() { [ "$(pol junta)" = AdministratorAccess ]; }
b2_grupos() {
    local w f; w=$(pol web); f=$(aws iam get-group --group-name fotos --query Group.GroupName --output text)
    MSG="web: ${w:-sin política} · fotos: ${f:-no existe}"
    [ "$w" = AmazonEC2FullAccess ] && [ "$f" = fotos ]
}
b2_personas() {
    local u g f="" n
    for u in presidencia:junta webmaster:web tesoreria:fotos; do
        g=$(aws iam list-groups-for-user --user-name "${u%%:*}" --query 'Groups[].GroupName' --output text)
        [ "$g" = "${u##*:}" ] || { f="$f ${u%%:*}(grupo:${g:-ninguno})"; continue; }
        aws iam get-login-profile --user-name "${u%%:*}" --query LoginProfile.UserName --output text | grep -q . || f="$f ${u%%:*}(sin contraseña de consola)"
        [ -z "$(aws iam list-attached-user-policies --user-name "${u%%:*}" --query 'AttachedPolicies[]' --output text)$(aws iam list-user-policies --user-name "${u%%:*}" --query 'PolicyNames[]' --output text)" ] ||
            { f="$f ${u%%:*}(permisos sueltos)"; TRAMPA="Los permisos, al GRUPO, nunca a la persona: si cambia de puesto, se cambia de grupo y ya."; }
    done
    n=$(aws iam list-users --query 'length(Users)' --output text)
    MSG="Fallan:${f:- nada} · usuarios en la cuenta: $n (administrador + 3)"
    [ -z "$f" ] && [ "$n" = 4 ]
}
b2_contrasenas() {
    local j; j=$(aws iam get-account-password-policy --output json | tr -d ' \n')
    [ -n "$j" ] || { MSG="La cuenta no tiene política de contraseñas."; return 1; }
    local f=""
    [ "$(grep -o '"MinimumPasswordLength":[0-9]*' <<<"$j" | cut -d: -f2)" -ge 12 ] 2>/dev/null || f="$f longitud"
    for k in RequireSymbols RequireNumbers RequireUppercaseCharacters RequireLowercaseCharacters AllowUsersToChangePassword; do grep -q "\"$k\":true" <<<"$j" || f="$f $k"; done
    grep -q '"MaxPasswordAge":90' <<<"$j" || f="$f MaxPasswordAge"; grep -q '"PasswordReusePrevention":5' <<<"$j" || f="$f PasswordReusePrevention"
    MSG="Falta:${f:- nada}"; [ -z "$f" ]
}
b2_mfa() { local m; m=$(aws iam list-mfa-devices --user-name presidencia --query 'MFADevices[].SerialNumber' --output text); MSG="MFA de presidencia: ${m:-ninguno}"; [ -n "$m" ]; }
b2_etiquetas() {
    local u t f=""
    for u in presidencia:junta webmaster:web tesoreria:fotos; do
        t=$(aws iam list-user-tags --user-name "${u%%:*}" --query 'Tags[?Key==`Departamento`]|[0].Value' --output text)
        [ "$t" = "${u##*:}" ] || f="$f ${u%%:*}(${t:-sin etiqueta})"
    done
    MSG="Fallan:${f:- nada}"; [ -z "$f" ]
}

bloque 2 "IAM: grupos y personas"
check 2.1 "👀" "El grupo junta, con AdministratorAccess" b2_junta
check 2.2 "✍️" "Los grupos web (AmazonEC2FullAccess) y fotos" b2_grupos
check 2.3 "✍️" "presidencia, webmaster y tesoreria en su grupo, con contraseña de consola y sin permisos sueltos" b2_personas
check 2.4 "✍️" "La política de contraseñas de la cuenta" b2_contrasenas
check 2.5 "✍️" "presidencia (todos los permisos) con doble factor" b2_mfa
check 2.6 "✍️" "Cada persona con su etiqueta Departamento" b2_etiquetas
check_pred 2.a "¿Funciona AdministratorAccess puesto a la persona?" sí "Sí, funciona… y es justo lo que no se hace: los permisos sueltos no se ven al mirar los grupos y se olvidan cuando la persona cambia de puesto."
cierre_bloque

# ═════════════ Bloque 3 · Una política propia: permisos justos ═════════════
ARNP="arn:aws:iam::$CTA:policy/FotosClub"
doc() { local v; v=$(aws iam get-policy --policy-arn "$ARNP" --query Policy.DefaultVersionId --output text); aws iam get-policy-version --policy-arn "$ARNP" --version-id "$v" --query PolicyVersion.Document --output json | tr -d ' \n'; }
b3_politica() {
    aws iam get-policy --policy-arn "$ARNP" >/dev/null 2>&1 || { MSG="No existe la política FotosClub."; grep -q '✍️' trabajo/politicas/fotos.json && MSG="$MSG politicas/fotos.json aún tiene huecos ✍️."; return 1; }
    MSG="Políticas del grupo fotos: $(pol fotos)"; [ "$(pol fotos)" = FotosClub ]
}
b3_justa() {
    aws iam get-policy --policy-arn "$ARNP" >/dev/null 2>&1 || return 1
    local d; d=$(doc)
    grep -q '"Resource":"\*"' <<<"$d" && { MSG="Tiene \"Resource\": \"*\"."; TRAMPA="\"*\" es TODA la cuenta: cualquier bucket. Solo el de las fotos."; return 1; }
    grep -q '"s3:\*"' <<<"$d" && { MSG="Tiene \"s3:*\"."; TRAMPA="s3:* incluye borrar el bucket y cambiar quién entra. Solo lo que hace falta."; return 1; }
    grep -q "arn:aws:s3:::$BK/\*" <<<"$d" && grep -q "\"arn:aws:s3:::$BK\"" <<<"$d" || { MSG="No nombra el bucket ($BK) y sus objetos ($BK/*)."; return 1; }
}
b3_perfiles() {
    local w t; w=$(club quien webmaster | tail -n1); t=$(club quien tesoreria | tail -n1)
    MSG="webmaster → $w · tesoreria → $t"
    [ "$w" = "arn:aws:iam::$CTA:user/webmaster" ] && [ "$t" = "arn:aws:iam::$CTA:user/tesoreria" ]
}
b3_tesoreria() {
    docker compose exec -T cli sh -c 'echo prueba > /tmp/prueba-permisos' >/dev/null 2>&1
    local f=""
    como tesoreria s3 cp /tmp/prueba-permisos "s3://$BK/pruebas/tesoreria.txt" || f="$f no-sube-fotos"
    como tesoreria s3 ls "s3://$BK/" || f="$f no-ve-el-bucket"
    como tesoreria s3 mb s3://otro-bucket-de-tesoreria && { f="$f crea-buckets"; aws s3 rb s3://otro-bucket-de-tesoreria >/dev/null; }
    como tesoreria ec2 describe-instances && f="$f ve-EC2"
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}
b3_webmaster() {
    local f=""
    como webmaster ec2 describe-instances || f="$f no-ve-EC2"
    como webmaster s3 ls "s3://$BK/" && f="$f ve-las-fotos"
    como webmaster iam list-users && f="$f ve-los-usuarios"
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}

bloque 3 "Una política propia: permisos justos"
check 3.1 "✍️" "La política FotosClub, asignada al grupo fotos" b3_politica
check 3.2 "✍️" "…y justa: solo el bucket de las fotos y lo que hace falta" b3_justa
check 3.3 "✍️" "Los perfiles de webmaster y tesoreria" b3_perfiles
check 3.4 "✍️" "tesoreria: ve y sube fotos; ni crea buckets ni ve EC2" b3_tesoreria
check 3.5 "✍️" "webmaster: EC2 sí; ni las fotos ni los usuarios" b3_webmaster
check_pred 3.a "¿Sube una foto sin s3:ListBucket?" sí "Sí: subir (PutObject) va sobre el OBJETO (cumbres-fotos/*). Lo que no podría es ver qué hay (ListBucket va sobre el BUCKET). Por eso la política tiene dos bloques con dos Resource distintos."
cierre_bloque

# ═════════════ Bloque 4 · S3: el sitio de las fotos ═════════════
b4_bucket() {
    aws s3api head-bucket --bucket $BK >/dev/null 2>&1 || { MSG="No existe el bucket $BK."; return 1; }
    local v; v=$(aws s3api get-bucket-versioning --bucket $BK --query Status --output text); MSG="Versionado: ${v:-sin activar}"; [ "$v" = Enabled ]
}
b4_publico() {
    aws s3api get-public-access-block --bucket $BK --output json 2>/dev/null | tr -d ' \n' |
        grep -q '"BlockPublicAcls":true,"IgnorePublicAcls":true,"BlockPublicPolicy":true,"RestrictPublicBuckets":true' && return 0
    MSG="El bloqueo del acceso público no está entero (las cuatro opciones a true)."; return 1
}
b4_etiquetas() {
    local p r; p=$(aws s3api get-bucket-tagging --bucket $BK --query 'TagSet[?Key==`Proyecto`]|[0].Value' --output text)
    r=$(aws s3api get-bucket-tagging --bucket $BK --query 'TagSet[?Key==`Responsable`]|[0].Value' --output text)
    MSG="Proyecto=${p:-?} · Responsable=${r:-?}"; [ "$p" = club ] && [ "$r" = tesoreria ]
}

bloque 4 "S3: el sitio de las fotos"
check 4.1 "✍️" "El bucket cumbres-fotos, con versiones" b4_bucket
check 4.2 "✍️" "Nada público" b4_publico
check 4.3 "✍️" "Con sus etiquetas: de qué proyecto y quién responde" b4_etiquetas
check_pred 4.a "Con versiones, ¿se pierde la primera salida.jpg?" no "No: la nueva pasa a ser la actual y la anterior se queda como versión (list-object-versions). Si alguien borra o estropea una foto, se recupera."
cierre_bloque

# ═════════════ Bloque 5 · EC2: el servidor web ═════════════
SGQ='Name=group-name,Values=web-club'
b5_sg() {
    local j a22; j=$(aws ec2 describe-security-groups --filters $SGQ --output json | tr -d ' \n')
    grep -q '"GroupName":"web-club"' <<<"$j" || { MSG="No existe el security group web-club."; return 1; }
    a22=$(aws ec2 describe-security-groups --filters $SGQ --query 'SecurityGroups[0].IpPermissions[?FromPort==`22`][].IpRanges[].CidrIp' --output text)
    MSG="Puertos: $(grep -o '"FromPort":[0-9]*' <<<"$j" | cut -d: -f2 | sort -nu | paste -sd' ') · el 22, desde: ${a22:-nadie}"
    grep -qw 0.0.0.0/0 <<<"$a22" && { TRAMPA="El 22 (SSH) abierto a todo internet: en minutos empiezan a probar contraseñas. Solo desde el aula."; return 1; }
    grep -q '"FromPort":80' <<<"$j" && grep -q '"FromPort":443' <<<"$j" && [ "$a22" = 203.0.113.0/24 ]
}
b5_llave() {
    aws ec2 describe-key-pairs --key-names club >/dev/null 2>&1 || { MSG="No existe la llave club en la cuenta."; return 1; }
    [ -s trabajo/club.pem ] || { MSG="No está trabajo/club.pem."; return 1; }
    local p; p=$(stat -c %a trabajo/club.pem); MSG="club.pem con permisos $p"
    [ "$p" = 400 ] || TRAMPA="ssh no usa una llave que puedan leer otros: chmod 400 club.pem."
    [ "$p" = 400 ] && grep -q 'BEGIN' trabajo/club.pem
}
inst() { aws ec2 describe-instances --filters Name=tag:Name,Values=web-club Name=instance-state-name,Values=pending,running,stopped --query "Reservations[].Instances[].$1" --output text; }
b5_instancia() {
    local n k s r; n=$(inst InstanceId | wc -w); k=$(inst KeyName); s=$(inst 'SecurityGroups[].GroupName'); r=$(inst 'Tags[?Key==`Responsable`].Value[]')
    MSG="Instancias web-club: $n · llave: ${k:-—} · security group: ${s:-—} · responsable: ${r:-—}"
    [ "$n" = 1 ] && [ "$k" = club ] && [ "$s" = web-club ] && [ "$r" = webmaster ]
}
b5_tipo() { local t; t=$(inst InstanceType); MSG="Tipo: ${t:-—}"; [ "$t" = t3.micro ]; }
b5_duenos() {
    local s; s=$(aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopped \
        --query 'Reservations[].Instances[?!not_null(Tags[?Key==`Responsable`]|[0].Value)][].InstanceId' --output text)
    MSG="Instancias sin responsable: ${s:-ninguna}"; [ -z "$s" ] && [ "$(inst InstanceId | wc -w)" -ge 1 ]
}

bloque 5 "EC2: el servidor web del club"
check 5.1 "✍️" "Security group web-club: 80 y 443 abiertos, 22 solo desde el aula" b5_sg
check 5.2 "✍️" "La llave club, guardada con permisos 400" b5_llave
check 5.3 "✍️" "La instancia web-club, con su llave, su cortafuegos y su responsable (webmaster)" b5_instancia
check 5.4 "✍️" "…y del tipo t3.micro" b5_tipo
check 5.5 "✍️" "Ninguna instancia sin responsable" b5_duenos
check_pred 5.a "¿Se puede volver a descargar club.pem?" no "No: AWS da la llave privada UNA vez, al crearla, y no la guarda. Si se pierde, se crea otra y se cambia en el servidor."
cierre_bloque

# ═════════════ Bloque 6 · Integrador: la cuenta, en orden ═════════════
b6_inventario() {
    local s; s=$(club inventario); sin_hacer "$s" && return 1
    [ -n "$(find trabajo/inventario.csv -mmin -2 2>/dev/null)" ] || { MSG="No ha escrito trabajo/inventario.csv. Ha dicho: $(tail -n1 <<<"$s")"; return 1; }
    local f=""
    head -n1 trabajo/inventario.csv | grep -qx 'tipo,nombre,id,estado,responsable' || f="$f cabecera"
    grep -q '^instancia,web-club,i-[^,]*,running,webmaster$' trabajo/inventario.csv || f="$f instancia"
    grep -q '^cortafuegos,web-club,sg-[^,]*,-,webmaster$' trabajo/inventario.csv || f="$f cortafuegos"
    grep -q "^bucket,$BK,$BK,-,tesoreria$" trabajo/inventario.csv || f="$f bucket"
    como tesoreria s3 cp "s3://$BK/inventario/inventario.csv" /tmp/inv.csv || f="$f no-está-en-S3"
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}
cuenta_foto() { echo "$(aws iam list-users --query 'length(Users)' --output text)/$(aws iam list-groups --query 'length(Groups)' --output text)/$(aws iam list-policies --scope Local --query 'length(Policies)' --output text)/$(aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopped --query 'length(Reservations[].Instances[])' --output text)/$(aws ec2 describe-security-groups --filters $SGQ --query 'length(SecurityGroups)' --output text)"; }
b6_otra_vez() {
    local a b s rc; a=$(cuenta_foto)
    case "$a" in 4/3/1/[1-9]*/1) ;; *) MSG="Primero, la cuenta entera (bloques 2 a 5): usuarios/grupos/políticas/instancias/security groups = $a, y tienen que ser 4/3/1/1/1."; return 1 ;; esac
    s=$(docker compose exec -T cli timeout 300 bash /trabajo/club.sh crear 2>&1); rc=$?
    b=$(cuenta_foto)
    MSG="club.sh crear otra vez: código $rc · usuarios/grupos/políticas/instancias/security groups: antes $a, después $b"
    [ "$rc" = 0 ] || MSG="$MSG · se ha parado en: $(grep -iE 'error' <<<"$s" | head -n1 | cut -c1-160)"
    [ "$rc" = 0 ] && [ "$a" = "$b" ]
}
b6_limpiar() {
    local ami id s e w
    ami=$(aws ec2 describe-images --owners amazon --filters 'Name=name,Values=al2023-ami-2023*' Name=architecture,Values=x86_64 --query 'Images[0].ImageId' --output text)
    id=$(aws ec2 run-instances --image-id "$ami" --instance-type t3.micro --count 1 --query 'Instances[0].InstanceId' --output text)
    s=$(club limpiar); sin_hacer "$s" && { aws ec2 terminate-instances --instance-ids "$id" >/dev/null; return 1; }
    e=$(aws ec2 describe-instances --instance-ids "$id" --query 'Reservations[0].Instances[0].State.Name' --output text)
    w=$(inst 'State.Name')
    MSG="Una instancia sin dueño ($id), después de club.sh limpiar: $e · web-club: ${w:-no está}"
    [ "$e" = terminated ] || [ "$e" = shutting-down ] || { aws ec2 terminate-instances --instance-ids "$id" >/dev/null; return 1; }
    [ "$w" = running ] || TRAMPA="limpiar se ha llevado también la web del club: solo las que NO tienen la etiqueta Responsable."
    [ "$w" = running ]
}

bloque 6 "Integrador: la cuenta, en orden"
check 6.1 "✍️" "club.sh inventario: qué hay y de quién es, guardado en el bucket" b6_inventario
check 6.2 "✍️" "club.sh crear, otra vez: sin errores y sin duplicar nada" b6_otra_vez
check 6.3 "✍️" "club.sh limpiar: fuera lo que no tiene dueño (y la web del club se queda)" b6_limpiar
cierre_bloque

echo
if [ -n "$SOLO" ]; then echo "${B}Bloque $SOLO: $ok de $total${X}"
else
    echo "${B}Resultado: $ok de $total${X}  ${G}(los 👀 son ejemplos ya resueltos)${X}"
    [ "$ok" -lt "$total" ] && echo "${G}Para ver un bloque con más detalle: ./bateria.sh comprobar N · Pistas: «🆘 ¿Atascado?» en la página de la batería.${X}"
fi
[ "$ok" -eq "$total" ]
