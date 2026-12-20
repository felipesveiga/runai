# NVIDIA Run:ai proof of concept

The target is a self-hosted NVIDIA Run:ai deployment with the control plane and data plane on the same Kubernetes cluster. The Terraform configuration provisions the initial single-node Kubernetes cluster through the Minikube CLI.

## Start the Kubernetes cluster

Use Terraform 1.4 or later, [Minikube 1.38.1](https://github.com/kubernetes/minikube/releases/tag/v1.38.1), and a running native Docker Engine accessible through the `default` Docker context. Cluster settings are in [infra/locals.tf](infra/locals.tf). Run Terraform commands from `infra/`.

```sh
terraform init
terraform apply
kubectl config use-context runai-poc
kubectl get nodes
```

The local baseline uses Kubernetes 1.35.1 and containerd with 8 CPUs and 12 GiB of memory. It is sized for Kubernetes bring-up. Check CPU, memory, and disk capacity for both planes before deploying Run:ai. [Run:ai 3.0 infrastructure requirements](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/system-requirements/infrastructure-requirements)

Terraform records the bootstrap and reruns it when cluster settings change. Minikube owns the profile lifecycle and may require profile recreation for some settings. After a host restart, run `terraform apply -replace=terraform_data.minikube` if the cluster needs to be started again. Profile deletion is managed explicitly through `minikube delete`.

## Deploy Run:ai with Terraform

The [addons module](infra/addons/main.tf) uses the HashiCorp Helm provider to fetch and install the public Run:ai 3.0.30 charts. It targets the same Kubernetes context as the Minikube profile, installs the Prometheus Operator and its CRDs through kube-prometheus-stack, and omits the GPU Operator for the CPU-only proof of concept.

Terraform deploys HAProxy on the Minikube node and creates the `runai-backend-tls` secret, a local CA, and Run:ai's CA bundle secrets. Set the domain to a hostname that resolves to the Minikube node IP. For the local Docker profile at `192.168.49.2`, `runai.192-168-49-2.sslip.io` resolves to that node without editing the host's DNS configuration. [Networking setup](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/system-requirements/networking-setup) · [sslip.io](https://sslip.io/)

Create `runai.tfvars` in `infra/`. Git ignores this file. Substitute the domain and ingress class configured for this cluster and set the initial administrator password.

```hcl
runai = {
  domain        = "runai.192-168-49-2.sslip.io"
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

To verify HTTPS with the local CA, export its public certificate and pass it to curl.

```sh
kubectl --context runai-poc -n runai-backend get secret runai-ca-cert \
  -o 'jsonpath={.data.runai-ca\.pem}' | base64 -d > /tmp/runai-poc-ca.pem
curl --cacert /tmp/runai-poc-ca.pem https://runai.192-168-49-2.sslip.io/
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

If you name the file `terraform.tfvars`, Terraform loads it automatically and you can omit `-var-file`. Git ignores both filenames. Use the same variables file on subsequent plans and applies. Keep it, Terraform state, and saved plan files private. They can contain Helm credentials and local TLS private keys. [Run:ai cluster registration](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/install/manual-helm/install-the-cluster)

## Cluster-local inference

Terraform installs Knative Serving 1.23 and its Kourier gateway. Select **Cluster-local** for a standard inference workload in Run:ai. Its endpoint is reachable inside Kubernetes at `http://<service>.<namespace>.svc.cluster.local`. [Run:ai Knative setup](https://docs.nvidia.com/run-ai/self-hosted/v3.0/documentation/installation-and-configuration/install/manual-helm/prerequisites-and-features#cluster-local-inference)

```sh
kubectl --context runai-poc -n knative-serving wait \
  --for=condition=Ready knativeserving/knative-serving --timeout=10m
```
