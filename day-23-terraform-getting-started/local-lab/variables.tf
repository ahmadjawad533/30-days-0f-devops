variable "greeting" {
  type        = string
  description = "Greeting text written to tmp/greeting.txt (no default)."

  validation {
    condition     = length(trimspace(var.greeting)) >= 3
    error_message = "greeting must be at least 3 non-whitespace characters."
  }
}

variable "pet_length" {
  type        = number
  description = "Number of words in random_pet (triggers replacement on change)."

  validation {
    condition     = var.pet_length >= 1 && var.pet_length <= 4
    error_message = "pet_length must be between 1 and 4."
  }
}
