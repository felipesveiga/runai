terraform {
  required_version = ">= 1.4, < 2.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38.0"
    }
  }
}

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = "runai-poc"
}

variable "existing_replica" {
  description = "Name of a second, ready InferenceService in the same project. Leave null to create a test replica."
  type        = string
  default     = null
}

locals {
  original = yamldecode(file("${path.module}/../qwen-cpu.yaml"))
  replica  = coalesce(var.existing_replica, "${local.original.metadata.name}-routing-replica")
  project  = local.original.metadata.namespace
  backends = {
    "qwen-original" = local.original.metadata.name
    "qwen-replica"  = local.replica
  }
}

resource "kubernetes_manifest" "replica" {
  count = var.existing_replica == null ? 1 : 0

  manifest = merge(local.original, {
    metadata = merge(local.original.metadata, { name = local.replica })
  })

  wait {
    condition {
      type   = "Ready"
      status = "True"
    }
  }

  timeouts {
    create = "8m"
  }
}

moved {
  from = kubernetes_manifest.replica
  to   = kubernetes_manifest.replica[0]
}

resource "kubernetes_config_map_v1" "test" {
  metadata {
    name = "litellm-routing-smoke"
  }

  data = {
    "verify.py" = file("${path.module}/verify.py")
    "config.yaml" = yamlencode({
      model_list = [
        for deployment_id, name in local.backends : {
          model_name = "code-model"
          model_info = { id = deployment_id }
          litellm_params = {
            model    = "openai/qwen2.5-0.5b-instruct"
            api_base = "http://${name}-predictor.${local.project}.svc.cluster.local/v1"
            api_key  = "unused"
          }
        }
      ]
      router_settings = {
        routing_strategy = "simple-shuffle"
        num_retries      = 0
      }
    })
  }
}

resource "kubernetes_job_v1" "test" {
  metadata {
    name = "litellm-routing-smoke"
  }

  spec {
    backoff_limit           = 0
    active_deadline_seconds = 300

    template {
      metadata {
        annotations = {
          "test-config-sha256" = sha256(jsonencode(kubernetes_config_map_v1.test.data))
        }
      }

      spec {
        restart_policy                  = "Never"
        automount_service_account_token = false

        container {
          name    = "verify"
          image   = "ghcr.io/berriai/litellm:v1.114.2"
          command = ["python3", "/test/verify.py"]

          env {
            name  = "LITELLM_LOCAL_MODEL_COST_MAP"
            value = "True"
          }

          volume_mount {
            name       = "test"
            mount_path = "/test"
            read_only  = true
          }
        }

        volume {
          name = "test"

          config_map {
            name = kubernetes_config_map_v1.test.metadata[0].name
          }
        }
      }
    }
  }

  wait_for_completion = true

  timeouts {
    create = "6m"
  }

  depends_on = [kubernetes_manifest.replica]

  lifecycle {
    precondition {
      condition     = local.replica != local.original.metadata.name
      error_message = "The second InferenceService must differ from the original."
    }
  }
}
