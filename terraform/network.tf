resource "aws_vpc" "main" {
  provider = aws.frankfurt

  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "maor-devops-vpc"
  }
}

resource "aws_subnet" "public_a" {
  provider = aws.frankfurt

  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "eu-central-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "maor-devops-public-a"
  }
}

resource "aws_subnet" "public_b" {
  provider = aws.frankfurt

  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "eu-central-1b"
  map_public_ip_on_launch = true

  tags = {
    Name = "maor-devops-public-b"
  }
}

resource "aws_internet_gateway" "main" {
  provider = aws.frankfurt

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "maor-devops-igw"
  }
}

resource "aws_route_table" "public" {
  provider = aws.frankfurt

  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "maor-devops-public-rt"
  }
}

resource "aws_route_table_association" "public_a" {
  provider = aws.frankfurt

  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  provider = aws.frankfurt

  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_vpc" "tel_aviv" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "maor-devops-vpc"
  }
}

resource "aws_subnet" "tel_aviv_a" {
  vpc_id                  = aws_vpc.tel_aviv.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "il-central-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "maor-devops-public-a"
  }
}

resource "aws_subnet" "tel_aviv_b" {
  vpc_id                  = aws_vpc.tel_aviv.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "il-central-1b"
  map_public_ip_on_launch = true

  tags = {
    Name = "maor-devops-public-b"
  }
}

resource "aws_internet_gateway" "tel_aviv" {
  vpc_id = aws_vpc.tel_aviv.id

  tags = {
    Name = "maor-devops-igw"
  }
}

resource "aws_route_table" "tel_aviv_public" {
  vpc_id = aws_vpc.tel_aviv.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.tel_aviv.id
  }

  tags = {
    Name = "maor-devops-public-rt"
  }
}

resource "aws_route_table_association" "tel_aviv_a" {
  subnet_id      = aws_subnet.tel_aviv_a.id
  route_table_id = aws_route_table.tel_aviv_public.id
}

resource "aws_route_table_association" "tel_aviv_b" {
  subnet_id      = aws_subnet.tel_aviv_b.id
  route_table_id = aws_route_table.tel_aviv_public.id
}
