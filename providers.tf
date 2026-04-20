variable "aws_profile" {
  type    = string
  default = "default"
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}