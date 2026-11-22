output "instance_id" {
  value = aws_instance.app.id
}

output "private_ip" {
  value = aws_instance.app.private_ip
}

output "vpc_id" {
  value = aws_vpc.main.id
}
