# OpenTofu verwendet den AWS-Provider für die Ressourcen im Learner Lab.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

# Zugangsdaten werden aus der lokalen AWS-Credentials-Datei gelesen.
provider "aws" {
  region = "us-east-1"
}

# Der manuell erstellte Bucket wird nur gelesen und nicht von OpenTofu verwaltet.
data "aws_s3_bucket" "backup" {
  bucket = "kn05-lionel-20261214-346"
}

# SSH-Zugang für die Übung; die Regel erlaubt Zugriff von allen IPv4-Adressen.
resource "aws_security_group" "ssh" {
  name        = "KN05-SSH-Lionel"
  description = "SSH access for KN05"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "KN05-SSH-Lionel" }
}

# Die feste Availability Zone ermöglicht später den sicheren Wiederanschluss
# eines separaten EBS-Volumes nach dem Ersetzen der Instanz.
resource "aws_instance" "speicher" {
  ami                         = "ami-02fffd5f990bcc920"
  instance_type               = "t3.micro"
  availability_zone           = "us-east-1a"
  iam_instance_profile        = "LabInstanceProfile"
  vpc_security_group_ids      = [aws_security_group.ssh.id]
  user_data                   = file("${path.module}/cloud-init-template.yaml")
  user_data_replace_on_change = true

  tags = { Name = "KN05-Speicher-Lionel" }
}

# Das separate Volume liegt in derselben Availability Zone wie die Instanz.
resource "aws_ebs_volume" "daten" {
  availability_zone = aws_instance.speicher.availability_zone
  size              = 5
  type              = "gp3"

  tags = { Name = "KN05-Daten-Lionel" }
}

# Dieses Attachment verbindet das Daten-Volume mit der Instanz.
resource "aws_volume_attachment" "daten" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.daten.id
  instance_id = aws_instance.speicher.id
}

# Die Adresse wird nach dem Erstellen für den SSH-Login ausgegeben.
output "public_ip" {
  value = aws_instance.speicher.public_ip
}
