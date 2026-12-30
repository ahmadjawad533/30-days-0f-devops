output "bucket_name" {
  value = aws_s3_bucket.lab.bucket
}

output "region" {
  value = data.aws_region.current.name
}

output "az_count" {
  value = length(data.aws_availability_zones.available.names)
}
