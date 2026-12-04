#!/bin/sh
# Trivy: vulnerabilidades del SBOM que ya genero security_scan.sh y configuracion del Dockerfile.
# Debe ejecutarse despues de security_scan.sh (necesita ci-reports/<modulo>/bom.json).
set -eu
module="$1"
case "$module" in
  Ejercicio5Cliente|Ejercicio5MyAPIGestor|db-tests) ;;
  *) echo 'Módulo fuera del alcance permitido'; exit 2 ;;
esac
report="$WORKSPACE/ci-reports/$module"
test -s "$report/bom.json" || { echo 'Falta bom.json: ejecute antes security_scan.sh'; exit 2; }
trivy --version > "$report/trivy-version.txt"
# 1) Dependencias: mismo inventario CycloneDX que usa OSV, con otra base de datos de vulnerabilidades.
trivy sbom --timeout 15m --quiet --scanners vuln --severity HIGH,CRITICAL --list-all-pkgs \
  --format json --output "$report/trivy-sbom.json" "$report/bom.json"
# 2) Configuracion del Dockerfile del modulo.
trivy config --timeout 15m --quiet --severity HIGH,CRITICAL --format json --output "$report/trivy-dockerfile.json" "$module"
python3 ci/trivy_gate.py --sbom "$report/trivy-sbom.json" --config "$report/trivy-dockerfile.json" \
  --osv-summary "$report/security-summary.json" --waivers ci/trivy-waivers.json \
  --output "$report/trivy-summary.json" --module "$module"
