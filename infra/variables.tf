variable "runai" {
  description = "Run:ai settings. Leave null to provision the Kubernetes baseline only. Add the cluster settings after the control plane generates them."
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
  default = null
}

variable "runai_admin_password" {
  description = "Initial Run:ai administrator password."
  type        = string
  sensitive   = true
  default     = null
}

variable "runai_bootstrap_token" {
  description = "Bootstrap token from the Run:ai same-cluster registration wizard."
  type        = string
  sensitive   = true
  default     = null
}

variable "enable_litellm" {
  description = "Deploy the internal LiteLLM proxy for the two CPU Qwen inference services."
  type        = bool
  default     = false
}

variable "enable_inference_gateway" {
  description = "Expose the local inference gateway through the existing HAProxy ingress."
  type        = bool
  default     = false
}
