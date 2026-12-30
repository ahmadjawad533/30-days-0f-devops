output "pet_id" {
  value = random_pet.this.id
}

output "greeting_path" {
  value = local_file.greeting.filename
}

output "demo_secret_preview" {
  value     = local_sensitive_file.demo_secret.content
  sensitive = true
}
