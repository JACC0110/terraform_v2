output "jenkins_public_ip" {
  description = "Public IP de la intancia Jenkins"
  value       = aws_instance.jenkins.public_ip
}

output "registry_public_ip" {
  description = "Public IP de la intancia Docker Registry"
  value       = aws_instance.registry.public_ip
}

output "deploy_public_ip" {
  description = "Public IP de la intancia Deploy"
  value       = aws_instance.deploy.public_ip
}

output "jenkins_url" {
  description = "URL Jenkins"
  value       = "http://${aws_instance.jenkins.public_ip}:8080/"
}
