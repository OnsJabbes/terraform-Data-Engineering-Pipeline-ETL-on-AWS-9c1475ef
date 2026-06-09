
# ─────────────────────────────────────────────────────────────────────────────
# Remote backend — state stored in S3, locking via DynamoDB
# (Provisioned by the bootstrap/ folder)
# ─────────────────────────────────────────────────────────────────────────────
terraform {
  backend "s3" {
    bucket         = "tfstate-data-engineering-pipeline-etl-on-aws-axjy44bs"
    key            = "infra/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tflock-data-engineering-pipeline-etl-on-aws-axjy44bs"
    encrypt        = true
  }
}

terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_region" "current" {}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_subnet" "default_1" {
  id = data.aws_subnets.default.ids[0]
}

data "aws_subnet" "default_2" {
  id = data.aws_subnets.default.ids[1]
}

resource "random_string" "suffix" {
  length  = 18
  upper   = false
  special = false
}

locals {
  random_suffix = random_string.suffix.result

  glue_jobs = {
    source = {
      base_name      = "glue-source-job"
      script_key     = "scripts/source_job.py"
      script_content = <<-EOF
        print("Hello from TEST script for Glue source job")
      EOF
      default_arguments = {
        "--job-language"                     = "python"
        "--enable-metrics"                   = ""
        "--enable-continuous-cloudwatch-log" = "true"
        "--TempDir"                          = "s3://${aws_s3_bucket.pipeline_data.bucket}/temp/"
        "--source_bucket"                    = aws_s3_bucket.pipeline_data.bucket
        "--source_prefix"                    = "source/"
        "--output_bucket"                    = aws_s3_bucket.pipeline_data.bucket
        "--output_prefix"                    = "output/"
      }
    }
    transform = {
      base_name      = "glue-transform-job"
      script_key     = "scripts/transform_job.py"
      script_content = <<-EOF
        print("Hello from TEST script for Glue transform job")
      EOF
      default_arguments = {
        "--job-language"                     = "python"
        "--enable-metrics"                   = ""
        "--enable-continuous-cloudwatch-log" = "true"
        "--TempDir"                          = "s3://${aws_s3_bucket.pipeline_data.bucket}/temp/"
        "--input_bucket"                     = aws_s3_bucket.pipeline_data.bucket
        "--input_prefix"                     = "output/"
        "--staging_bucket"                   = aws_s3_bucket.pipeline_data.bucket
        "--staging_prefix"                   = "temp/"
      }
    }
    load = {
      base_name      = "glue-load-job"
      script_key     = "scripts/load_job.py"
      script_content = <<-EOF
        print("Hello from TEST script for Glue load job")
      EOF
      default_arguments = {
        "--job-language"                     = "python"
        "--enable-metrics"                   = ""
        "--enable-continuous-cloudwatch-log" = "true"
        "--TempDir"                          = "s3://${aws_s3_bucket.pipeline_data.bucket}/temp/"
        "--target_bucket"                    = aws_s3_bucket.pipeline_data.bucket
        "--target_prefix"                    = "output/"
        "--rds_endpoint"                     = aws_db_instance.postgres.address
        "--rds_port"                         = tostring(aws_db_instance.postgres.port)
        "--rds_database"                     = aws_db_instance.postgres.db_name
        "--rds_username"                     = aws_db_instance.postgres.username
      }
    }
  }
}

resource "aws_s3_bucket" "glue_scripts" {
  bucket        = "glue-scripts-${local.random_suffix}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "glue_scripts" {
  bucket = aws_s3_bucket.glue_scripts.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "glue_scripts" {
  bucket = aws_s3_bucket.glue_scripts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket" "pipeline_data" {
  bucket        = "pipeline-data-${local.random_suffix}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "pipeline_data" {
  bucket = aws_s3_bucket.pipeline_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pipeline_data" {
  bucket = aws_s3_bucket.pipeline_data.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_object" "glue_test_scripts" {
  for_each = local.glue_jobs

  bucket       = aws_s3_bucket.glue_scripts.id
  key          = each.value.script_key
  content      = each.value.script_content
  content_type = "text/x-python"
  depends_on   = [aws_s3_bucket_versioning.glue_scripts]
}

resource "aws_security_group" "postgres" {
  name        = "postgres-sg-${local.random_suffix}"
  description = "Open PostgreSQL access for Glue testing"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "postgres" {
  name       = "postgres-subnet-group-${local.random_suffix}"
  subnet_ids = [data.aws_subnet.default_1.id, data.aws_subnet.default_2.id]
}

resource "aws_db_instance" "postgres" {
  identifier                      = "postgres-${local.random_suffix}"
  allocated_storage               = 20
  max_allocated_storage           = 100
  engine                          = "postgres"
  engine_version                  = "16.4"
  instance_class                  = "db.t3.micro"
  db_name                         = "gluedb"
  username                        = var.db_username
  password                        = var.db_password
  port                            = 5432
  publicly_accessible             = true
  storage_encrypted               = true
  skip_final_snapshot             = true
  apply_immediately               = true
  backup_retention_period         = 7
  multi_az                        = false
  db_subnet_group_name            = aws_db_subnet_group.postgres.name
  vpc_security_group_ids          = [aws_security_group.postgres.id]
  deletion_protection             = false
  auto_minor_version_upgrade      = true
  enabled_cloudwatch_logs_exports = ["postgresql"]
}

resource "aws_iam_role" "glue" {
  name = "glue-role-${local.random_suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "glue.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "glue_service" {
  role       = aws_iam_role.glue.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole"
}

resource "aws_iam_role_policy_attachment" "glue_admin" {
  role       = aws_iam_role.glue.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_glue_job" "jobs" {
  for_each = local.glue_jobs

  name              = "${each.value.base_name}-${local.random_suffix}"
  role_arn          = aws_iam_role.glue.arn
  glue_version      = "5.0"
  max_retries       = 0
  timeout           = 2880
  number_of_workers = 2
  worker_type       = "G.1X"

  command {
    name            = "glueetl"
    script_location = "s3://${aws_s3_bucket.glue_scripts.bucket}/${each.value.script_key}"
    python_version  = "3"
  }

  default_arguments = merge(each.value.default_arguments, {
    "--scripts_bucket" = aws_s3_bucket.glue_scripts.bucket
    "--data_bucket"    = aws_s3_bucket.pipeline_data.bucket
  })

  execution_property {
    max_concurrent_runs = 1
  }

  depends_on = [
    aws_s3_object.glue_test_scripts,
    aws_iam_role_policy_attachment.glue_service,
    aws_iam_role_policy_attachment.glue_admin,
    aws_db_instance.postgres
  ]
}
