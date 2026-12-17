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
      minikube --profile "$CLUSTER_PROFILE" kubectl -- wait \
        --for=condition=Ready node --all --timeout=120s
    EOT
  }
}

output "cluster_profile" {
  value = local.cluster.profile
}
