terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket         = "company-terraform-state-prod"
    key            = "prod-account-01/ap-south-1/network/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    dynamodb_table = "terraform-state-locks"
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for deploying network resources"
  type        = string
  default     = "ap-south-1"
}

variable "subnets" {
  description = "List of valid CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

  validation {
    condition     = length(var.subnets) > 0 && alltrue([for cidr in var.subnets : can(cidrhost(cidr, 0))])
    error_message = "var.subnets must be a non-empty list of valid IPv4 CIDR blocks."
  }
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "private" {
  for_each   = toset(var.subnets)
  vpc_id     = aws_vpc.main.id
  cidr_block = each.value

  tags = {
    Name = "private-${replace(each.value, "/", "-")}"
  }
}
