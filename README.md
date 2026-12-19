# NVIDIA Run:ai proof of concept

The target is a self-hosted NVIDIA Run:ai deployment with the control plane and data plane on the same Kubernetes cluster. The Terraform configuration provisions the initial single-node Kubernetes cluster through the Minikube CLI.

## Start the Kubernetes cluster

Use Terraform 1.4 or later, [Minikube 1.38.1](https://github.com/kubernetes/minikube/releases/tag/v1.38.1), and a running native Docker Engine accessible through the `default` Docker context. Cluster settings are in [locals.tf](locals.tf).

```sh
terraform init
terraform apply
kubectl config use-context runai-poc
kubectl get nodes
```

The local baseline uses Kubernetes 1.35.1 and containerd with 8 CPUs and 12 GiB of memory. It is sized for Kubernetes bring-up. Check CPU, memory, and disk capacity for both planes before deploying Run:ai. [Run:ai 3.0 infrastructure requirements](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/system-requirements/infrastructure-requirements)

Terraform records the bootstrap and reruns it when cluster settings change. Minikube owns the profile lifecycle and may require profile recreation for some settings. After a host restart, run `terraform apply -replace=terraform_data.minikube` if the cluster needs to be started again. Profile deletion is managed explicitly through `minikube delete`.

## Deploy Run:ai with Terraform

The [addons module](addons/main.tf) uses the HashiCorp Helm provider to fetch and install the public Run:ai 3.0.30 charts. It targets the same Kubernetes context as the Minikube profile and omits the GPU Operator for the CPU-only proof of concept.

Prepare an ingress controller, a DNS name that resolves to it, and the `runai-backend-tls` Kubernetes secret in the `runai-backend` namespace. For a private CA, follow NVIDIA's instructions for the CA secret and set `custom_ca = true`. [Networking setup](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/system-requirements/networking-setup) · [Helm prerequisites](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/install/manual-helm/preparations)

Create `runai.tfvars` in the repository root. Git ignores this file. Substitute the domain and ingress class configured for this cluster and set the initial administrator password.

```hcl
runai = {
  domain        = "runai.example.test"
  ingress_class = "haproxy"
  admin_email   = "admin@example.test"
}

runai_admin_password = "<initial administrator password>"
```

Install the control plane.

```sh
terraform init
terraform apply -var-file=runai.tfvars
```

In the Run:ai UI, choose **Same as the control plane**. Copy `cluster.uid`, `cluster.url`, and `controlPlane.url` from the generated command into a `cluster` block inside `runai` in `runai.tfvars`.

```hcl
cluster = {
  uid               = "<cluster.uid>"
  url               = "<cluster.url>"
  control_plane_url = "<controlPlane.url>"
}
```

Add the generated bootstrap token at the top level of `runai.tfvars`.

```hcl
runai_bootstrap_token = "<generated bootstrap token>"
```

Apply again, then verify that the cluster appears as **Connected** in the UI.

```sh
terraform apply -var-file=runai.tfvars
kubectl --context runai-poc get pods -n runai-backend
kubectl --context runai-poc get pods -n runai
```

If you name the file `terraform.tfvars`, Terraform loads it automatically and you can omit `-var-file`. Git ignores both filenames. Use the same variables file on subsequent plans and applies. Keep it, Terraform state, and saved plan files private. They can contain Helm credentials. [Run:ai cluster registration](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/install/manual-helm/install-the-cluster)
