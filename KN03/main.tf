terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_security_group" "kn03" {
  name        = "KN03-SG-Lionel"
  description = "Security Group fuer KN03"

  ingress {
    description = "SSH Zugang"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "KN03-SG-Lionel"
  }
}

# Die Instanz verwendet das gewaehlte Ubuntu-Image in us-east-1.
resource "aws_instance" "server" {
  ami                    = "ami-02fffd5f990bcc920"
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.kn03.id]

  # cloud-init richtet den Benutzer und die Software beim ersten Start ein.
  user_data                   = file("${path.module}/cloud-init-template.yaml")
  user_data_replace_on_change = true

  tags = {
    Name = "KN03-Server-Lionel-geaendert"
  }
}

# Nach dem Erstellen wird die Adresse fuer den SSH-Zugang angezeigt.
output "public_ip" {
  value = aws_instance.server.public_ip
}
