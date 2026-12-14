terraform {
  backend "s3" {
    bucket       = "project-foundation-tfstate"
    key          = "platform-foundation/bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}