resource "aws_secretsmanager_secret" "db_secret" {
  name                    = var.secret_id
  recovery_window_in_days = 0

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_secretsmanager_secret_version" "db_secret_value" {
  secret_id = aws_secretsmanager_secret.db_secret.id

  secret_string = jsonencode({
    username = "admin"
    password = random_password.db_password.result
  })
}

# Database password generated at apply time instead of written in the code.
# RDS MySQL does not allow / @ " or spaces in the master password.
resource "random_password" "db_password" {
  length           = 20
  special          = true
  override_special = "!#$%^&*()-_=+"
}
