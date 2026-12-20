locals {
  cluster = {
    profile            = "runai-poc"
    docker_context     = "default"
    kubernetes_version = "v1.35.1"
    cpus               = 8
    memory_mib         = 12288
  }
}
