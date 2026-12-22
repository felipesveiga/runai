locals {
  qwen_backends = {
    qwen-original = "qwen-cpu-predictor"
    qwen-replica  = "qwen-cpu-replica-predictor"
  }
  litellm_config = yamlencode({
    model_list = [
      for id, service in local.qwen_backends : {
        model_name = "code-model"
        model_info = { id = id }
        litellm_params = {
          model    = "openai/qwen2.5-0.5b-instruct"
          api_base = "http://${service}.runai-poc.svc.cluster.local/v1"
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

resource "kubernetes_namespace_v1" "litellm" {
  count = var.enable_litellm ? 1 : 0

  metadata {
    name = "litellm"
  }
}

resource "kubernetes_config_map_v1" "litellm" {
  count = var.enable_litellm ? 1 : 0

  metadata {
    name      = "litellm-config"
    namespace = kubernetes_namespace_v1.litellm[0].metadata[0].name
  }

  data = { "config.yaml" = local.litellm_config }
}

resource "kubernetes_deployment_v1" "litellm" {
  count = var.enable_litellm ? 1 : 0

  metadata {
    name      = "litellm"
    namespace = kubernetes_namespace_v1.litellm[0].metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "litellm" }
    }

    template {
      metadata {
        labels      = { app = "litellm" }
        annotations = { "litellm-config-sha256" = sha256(local.litellm_config) }
      }

      spec {
        automount_service_account_token = false

        container {
          name    = "litellm"
          image   = "ghcr.io/berriai/litellm:v1.114.2"
          command = ["litellm"]
          args    = ["--config", "/config/config.yaml", "--host", "0.0.0.0", "--port", "4000", "--num_workers", "1"]

          port {
            name           = "http"
            container_port = 4000
          }

          env {
            name = "LITELLM_MASTER_KEY"
            value_from {
              secret_key_ref {
                name = "litellm-auth"
                key  = "master-key"
              }
            }
          }

          env {
            name  = "LITELLM_LOCAL_MODEL_COST_MAP"
            value = "True"
          }

          startup_probe {
            http_get {
              path = "/health/readiness"
              port = "http"
            }
            period_seconds    = 5
            failure_threshold = 30
          }

          readiness_probe {
            http_get {
              path = "/health/readiness"
              port = "http"
            }
          }

          resources {
            requests = { cpu = "100m", memory = "256Mi" }
            limits   = { cpu = "1", memory = "1Gi" }
          }

          volume_mount {
            name       = "config"
            mount_path = "/config"
            read_only  = true
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map_v1.litellm[0].metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "litellm" {
  count = var.enable_litellm ? 1 : 0

  metadata {
    name      = "litellm"
    namespace = kubernetes_namespace_v1.litellm[0].metadata[0].name
  }

  spec {
    type     = "ClusterIP"
    selector = kubernetes_deployment_v1.litellm[0].spec[0].selector[0].match_labels

    port {
      name        = "http"
      port        = 4000
      target_port = "http"
    }
  }
}
