output "aws_region" {
  value = var.aws_region
}

output "glue_scripts_bucket_name" {
  value = aws_s3_bucket.glue_scripts.bucket
}

output "glue_scripts_bucket_arn" {
  value = aws_s3_bucket.glue_scripts.arn
}

output "pipeline_data_bucket_name" {
  value = aws_s3_bucket.pipeline_data.bucket
}

output "pipeline_data_bucket_arn" {
  value = aws_s3_bucket.pipeline_data.arn
}

output "glue_test_script_s3_uri" {
  value = "s3://${aws_s3_bucket.glue_scripts.bucket}/${aws_s3_object.glue_test_scripts["source"].key}"
}

output "glue_source_job_name" {
  value = aws_glue_job.jobs["source"].id
}

output "glue_source_job_arn" {
  value = aws_glue_job.jobs["source"].arn
}

output "glue_transform_job_name" {
  value = aws_glue_job.jobs["transform"].id
}

output "glue_transform_job_arn" {
  value = aws_glue_job.jobs["transform"].arn
}

output "glue_load_job_name" {
  value = aws_glue_job.jobs["load"].id
}

output "glue_load_job_arn" {
  value = aws_glue_job.jobs["load"].arn
}

output "rds_address" {
  value = aws_db_instance.postgres.address
}

output "rds_arn" {
  value = aws_db_instance.postgres.arn
}

output "rds_endpoint" {
  value = aws_db_instance.postgres.endpoint
}

output "rds_port" {
  value = aws_db_instance.postgres.port
}

output "rds_db_name" {
  value = aws_db_instance.postgres.db_name
}

output "rds_username" {
  value = aws_db_instance.postgres.username
}

output "rds_master_password" {
  value     = var.db_password
  sensitive = true
}

output "rds_instance_id" {
  value = aws_db_instance.postgres.id
}

output "rds_resource_id" {
  value = aws_db_instance.postgres.resource_id
}
