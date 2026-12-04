FROM ghcr.io/google/osv-scanner:v2.7.0 AS osv
FROM ghcr.io/gitleaks/gitleaks:v8.30.1 AS gitleaks
FROM aquasec/trivy:0.70.0 AS trivy
FROM jenkins/jenkins:2.541.3-jdk21
USER root
# Python con Semgrep (SAST) y Ansible (despliegue por SSH) en un entorno aislado; cliente SSH para Ansible.
RUN apt-get update && apt-get install -y --no-install-recommends python3 python3-venv openssh-client \
    && python3 -m venv /opt/ci-venv \
    && /opt/ci-venv/bin/pip install --no-cache-dir semgrep==1.188.0 "ansible-core==2.17.*" \
    && /opt/ci-venv/bin/ansible-galaxy collection install community.docker -p /opt/ansible-collections \
    && rm -rf /var/lib/apt/lists/*
ENV PATH="/opt/ci-venv/bin:${PATH}" ANSIBLE_COLLECTIONS_PATH=/opt/ansible-collections
COPY --from=osv /osv-scanner /usr/local/bin/osv-scanner
COPY --from=gitleaks /usr/bin/gitleaks /usr/local/bin/gitleaks
COPY --from=trivy /usr/local/bin/trivy /usr/local/bin/trivy
RUN chown -R jenkins:jenkins /opt/ansible-collections
USER jenkins
COPY --chown=jenkins:jenkins java21-tools.groovy /usr/share/jenkins/ref/init.groovy.d/java21-tools.groovy
