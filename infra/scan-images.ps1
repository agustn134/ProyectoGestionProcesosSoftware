# Escanea con Trivy las imagenes que publico push-images.ps1 (la imagen incluye el sistema operativo base).
# Requiere Docker Desktop encendido y haber ejecutado antes push-images.ps1 (las imagenes quedan en tu PC).
# Uso (desde la carpeta infra):  .\scan-images.ps1 [etiqueta]
# Los reportes quedan en infra\evidencias\trivy-imagenes\ (JSON y tabla). No bloquea: solo informa.
$ErrorActionPreference = "Continue"
$tag = if ($args.Count -gt 0) { $args[0] } else { "latest" }
$account = (aws sts get-caller-identity --query Account --output text).Trim()
$reg = "$account.dkr.ecr.us-east-2.amazonaws.com"
$trivy = "aquasec/trivy:0.70.0"

# Carpeta temporal en C: (Docker Desktop no siempre puede montar unidades de red como Z:).
$work = Join-Path $env:TEMP "admin-proyectos-trivy"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory $work | Out-Null

$failed = @()
foreach ($n in "ejercicio5cliente", "ejercicio5myapigestor") {
    $image = "$reg/admin-proyectos/${n}:$tag"
    Write-Host "Escaneando $image ..."
    foreach ($f in @(@{fmt="json"; ext="json"}, @{fmt="table"; ext="txt"})) {
        docker run --rm -v //var/run/docker.sock:/var/run/docker.sock -v "${work}:/out" -v trivy-cache:/root/.cache `
          $trivy image --timeout 15m --quiet --severity HIGH,CRITICAL --format $($f.fmt) --output "/out/trivy-$n.$($f.ext)" $image
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERROR: fallo el escaneo de $image ($($f.fmt)), salida $LASTEXITCODE" -ForegroundColor Red
            $failed += "$n ($($f.fmt))"
        }
    }
}
$dest = Join-Path $PSScriptRoot "evidencias\trivy-imagenes"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item "$work\*" $dest -Force
Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Reportes en $dest"
Get-ChildItem $dest | Select-Object Name, Length

if ($failed.Count -gt 0) {
    Write-Host "ATENCION: los siguientes escaneos fallaron y sus reportes pueden ser parciales o faltar: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
