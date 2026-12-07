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

# Die bestehende Standard-VPC wird gelesen, nicht neu erstellt.
data "aws_vpc" "default" {
  default = true
}

# Das Subnetz der Gruppe A wird in der gefundenen VPC erstellt.
resource "aws_subnet" "kn04" {
  vpc_id                  = data.aws_vpc.default.id
  cidr_block              = "172.31.101.0/24"
  map_public_ip_on_launch = true

  tags = {
    Name = "Sub-KN04-A"
  }
}

# Webserver: SSH und HTTP sind über IPv4 erreichbar.
resource "aws_security_group" "web" {
  name        = "SG-Web-KN04-A"
  description = "SSH and HTTP for the web server"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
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

  tags = { Name = "SG-Web-KN04-A" }
}

# Intern: Datenbankzugriff ist ausschliesslich von SG-Web erlaubt.
resource "aws_security_group" "intern" {
  name        = "SG-Intern-KN04-A"
  description = "SSH and database access from web servers"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description     = "MySQL from SG-Web"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "SG-Intern-KN04-A" }
}

# Die Webinstanz nutzt eine feste private Adresse und das Web-cloud-init.
resource "aws_instance" "web" {
  ami                         = "ami-02fffd5f990bcc920"
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.kn04.id
  private_ip                  = "172.31.101.10"
  vpc_security_group_ids      = [aws_security_group.web.id]
  user_data                   = file("${path.module}/cloud-init-web.yaml")
  user_data_replace_on_change = true

  tags = { Name = "Web-KN04-A" }
}

# Die interne Instanz ist der Platzhalter für den späteren Datenbankserver.
resource "aws_instance" "intern" {
  ami                         = "ami-02fffd5f990bcc920"
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.kn04.id
  private_ip                  = "172.31.101.20"
  vpc_security_group_ids      = [aws_security_group.intern.id]
  user_data                   = file("${path.module}/cloud-init-intern.yaml")
  user_data_replace_on_change = true

  tags = { Name = "Intern-KN04-A" }
}

# Die reservierte öffentliche IP wird dem Webserver zugeordnet.
resource "aws_eip" "web" {
  instance = aws_instance.web.id
  tags     = { Name = "IP-Web-A" }
}

# Diese Adressen werden nach dem Apply im Terminal angezeigt.
output "web_elastic_ip" {
  value = aws_eip.web.public_ip
}

output "web_private_ip" {
  value = aws_instance.web.private_ip
}

output "intern_private_ip" {
  value = aws_instance.intern.private_ip
}
