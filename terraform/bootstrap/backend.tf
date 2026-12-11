
terraform {
  backend "s3" {
    bucket       = "platform-foundation-tfstate-proj"
    key          = "platform-foundation/bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
