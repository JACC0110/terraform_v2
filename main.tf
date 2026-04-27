data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*"]
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_key_pair" "key" {
  key_name = var.key_name
}

# SECURITY GROUPS
resource "aws_security_group" "jenkins_sg" {
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port = 8080
    to_port   = 8080
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 22
    to_port   = 22
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "registry_sg" {
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port = 5000
    to_port   = 5000
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 22
    to_port   = 22
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "deploy_sg" {
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port = 3000
    to_port   = 3000
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 8080
    to_port   = 8083
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 22
    to_port   = 22
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# REGISTRY
resource "aws_instance" "registry" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t2.micro"
  subnet_id     = data.aws_subnets.default.ids[0]

  vpc_security_group_ids = [aws_security_group.registry_sg.id]
  key_name               = data.aws_key_pair.key.key_name

  root_block_device {
  volume_size = 30
  volume_type = "gp3"
  }

  user_data = file("${path.module}/scripts/registry.sh")

  tags = { Name = "registry" }
}

# JENKINS
resource "aws_instance" "jenkins" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.small"
  subnet_id     = data.aws_subnets.default.ids[0]

  vpc_security_group_ids = [aws_security_group.jenkins_sg.id]
  key_name               = data.aws_key_pair.key.key_name

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  user_data = base64encode(templatefile("${path.module}/scripts/jenkins.sh", {
    JENKINS_ADMIN_USER     = var.jenkins_admin_user
    JENKINS_ADMIN_PASSWORD = var.jenkins_admin_password
    GITHUB_REPO            = var.github_repo
    REGISTRY_HOST          = aws_instance.registry.private_ip
  }))

  depends_on = [aws_instance.registry]

  tags = { Name = "jenkins" }
}

# DEPLOY
resource "aws_instance" "deploy" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.small"
  subnet_id     = data.aws_subnets.default.ids[0]

  vpc_security_group_ids = [aws_security_group.deploy_sg.id]
  key_name               = data.aws_key_pair.key.key_name

  root_block_device {
  volume_size = 30
  volume_type = "gp3"
  }

  user_data = base64encode(templatefile("${path.module}/scripts/deploy.sh", {
    REGISTRY_HOST = aws_instance.registry.private_ip
    RUNNER_TOKEN  = var.github_runner_token
  }))

  depends_on = [aws_instance.registry]

  tags = { Name = "deploy" }
}
