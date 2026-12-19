resource "helm_release" "control_plane" {
  name             = "runai-backend"
  repository       = local.repository
  chart            = "control-plane"
  version          = local.version
  namespace        = "runai-backend"
  create_namespace = true
  atomic           = true
  wait_for_jobs    = true
  timeout          = 1200

  values = [yamlencode({
    global = {
      domain   = var.runai.domain
      ingress  = { ingressClass = var.runai.ingress_class }
      customCA = { enabled = var.runai.custom_ca }
    }
    tenantsManager = {
      config = {
        adminUsername = var.runai.admin_email
        adminPassword = var.admin_password
      }
    }
  })]

  lifecycle {
    precondition {
      condition     = try(length(trimspace(var.admin_password)) > 0, false)
      error_message = "Set runai_admin_password before enabling the Run:ai control plane."
    }
  }
}

resource "helm_release" "data_plane" {
  count = var.runai.cluster == null ? 0 : 1

  name             = "runai-cluster"
  repository       = local.repository
  chart            = "runai-cluster"
  version          = local.version
  namespace        = "runai"
  create_namespace = true
  atomic           = true
  wait_for_jobs    = true
  timeout          = 1200

  values = [yamlencode({
    global = {
      customCA = { enabled = var.runai.custom_ca }
    }
    controlPlane = {
      url            = var.runai.cluster.control_plane_url
      bootstrapToken = var.bootstrap_token
    }
    cluster = {
      uid = var.runai.cluster.uid
      url = var.runai.cluster.url
    }
    clusterConfig = {
      global = {
        ingress          = { ingressClass = var.runai.ingress_class }
        subdomainSupport = false
      }
    }
  })]

  depends_on = [helm_release.control_plane]

  lifecycle {
    precondition {
      condition     = try(length(trimspace(var.bootstrap_token)) > 0, false)
      error_message = "Set runai_bootstrap_token before enabling the Run:ai data plane."
    }
  }
}
