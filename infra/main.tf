resource "terraform_data" "minikube" {
  triggers_replace = local.cluster

  provisioner "local-exec" {
    environment = {
      DOCKER_CONTEXT     = local.cluster.docker_context
      CLUSTER_PROFILE    = local.cluster.profile
      KUBERNETES_VERSION = local.cluster.kubernetes_version
      CLUSTER_CPUS       = tostring(local.cluster.cpus)
      CLUSTER_MEMORY     = tostring(local.cluster.memory_mib)
    }

    command = <<-EOT
      set -eu
      minikube start --profile "$CLUSTER_PROFILE" --keep-context \
        --driver docker --container-runtime containerd \
        --kubernetes-version "$KUBERNETES_VERSION" \
        --cpus "$CLUSTER_CPUS" --memory "$CLUSTER_MEMORY" \
        --wait-timeout 5m
      minikube --profile "$CLUSTER_PROFILE" kubectl -- --context "$CLUSTER_PROFILE" wait \
        --for=condition=Ready node --all --timeout=120s
    EOT
  }
}

module "addons" {
  source = "./addons"
  count  = var.runai == null ? 0 : 1

  runai                    = var.runai
  admin_password           = var.runai_admin_password
  bootstrap_token          = var.runai_bootstrap_token
  enable_litellm           = var.enable_litellm
  enable_inference_gateway = var.enable_inference_gateway

  depends_on = [terraform_data.minikube]
}
