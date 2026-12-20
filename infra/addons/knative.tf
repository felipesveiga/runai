resource "helm_release" "knative_operator" {
  name             = "knative-operator"
  repository       = "https://knative.github.io/operator"
  chart            = "knative-operator"
  version          = "1.23.1"
  namespace        = "knative-operator"
  create_namespace = true
  atomic           = true
  timeout          = 600
}

resource "helm_release" "knative_serving" {
  name             = "knative-serving"
  chart            = "${path.module}/charts/knative-serving"
  namespace        = "knative-serving"
  create_namespace = true
  atomic           = true
  timeout          = 600

  depends_on = [helm_release.knative_operator]
}
