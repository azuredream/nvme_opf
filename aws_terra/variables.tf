variable "aws_region" {
  description = "aws_region"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "project_name"
  type        = string
  default     = "spdk-nvmeof-lab"
}

variable "instance_type" {
  description = "EC2 instance type for both target and initiator."
  type        = string
  default     = "i3.large"
}

variable "ssh_key_name" {
  description = "The name of the SSH key pair to be created in AWS."
  type        = string
  default     = "spdk-lab-key"
}

variable "ssh_public_key_path" {
  description = "Path to your local SSH public key file."
  type        = string
  default     = "~/.ssh/spdk_aws_key.pub"
}

variable "ssh_private_key_path" {
  description = "Path to your local SSH private key file."
  type        = string
  default     = "~/.ssh/spdk_aws_key"
}