resource "random_pet" "this" {
  length    = var.pet_length
  separator = "-"
}

resource "local_file" "greeting" {
  content  = "${var.greeting} (${random_pet.this.id})\n"
  filename = "${path.module}/tmp/greeting.txt"
}

resource "local_sensitive_file" "demo_secret" {
  content         = "demo-fake-secret-value-not-real\n"
  filename        = "${path.module}/tmp/demo-secret.txt"
  file_permission = "0600"
}
