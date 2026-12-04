# Infraestructura como Codigo (Terraform)

Crea en AWS (region us-east-2): VPC con subred publica, grupo de seguridad, servidor EC2 con IP fija,
rol de IAM para leer ECR y dos repositorios ECR (cliente y API).

Uso (desde esta carpeta):

    terraform init
    terraform fmt -check
    terraform validate
    terraform plan -out tfplan
    terraform apply tfplan
    terraform destroy        # al terminar, para no gastar credito

No se guardan credenciales aqui: Terraform usa la sesion de `aws login`.
El estado (`*.tfstate`) y `terraform.tfvars` estan en .gitignore.
