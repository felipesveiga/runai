variable "runai" {
  description = "Run:ai control plane settings and optional same-cluster registration."
  type = object({
    domain        = string
    ingress_class = string
    admin_email   = string
    cluster = optional(object({
      uid               = string
      url               = string
      control_plane_url = string
    }))
  })
  nullable = false
}

variable "admin_password" {
  description = "Initial Run:ai administrator password."
  type        = string
  sensitive   = true
}

variable "bootstrap_token" {
  description = "Bootstrap token from the Run:ai same-cluster registration wizard."
  type        = string
  sensitive   = true
}

variable "enable_litellm" {
  description = "Deploy the internal LiteLLM proxy."
  type        = bool
  default     = false
}

variable "enable_inference_gateway" {
  description = "Expose the local inference gateway through the existing HAProxy ingress."
  type        = bool
}
