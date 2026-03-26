# =============================================================
# RDS PostgreSQL — MLflow Backend Store
# =============================================================
# Replaces SQLite (which cannot handle concurrent DAG runs).
# PostgreSQL supports:
#   - Multiple concurrent writes from DAGs + serving pods
#   - Point-in-time recovery (7-day retention)
#   - Automated backups to S3
# =============================================================

resource "aws_db_subnet_group" "mlflow" {
  name       = "${var.project}-${var.environment}-mlflow-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.project}-mlflow-db-subnet-group"
  }
}

resource "aws_security_group" "rds" {
  name        = "${var.project}-${var.environment}-rds-sg"
  description = "Allow PostgreSQL access from EKS and MLflow EC2"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = var.allowed_security_group_ids
    description     = "PostgreSQL from EKS + MLflow server"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project}-rds-sg"
  }
}

resource "random_password" "mlflow_db" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "mlflow_db" {
  name                    = "${var.project}/${var.environment}/mlflow-db-password"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "mlflow_db" {
  secret_id     = aws_secretsmanager_secret.mlflow_db.id
  secret_string = jsonencode({
    username = "mlflow"
    password = random_password.mlflow_db.result
    host     = aws_db_instance.mlflow.address
    port     = 5432
    dbname   = "mlflow"
  })
}

resource "aws_db_instance" "mlflow" {
  identifier             = "${var.project}-${var.environment}-mlflow"
  engine                 = "postgres"
  engine_version         = "15.17"
  instance_class         = var.instance_class
  allocated_storage      = 20
  max_allocated_storage  = 100   # auto-scaling up to 100 GB
  storage_type           = "gp3"
  storage_encrypted      = true

  db_name  = "mlflow"
  username = "mlflow"
  password = random_password.mlflow_db.result

  db_subnet_group_name   = aws_db_subnet_group.mlflow.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  # Backups & maintenance
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"
  deletion_protection     = var.environment == "production"
  skip_final_snapshot     = var.environment != "production"
  final_snapshot_identifier = var.environment == "production" ? "${var.project}-mlflow-final-snapshot" : null

  # Multi-AZ only in production
  multi_az = var.environment == "production"

  # Enhanced monitoring
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn

  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  tags = {
    Name        = "${var.project}-mlflow-postgres"
    Environment = var.environment
  }
}

resource "aws_iam_role" "rds_monitoring" {
  name = "${var.project}-${var.environment}-rds-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}
