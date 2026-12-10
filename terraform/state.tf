terraform {
  backend "s3" {
    bucket       = "maor-devops-tfstate-tel-aviv-533267148415"
    key          = "terraform.tfstate"
    region       = "il-central-1"
    encrypt      = true
    use_lockfile = true
  }
}

resource "aws_s3_bucket" "terraform_state_new" {
  provider = aws.frankfurt
  bucket   = "maor-devops-tfstate-533267148415"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state_new" {
  provider = aws.frankfurt
  bucket   = aws_s3_bucket.terraform_state_new.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state_new" {
  provider = aws.frankfurt
  bucket   = aws_s3_bucket.terraform_state_new.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "terraform_state_new" {
  provider = aws.frankfurt
  bucket   = aws_s3_bucket.terraform_state_new.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket" "terraform_state_tel_aviv" {
  provider = aws.tel_aviv
  bucket   = "maor-devops-tfstate-tel-aviv-533267148415"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state_tel_aviv" {
  provider = aws.tel_aviv
  bucket   = aws_s3_bucket.terraform_state_tel_aviv.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state_tel_aviv" {
  provider = aws.tel_aviv
  bucket   = aws_s3_bucket.terraform_state_tel_aviv.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "terraform_state_tel_aviv" {
  provider = aws.tel_aviv
  bucket   = aws_s3_bucket.terraform_state_tel_aviv.id

  versioning_configuration {
    status = "Enabled"
  }
}
