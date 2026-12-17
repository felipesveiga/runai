# NVIDIA Run:ai proof of concept

The target is a self-hosted NVIDIA Run:ai deployment with the control plane and data plane on the same Kubernetes cluster. The Terraform configuration provisions the initial single-node Kubernetes cluster through the Minikube CLI.

## Start the Kubernetes cluster

Use Terraform 1.4 or later, [Minikube 1.38.1](https://github.com/kubernetes/minikube/releases/tag/v1.38.1), and a running native Docker Engine accessible through the `default` Docker context. Cluster settings are in [locals.tf](locals.tf).

```sh
terraform init
terraform apply
DOCKER_CONTEXT=default minikube -p runai-poc kubectl -- get nodes
```

The local baseline uses Kubernetes 1.35.1 and containerd with 8 CPUs and 12 GiB of memory. It is sized for Kubernetes bring-up. Deploying both Run:ai planes requires additional CPU, memory, and storage, along with a supported GPU setup. [Control plane requirements](https://run-ai-docs.nvidia.com/self-hosted/getting-started/installation/install-using-helm/cp-system-requirements) · [Data plane requirements](https://run-ai-docs.nvidia.com/self-hosted/getting-started/installation/install-using-helm/system-requirements)

Terraform records the bootstrap and reruns it when cluster settings change. Minikube owns the profile lifecycle and may require profile recreation for some settings. After a host restart, run `terraform apply -replace=terraform_data.minikube` if the cluster needs to be started again. Profile deletion is managed explicitly through `minikube delete`.
