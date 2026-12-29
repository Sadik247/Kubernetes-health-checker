output "instance_id" {
  value = aws_instance.vm.id
}

output "public_ip" {
  value = aws_eip.vm.public_ip
}

output "region" {
  value = var.region
}

output "allowed_cidr" {
  value = local.allowed_cidr
}

output "ssh_command" {
  value = "ssh -i terraform/${local.name}.pem ubuntu@${aws_eip.vm.public_ip}"
}

output "urls" {
  value = {
    gratitude_app = "http://${aws_eip.vm.public_ip}"
    grafana       = "http://${aws_eip.vm.public_ip}:30300"
    prometheus    = "http://${aws_eip.vm.public_ip}:30090"
    alertmanager  = "http://${aws_eip.vm.public_ip}:30093"
  }
}
