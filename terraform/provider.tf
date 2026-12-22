
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

provider "aws" {
  region = "il-central-1"
}

provider "aws" {
  alias  = "tel_aviv"
  region = "il-central-1"
}
