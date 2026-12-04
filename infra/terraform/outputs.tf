output "public_ip" {
  description = "IP publica fija del servidor."
  value       = aws_eip.app.public_ip
}

output "app_url" {
  description = "URL del cliente web."
  value       = "http://${aws_eip.app.public_ip}:${var.app_port}"
}

output "grafana_url" {
  description = "URL de Grafana."
  value       = "http://${aws_eip.app.public_ip}:${var.grafana_port}"
}

output "ssh_command" {
  description = "Comando para conectarse (ajusta la ruta de tu llave privada)."
  value       = "ssh -i ~/.ssh/admin-proyectos ubuntu@${aws_eip.app.public_ip}"
}

output "ecr_repositories" {
  description = "URL de cada repositorio de imagenes."
  value       = { for k, r in aws_ecr_repository.services : k => r.repository_url }
}
