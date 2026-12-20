terraform {
  required_version = ">= 1.4, < 2.0"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.1.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.1.0"
    }
  }
}

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = local.cluster.profile
}

provider "helm" {
  kubernetes = {
    config_path    = "~/.kube/config"
    config_context = local.cluster.profile
  }
}
