# Ejecuta la prueba de carga con k6 en Docker (no requiere instalar k6).
# Uso (desde la carpeta infra):  .\perf\run-k6.ps1
param([string]$BaseUrl = "http://77.112.49.81:8080")
$dir = $PSScriptRoot
$res = Join-Path $dir "resultados"
New-Item -ItemType Directory -Force -Path $res | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

# Docker escribe el progreso de descarga en stderr: no debe tratarse como error.
$ErrorActionPreference = "Continue"
Write-Host "Descargando/verificando la imagen grafana/k6 (la primera vez tarda un poco)..."
docker pull grafana/k6:latest 2>&1 | Out-Host
if ($LASTEXITCODE -ne 0) { Write-Host "No se pudo descargar la imagen. Revisa que Docker Desktop este encendido."; exit 1 }

Write-Host "Inicio: $(Get-Date -Format s)  (hora local; anota para ubicar los paneles de Grafana)"
docker run --rm -i -v "${dir}:/work" -w /work grafana/k6:latest run `
  -e BASE_URL=$BaseUrl `
  --summary-export="/work/resultados/resumen-$stamp.json" `
  /work/k6-carga.js 2>&1 | Tee-Object -FilePath (Join-Path $res "salida-$stamp.txt")
Write-Host "Fin: $(Get-Date -Format s)"
