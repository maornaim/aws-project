terraform {
  backend "s3" {
    bucket       = "maor-devops-tfstate-533267148415"
    key          = "cloudfront/terraform.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
