output "db_endpoint" {
  value       = aws_db_instance.mlflow.address
  description = "RDS PostgreSQL endpoint (internal DNS)"
}

output "db_port" {
  value = aws_db_instance.mlflow.port
}

output "db_name" {
  value = aws_db_instance.mlflow.db_name
}

output "secret_arn" {
  value       = aws_secretsmanager_secret.mlflow_db.arn
  description = "ARN of the AWS Secrets Manager secret containing DB credentials"
}

output "connection_string_template" {
  value       = "postgresql://mlflow:<password>@${aws_db_instance.mlflow.address}:5432/mlflow"
  description = "MLflow --backend-store-uri value (substitute password from Secrets Manager)"
  sensitive   = false
}
