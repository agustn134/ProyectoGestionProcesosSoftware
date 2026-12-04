#!/bin/sh
# SAST con Semgrep sobre el codigo fuente de un modulo. Conserva el reporte completo.
set -eu
module="$1"
case "$module" in
  Ejercicio5Cliente|Ejercicio5MyAPIGestor|db-tests) ;;
  *) echo 'Módulo fuera del alcance permitido'; exit 2 ;;
esac
report="$WORKSPACE/ci-reports/$module"
mkdir -p "$report"
semgrep --version > "$report/semgrep-version.txt"
# Reglas publicas de la comunidad (Java y OWASP Top 10). Sin telemetria.
set +e
semgrep scan --config p/java --config p/owasp-top-ten --metrics=off --disable-version-check \
  --exclude target --exclude ci-reports --json --output "$report/semgrep.json" "$module/src"
status=$?
set -e
# Con --error ausente, Semgrep devuelve 0 aunque haya hallazgos; cualquier otro codigo es un fallo del analisis.
if [ "$status" -ne 0 ]; then
  echo "Semgrep no completó el análisis: código $status"
  exit "$status"
fi
python3 ci/semgrep_gate.py --report "$report/semgrep.json" --output "$report/semgrep-summary.json" --module "$module"
