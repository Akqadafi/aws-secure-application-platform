output "arcanum_endpoint_ids" {
  value = {
    s3          = aws_vpc_endpoint.arcanum_vpce_s3_gw01.id
    ssm         = aws_vpc_endpoint.arcanum_vpce_ssm01.id
    ec2messages = aws_vpc_endpoint.arcanum_vpce_ec2messages01.id
    ssmmessages = aws_vpc_endpoint.arcanum_vpce_ssmmessages01.id
    logs        = aws_vpc_endpoint.arcanum_vpce_logs01.id
    secrets     = aws_vpc_endpoint.arcanum_vpce_secrets01.id
    # kms       = aws_vpc_endpoint.arcanum_vpce_kms01.id  # only if you actually created it
  }
}