resource "aws_s3_bucket" "north" {
  provider = aws.north
  for_each = var.buckets_north
  bucket   = each.value

  tags = {
    Name        = "${each.key}-test-buckets"
    Environment = "test"
  }
}