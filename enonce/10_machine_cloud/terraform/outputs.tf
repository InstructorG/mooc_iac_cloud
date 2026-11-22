output "public_ip" {
  value = aws_instance.web.public_ip
}

output "web_url" {
  value = "http://${aws_instance.web.public_ip}"
}

output "private_key_path" {
  value     = local_sensitive_file.private_key.filename
  sensitive = true
}
