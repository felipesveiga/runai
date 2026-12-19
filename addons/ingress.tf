resource "helm_release" "ingress" {
  name             = "haproxy"
  repository       = "https://haproxytech.github.io/helm-charts"
  chart            = "kubernetes-ingress"
  version          = "1.54.4"
  namespace        = "haproxy-controller"
  create_namespace = true
  atomic           = true
  timeout          = 300

  values = [yamlencode({
    controller = {
      kind         = "DaemonSet"
      ingressClass = var.runai.ingress_class
      ingressClassResource = {
        name = var.runai.ingress_class
      }
      daemonset = {
        useHostPort = true
      }
      service = {
        type = "ClusterIP"
      }
      config = {
        ssl-certificate   = "${kubernetes_secret_v1.runai_tls.metadata[0].namespace}/${kubernetes_secret_v1.runai_tls.metadata[0].name}"
        ssl-redirect-port = "443"
      }
    }
  })]
}
