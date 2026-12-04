variable "aws_region" {
  description = "Region unica permitida para el proyecto."
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Prefijo para nombrar los recursos."
  type        = string
  default     = "admin-proyectos"
}

variable "instance_type" {
  description = "Tipo de instancia EC2. c7i-flex.large (4 GB de RAM) esta permitido en el plan gratuito y aloja app, MariaDB y monitoreo. El plan gratuito no permite cambiar el tipo de una instancia existente: se reemplaza con terraform apply -replace=aws_instance.app."
  type        = string
  default     = "c7i-flex.large"
}

variable "root_volume_gb" {
  description = "Tamano del disco raiz en GB."
  type        = number
  default     = 30
}

variable "admin_cidr" {
  description = "IP desde la que se permite SSH, en formato x.x.x.x/32. Sin valor por defecto a proposito."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "Usa un CIDR valido y no abras SSH a todo internet (0.0.0.0/0)."
  }
}

variable "ssh_public_key_path" {
  description = "Ruta a la llave PUBLICA SSH (.pub). La llave privada nunca sale de tu equipo."
  type        = string
}

variable "app_port" {
  description = "Puerto publico del cliente web."
  type        = number
  default     = 8080
}

variable "grafana_port" {
  description = "Puerto publico de Grafana (protegido con usuario y contrasena)."
  type        = number
  default     = 3000
}
