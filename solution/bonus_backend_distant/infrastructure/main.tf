resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "demo" {
  bucket        = "mooc-iac-backend-demo-${random_id.suffix.hex}"
  force_destroy = true

  tags = {
    Demo = "remote-state"
  }
}
