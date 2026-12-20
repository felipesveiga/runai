resource "helm_release" "monitoring" {
  name             = "prometheus"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "88.6.5"
  namespace        = "monitoring"
  create_namespace = true
  atomic           = true
  timeout          = 600

  values = [yamlencode({
    grafana = { enabled = false }
  })]
}
