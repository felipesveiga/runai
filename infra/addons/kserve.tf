locals {
  kserve_version = "v0.21.0"
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "oci://quay.io/jetstack/charts"
  chart            = "cert-manager"
  version          = "v1.22.0"
  namespace        = "cert-manager"
  create_namespace = true
  atomic           = true
  wait_for_jobs    = true
  timeout          = 600

  values = [yamlencode({
    crds = { enabled = true }
  })]
}

resource "helm_release" "kserve_crds" {
  name             = "kserve-crd"
  repository       = "oci://ghcr.io/kserve/charts"
  chart            = "kserve-crd"
  version          = local.kserve_version
  namespace        = "kserve"
  create_namespace = true
  atomic           = true
  timeout          = 600
}

resource "helm_release" "kserve" {
  name       = "kserve-resources"
  repository = "oci://ghcr.io/kserve/charts"
  chart      = "kserve-resources"
  version    = local.kserve_version
  namespace  = helm_release.kserve_crds.namespace
  atomic     = true
  timeout    = 600

  values = [yamlencode({
    kserve = {
      controller = {
        deploymentMode = "Standard"
        gateway        = { disableIngressCreation = true }
      }
    }
  })]

  depends_on = [helm_release.cert_manager]
}

resource "helm_release" "kserve_runtimes" {
  name       = "kserve-runtime-configs"
  repository = "oci://ghcr.io/kserve/charts"
  chart      = "kserve-runtime-configs"
  version    = local.kserve_version
  namespace  = helm_release.kserve.namespace
  atomic     = true
  timeout    = 600

  values = [yamlencode({
    kserve = { servingruntime = { enabled = true } }
  })]
}
