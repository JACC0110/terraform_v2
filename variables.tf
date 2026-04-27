variable "aws_region" {
  default = "us-east-1"
}

variable "key_name" {
  type        = string
  default     = "terraform-key"
}

variable "public_key_path" {
  type        = string
  default     = "C:/Users/camos/.ssh/id_rsa.pub"
}

variable "github_repo" {
  default = "https://github.com/JACC0110/appspringboot.git"
}

variable "jenkins_admin_user" {
  default = "admin"
}

variable "jenkins_admin_password" {
  default   = "admin"
  sensitive = true
}

variable "github_runner_token" {
  default   = "BMAD7B6O557FIDWKUHMAUZDJ53XME"
  sensitive = true
}