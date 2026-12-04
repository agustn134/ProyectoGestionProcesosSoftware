# Ejecuta el playbook desde un contenedor Docker (Ansible no corre nativo en Windows).
# Uso:  .\run-ansible.ps1            -> setup + deploy
#       .\run-ansible.ps1 setup      -> solo instala Docker en el servidor
#       .\run-ansible.ps1 deploy     -> solo despliega la aplicacion
param([string]$Tags = "setup,deploy")
$ErrorActionPreference = "Stop"
$infra = Resolve-Path "$PSScriptRoot\.."
$repo  = Resolve-Path "$infra\.."
# Si esta terminal no tiene terraform en el PATH, se usa la ruta de instalacion.
$tf = (Get-Command terraform -ErrorAction SilentlyContinue).Source
if (-not $tf) { $tf = "C:\terraform\terraform.exe" }
$ip = (& $tf -chdir="$infra\terraform" output -raw public_ip).Trim()
if (-not $ip) { throw "No se pudo leer la IP desde Terraform" }

# Se prepara una carpeta temporal en C: (Docker Desktop no siempre puede montar unidades de red como Z:).
$work = Join-Path $env:TEMP "admin-proyectos-ansible"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory $work | Out-Null
Copy-Item "$PSScriptRoot\playbook.yml","$PSScriptRoot\ansible.cfg" $work
Copy-Item "$infra\compose.aws.yaml" $work
Copy-Item "$repo\db\schema.sql" $work
Copy-Item "$infra\monitoring" (Join-Path $work "monitoring") -Recurse
Copy-Item "$HOME\.ssh\admin-proyectos" (Join-Path $work "key")

try {
    docker build -t admin-proyectos-ansible $PSScriptRoot
    docker run --rm -e ANSIBLE_HOST_KEY_CHECKING=False -e ANSIBLE_PIPELINING=True -v "${work}:/work" admin-proyectos-ansible bash -c `
      "install -m 600 /work/key /root/key && ansible-playbook -i '$ip,' -u ubuntu --private-key /root/key --tags $Tags playbook.yml"
}
finally {
    # La llave privada no debe quedar copiada en la carpeta temporal.
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
