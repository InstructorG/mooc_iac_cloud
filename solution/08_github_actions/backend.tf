terraform {
  backend "s3" {
    key          = "demo09/terraform.tfstate"
    use_lockfile = true
  }
}
