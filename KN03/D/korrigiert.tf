# Review-Beispiel: nicht ohne passende Netzwerk- und Datenbankkonfiguration ausführen.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

# Temporäre Credentials werden ausserhalb des Repositories bezogen.
provider "aws" {
  region = "us-east-1"
}

variable "vpc_id" {
  description = "VPC, in der die Datenbank betrieben wird"
  type        = string
}

variable "private_subnet_id" {
  description = "Privates Subnetz für die Datenbankinstanz"
  type        = string
}

variable "application_security_group_id" {
  description = "Security Group des berechtigten Anwendungsservers"
  type        = string
}

variable "admin_ipv4_cidr" {
  description = "Öffentliche IPv4-Adresse des Administrators als /32"
  type        = string
}

variable "ubuntu_ami_id" {
  description = "Geprüfte Ubuntu-AMI für us-east-1 und x86_64"
  type        = string
}

resource "aws_security_group" "database" {
  name        = "database-security-group"
  description = "Restricted database access"
  vpc_id      = var.vpc_id

  ingress {
    description     = "MySQL from application servers"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [var.application_security_group_id]
  }

  # In einem privaten Subnetz benötigt SSH zusätzlich einen sicheren Zugangsweg,
  # etwa VPN oder Bastion; der CIDR allein stellt keine Erreichbarkeit her.
  ingress {
    description = "SSH from administrator"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_ipv4_cidr]
  }

  # Für den Betrieb sollten erforderliche Ziele und Ports eingeschränkt werden.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Der Datenbankdienst selbst muss noch sicher installiert und konfiguriert werden.
resource "aws_instance" "database" {
  ami                         = var.ubuntu_ami_id
  instance_type               = "t3.micro"
  subnet_id                   = var.private_subnet_id
  associate_public_ip_address = false
  vpc_security_group_ids      = [aws_security_group.database.id]

  tags = {
    Name = "database-server"
  }
}
