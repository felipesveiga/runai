resource "kubernetes_config_map_v1" "inference_gateway" {
  count = var.enable_inference_gateway ? 1 : 0

  metadata {
    name      = "inference-gateway"
    namespace = try(kubernetes_namespace_v1.litellm[0].metadata[0].name, null)
  }

  data = {
    "default.conf.template" = file("${path.module}/inference-gateway.conf")
  }

  lifecycle {
    precondition {
      condition     = var.enable_litellm
      error_message = "The inference gateway requires enable_litellm = true."
    }
  }
}

resource "kubernetes_deployment_v1" "inference_gateway" {
  count = var.enable_inference_gateway ? 1 : 0

  metadata {
    name      = "inference-gateway"
    namespace = kubernetes_config_map_v1.inference_gateway[0].metadata[0].namespace
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "inference-gateway" }
    }

    template {
      metadata {
        labels = { app = "inference-gateway" }
        annotations = {
          "config-sha256" = filesha256("${path.module}/inference-gateway.conf")
        }
      }

      spec {
        automount_service_account_token = false

        container {
          name    = "nginx"
          image   = "nginx:1.30.9-alpine"
          command = ["/bin/sh", "-ec"]
          args = [<<-EOT
            for key in "$GATEWAY_API_KEY" "$LITELLM_MASTER_KEY"; do
              case "$key" in
                *[!A-Za-z0-9_-]*) echo 'Gateway keys contain unsupported characters.' >&2; exit 1 ;;
              esac
              if [ "$${#key}" -lt 32 ]; then
                echo 'Gateway keys must contain at least 32 characters.' >&2
                exit 1
              fi
            done
            umask 077
            envsubst '$GATEWAY_API_KEY $LITELLM_MASTER_KEY' < /gateway/default.conf.template > /etc/nginx/conf.d/default.conf
            exec nginx -g 'daemon off;'
          EOT
          ]

          port {
            name           = "http"
            container_port = 8080
          }

          env {
            name = "GATEWAY_API_KEY"
            value_from {
              secret_key_ref {
                name = "inference-gateway-auth"
                key  = "api-key"
              }
            }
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

          readiness_probe {
            http_get {
              path = "/healthz"
              port = "http"
            }
          }

          resources {
            requests = { cpu = "25m", memory = "32Mi" }
            limits   = { cpu = "250m", memory = "128Mi" }
          }

          volume_mount {
            name       = "config"
            mount_path = "/gateway"
            read_only  = true
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map_v1.inference_gateway[0].metadata[0].name
          }
        }
      }
    }
  }

  depends_on = [kubernetes_service_v1.litellm]
}

resource "kubernetes_service_v1" "inference_gateway" {
  count = var.enable_inference_gateway ? 1 : 0

  metadata {
    name      = kubernetes_deployment_v1.inference_gateway[0].metadata[0].name
    namespace = kubernetes_deployment_v1.inference_gateway[0].metadata[0].namespace
  }

  spec {
    type     = "ClusterIP"
    selector = kubernetes_deployment_v1.inference_gateway[0].spec[0].selector[0].match_labels

    port {
      name        = "http"
      port        = 8080
      target_port = "http"
    }
  }
}

resource "kubernetes_ingress_v1" "inference_gateway" {
  count = var.enable_inference_gateway ? 1 : 0

  metadata {
    name      = kubernetes_service_v1.inference_gateway[0].metadata[0].name
    namespace = kubernetes_service_v1.inference_gateway[0].metadata[0].namespace
    annotations = {
      "haproxy.org/ssl-redirect"   = "true"
      "haproxy.org/timeout-server" = "120s"
    }
  }

  spec {
    ingress_class_name = var.runai.ingress_class

    rule {
      host = var.runai.domain

      http {
        path {
          path      = "/v1/chat/completions"
          path_type = "Exact"

          backend {
            service {
              name = kubernetes_service_v1.inference_gateway[0].metadata[0].name
              port {
                name = "http"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [helm_release.ingress]
}
