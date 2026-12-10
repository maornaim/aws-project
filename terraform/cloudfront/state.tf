terraform {
  backend "s3" {
    bucket       = "maor-devops-tfstate-tel-aviv-533267148415"
    key          = "cloudfront/terraform.tfstate"
    region       = "il-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
