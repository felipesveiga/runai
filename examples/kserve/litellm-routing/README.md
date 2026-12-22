# LiteLLM routing smoke test

The test expects the `qwen-cpu` InferenceService to be ready in the `runai-poc` project namespace. It deploys a second InferenceService from the same model manifest and runs LiteLLM in a Kubernetes Job. The proxy listens on localhost inside the job, and both model endpoints remain internal.

From the repository root:

```sh
terraform -chdir=examples/kserve/litellm-routing init
terraform -chdir=examples/kserve/litellm-routing apply
kubectl --context runai-poc -n default logs job/litellm-routing-smoke
```

Each request uses the `code-model` alias. The test reads the `x-litellm-model-id` response header and succeeds when both deployments have served at least one completion. It does not require a provider key.

To test two existing predictors, add `-var=existing_replica=qwen-cpu-replica` to the apply and destroy commands. The job uses both existing services and Terraform manages only the job and its config.

Remove the test resources after checking the results:

```sh
terraform -chdir=examples/kserve/litellm-routing destroy
```
