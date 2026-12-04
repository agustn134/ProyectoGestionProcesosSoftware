# Jenkins reproducible para la Parte 2

Desde la raíz del repositorio:

    docker build -t admin-proyectos-jenkins:parte2-java21 ci

La imagen conserva Jenkins 2.541.3, JDK 21 y las instalaciones JDK21 y Maven3 (3.9.9). Incluye Python 3, OSV-Scanner 2.7.0 y Gitleaks 8.30.1 para ejecutar los análisis sin montar el socket Docker en Jenkins.

Mantener el volumen jenkins_home, publicar únicamente 127.0.0.1:8090:8080 y conectar Jenkins a calidad-ci para acceder a SonarQube. No ejecutar dos controladores simultáneamente sobre el mismo volumen. Los secretos permanecen en Jenkins Credentials: sonar-token y ci-db.

## Base de CI
Crear la red calidad-practica3 y una MariaDB independiente mediante compose.ci.yaml, definiendo CI_DB_PASSWORD y CI_DB_ROOT_PASSWORD fuera de Git. Conectar también Jenkins a esa red. El contenedor no publica puertos y utiliza datos efímeros en tmpfs; no comparte el volumen ni las credenciales de la base de trabajo.

La credencial ci-db es Username with password: usuario ci_runner y contraseña correspondiente al contenedor CI. Su permiso se limita a ci_gestor. El módulo db-tests rechaza otra URL/usuario antes de reconstruir el esquema.

## Tres pipelines
- Frontend: Ejercicio5Cliente/Jenkinsfile.
- Backend: Ejercicio5MyAPIGestor/Jenkinsfile.
- Base de datos: db/Jenkinsfile.

Los tres trabajos se configuran desde SCM con la rama featured/parte-2. Los trabajos de la Parte 1 conservan main.

## Qué analiza cada herramienta
- SonarQube revisa código Java y pruebas; target, reportes de prácticas y ci-reports quedan fuera del análisis como código fuente. XML JaCoCo y bytecode de target se leen como insumos. sonar_gate.py espera procesamiento, verifica el commit y exige Quality Gate OK y cero vulnerabilidades reportadas.
- Maven/CycloneDX 2.9.1 resuelve el inventario de dependencias, incluidas las de prueba. OSV recibe solo ese SBOM; no recorre target ni POM históricos. No se declara limpio un inventario vacío ni un error de red.
- Gitleaks revisa el estado actual del módulo con todas sus fuentes y reglas predeterminadas. Redacta las coincidencias, excluye outputs generados y falla si encuentra un secreto. No representa un escaneo del historial Git.
- scan_source.py añade tres reglas explícitas para comparaciones null inseguras, contraseñas predeterminadas y SQL global. Complementa las herramientas anteriores; no es un SAST completo.

Los reportes quedan en ci-reports/<módulo>/ y en los artefactos de Jenkins. No se convierten errores en resultados limpios ni se suprimen vulnerabilidades para aprobar.

OSV conserva dos avisos de Spring por servicio, con revisión contextual limitada y vencimiento; el resultado es PASS_WITH_CONTEXTUAL_EXCEPTIONS. Consultar [el documento técnico](../practica-3/parte-2/DOCUMENTO_TECNICO.md) y los JSON completos; no se presentan como cero avisos ni bibliotecas corregidas.

Configuración para el equipo de la práctica: un ejecutor, MAVEN_OPTS=-Xmx512m y JAVA_TOOL_OPTIONS=-Xmx768m por job. Los trabajos esperan su turno; no se reduce la suite ni el umbral de cobertura.

## Parte 3: seguridad ampliada y despliegue desde Jenkins

La imagen de Jenkins incorpora ahora Semgrep 1.188.0, Trivy 0.70.0 y Ansible (ansible-core 2.17) además de OSV-Scanner y Gitleaks. Sigue sin montar el socket de Docker y sin recibir credenciales de AWS.

Etapas nuevas en los pipelines del cliente y de la API, después de la revisión de fuente, dependencias y secretos:
- SAST con Semgrep (ci/semgrep_scan.sh): reglas p/java y p/owasp-top-ten sobre el código fuente del módulo. Bloquean los hallazgos de severidad ERROR; WARNING e INFO quedan en semgrep-summary.json. Un análisis que no revisa ningún archivo no se declara limpio.
- Trivy (ci/trivy_scan.sh): vulnerabilidades HIGH y CRITICAL del mismo SBOM CycloneDX que usa OSV, y configuración del Dockerfile. Las vulnerabilidades que OSV ya revisó en contexto (las dos de Spring, con vencimiento el 7 de diciembre de 2026) se conservan como revisadas; cualquier otra bloquea. Las excepciones de configuración deben declararse con justificación y vencimiento en ci/trivy-waivers.json y siguen visibles en el reporte.
- Gitleaks ya se ejecutaba dentro de security_scan.sh desde la Parte 2.

Pipeline de despliegue (infra/Jenkinsfile, trabajo aparte y manual): Gitleaks sobre infra, Trivy sobre la IaC de Terraform (los hallazgos se reportan y marcan la etapa como inestable), validación del playbook y despliegue con Ansible por SSH a la instancia EC2, y prueba de humo del cliente y de la API. Requiere la credencial ec2-ssh (SSH Username with private key, usuario ubuntu). Las imágenes se publican antes en ECR con infra\push-images.ps1 desde el equipo del administrador, porque la sesión de AWS vive allí.

Escaneo de imágenes: infra\scan-images.ps1 ejecuta Trivy sobre las imágenes construidas por push-images.ps1 y guarda JSON y tabla en infra\evidencias\trivy-imagenes\.

Reconstruir y reemplazar el controlador (mismo volumen jenkins_home):

    docker build -t admin-proyectos-jenkins:parte3 ci
    docker stop jenkins
    docker rename jenkins jenkins-parte2-respaldo
    docker run -d --name jenkins --restart unless-stopped -p 127.0.0.1:8090:8080 -v jenkins_home:/var/jenkins_home --network calidad-ci admin-proyectos-jenkins:parte3
    docker network connect calidad-practica3 jenkins
