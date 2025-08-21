terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ... (data "http" and data "aws_ami" blocks remain the same) ...
data "http" "myip" {
  url = "http://ipv4.icanhazip.com"
}
data "aws_ami" "ubuntu" {
  most_recent = true
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  owners = ["099720109477"]
}


# ... (VPC, Subnet, IGW, Route Table, Security Group, Key Pair resources remain the same) ...
resource "aws_vpc" "lab_vpc" {
  cidr_block = "10.0.0.0/16"
  tags       = { Name = "${var.project_name}-vpc" }
}
resource "aws_subnet" "lab_subnet" {
  vpc_id                  = aws_vpc.lab_vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  tags                    = { Name = "${var.project_name}-subnet" }
}
resource "aws_internet_gateway" "lab_igw" {
  vpc_id = aws_vpc.lab_vpc.id
  tags   = { Name = "${var.project_name}-igw" }
}
resource "aws_route_table" "lab_rt" {
  vpc_id = aws_vpc.lab_vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab_igw.id
  }
  tags = { Name = "${var.project_name}-rt" }
}
resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.lab_subnet.id
  route_table_id = aws_route_table.lab_rt.id
}
resource "aws_security_group" "lab_sg" {
  name   = "${var.project_name}-sg"
  vpc_id = aws_vpc.lab_vpc.id
  ingress {
    description = "Allow SSH ingress from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${chomp(data.http.myip.response_body)}/32"]
  }
  ingress {
    description = "Allow all internal traffic between instances"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-sg" }
}
resource "aws_key_pair" "lab_key" {
  key_name   = var.ssh_key_name
  public_key = file(var.ssh_public_key_path)
}


# Create two instances: nodes[0] is target, nodes[1] is initiator
resource "aws_instance" "nodes" {
  count = 2

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.lab_key.key_name
  subnet_id              = aws_subnet.lab_subnet.id
  vpc_security_group_ids = [aws_security_group.lab_sg.id]
  # user_data is removed

  tags = {
    Name = "${var.project_name}-${count.index == 0 ? "target" : "initiator"}"
  }
}

# Provisioner to upload scripts to the TARGET instance (nodes[0])
resource "null_resource" "provision_target" {
  # Trigger this after the target instance is created
  triggers = {
    instance_id = aws_instance.nodes[0].id
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file(var.ssh_private_key_path)
    host        = aws_instance.nodes[0].public_ip
  }

  # Upload common install script
  provisioner "file" {
    source      = "01_install_spdk.sh"
    destination = "/home/ubuntu/01_install_spdk.sh"
  }

  # Upload target-specific configuration script
  provisioner "file" {
    source      = "02_configure_target.sh"
    destination = "/home/ubuntu/02_configure_target.sh"
  }
  
  # Make all shell scripts in the home directory executable
  provisioner "remote-exec" {
    inline = ["chmod +x /home/ubuntu/*.sh"]
  }
}

# Provisioner to upload scripts to the INITIATOR instance (nodes[1])
resource "null_resource" "provision_initiator" {
  triggers = {
    instance_id = aws_instance.nodes[1].id
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file(var.ssh_private_key_path)
    host        = aws_instance.nodes[1].public_ip
  }

  provisioner "file" {
    source      = "01_install_spdk.sh"
    destination = "/home/ubuntu/01_install_spdk.sh"
  }

  provisioner "file" {
    source      = "03_configure_initiator.sh"
    destination = "/home/ubuntu/03_configure_initiator.sh"
  }

  provisioner "remote-exec" {
    inline = ["chmod +x /home/ubuntu/*.sh"]
  }
}

#
output "target_public_ip" {
  description = "Public IP of the Target instance"
  value       = aws_instance.nodes[0].public_ip
}
output "initiator_public_ip" {
  description = "Public IP of the Initiator instance"
  value       = aws_instance.nodes[1].public_ip
}
output "ssh_command_target" {
  description = "SSH command to connect to the Target instance"
  value       = "ssh -i ${var.ssh_private_key_path} ubuntu@${aws_instance.nodes[0].public_ip}"
}
output "ssh_command_initiator" {
  description = "SSH command to connect to the Initiator instance"
  value       = "ssh -i ${var.ssh_private_key_path} ubuntu@${aws_instance.nodes[1].public_ip}"
}
output "target_private_ip" {
  description = "Private IP of the Target instance, used for initiator connection"
  value       = aws_instance.nodes[0].private_ip
}