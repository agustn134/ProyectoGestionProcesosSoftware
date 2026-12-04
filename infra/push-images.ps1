# Construye las dos imagenes en tu PC (requiere Docker Desktop encendido) y las sube a ECR.
# Usa la sesion de `aws login`; no guarda ninguna credencial permanente.
# Fuente: .tools\publicacion (copia del repositorio de GitHub, la misma que construye Render).
#
# Nota: el almacen de credenciales de Windows no acepta los tokens largos de ECR
# ("El fragmento ha recibido datos incorrectos"), asi que se usa una configuracion temporal de Docker
# sin ese almacen. El token (valido 12 h) solo vive en esa carpeta temporal, que se borra al terminar.
$ErrorActionPreference = "Stop"
$repo = Resolve-Path "$PSScriptRoot\.."
$src  = Join-Path $repo ".tools\publicacion"
foreach ($d in "Ejercicio5Cliente","Ejercicio5MyAPIGestor") {
    if (-not (Test-Path "$src\$d\Dockerfile")) { throw "No se encontro $src\$d\Dockerfile" }
}
$region  = "us-east-2"
$account = (aws sts get-caller-identity --query Account --output text).Trim()
$reg     = "$account.dkr.ecr.$region.amazonaws.com"
$tag     = if ($args.Count -gt 0) { $args[0] } else { "latest" }

# Copia de la configuracion de Docker (conserva el contexto de Docker Desktop) sin credsStore.
$cfg = Join-Path $env:TEMP "admin-proyectos-docker-config"
if (Test-Path $cfg) { Remove-Item $cfg -Recurse -Force }
$origCfg = $env:DOCKER_CONFIG
if (Test-Path "$HOME\.docker") { Copy-Item "$HOME\.docker" $cfg -Recurse } else { New-Item -ItemType Directory $cfg | Out-Null }
$cfgFile = Join-Path $cfg "config.json"
$j = if (Test-Path $cfgFile) { Get-Content $cfgFile -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
foreach ($p in "credsStore","credHelpers") { if ($j.PSObject.Properties[$p]) { $j.PSObject.Properties.Remove($p) } }
# Sin ninguna entrada en "auths", Docker en Windows activa por su cuenta el almacen de credenciales.
# Una entrada de relleno lo evita y obliga a usar este archivo temporal.
$j | Add-Member -NotePropertyName auths -NotePropertyValue ([pscustomobject]@{ "relleno.invalid" = [pscustomobject]@{} }) -Force
[IO.File]::WriteAllText($cfgFile, ($j | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding($false)))
$env:DOCKER_CONFIG = $cfg

try {
    # Se usa cmd /c para el pipe: el de Windows PowerShell 5.1 agrega caracteres extra al token.
    cmd /c "aws ecr get-login-password --region $region | docker login --username AWS --password-stdin $reg"
    if ($LASTEXITCODE -ne 0) { throw "Fallo el inicio de sesion en ECR" }

    foreach ($d in @{n="ejercicio5cliente";f="Ejercicio5Cliente"}, @{n="ejercicio5myapigestor";f="Ejercicio5MyAPIGestor"}) {
        $image = "$reg/admin-proyectos/$($d.n):$tag"
        docker build -t $image "$src\$($d.f)"
        if ($LASTEXITCODE -ne 0) { throw "Fallo la construccion de $($d.n)" }
        docker push $image
        if ($LASTEXITCODE -ne 0) { throw "Fallo el push de $($d.n)" }
    }
    Write-Host "Imagenes publicadas en ECR con la etiqueta $tag"
}
finally {
    $env:DOCKER_CONFIG = $origCfg
    Remove-Item $cfg -Recurse -Force -ErrorAction SilentlyContinue
}
