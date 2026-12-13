

# Check gcloud project values is "cranoak-share-platform"

```bash
## Check Value
gcloud config get-value project

## Set Project if needed
export GCLOUD_PROJECT="cranoak-share-platform"

gcloud config set project "$GCLOUD_PROJECT"

```

# Run Tofu.  

>NOTE: No setenv needed

```bash
# source setenv-tofu-project.sh NO setenv
tofu init
tofu plan -out=tfplan
tofu apply tfplan
```

## Add this backend block:
```hcl
terraform {
    backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/base-network"
  }
}
```

From the bootstrap directory:
```bash
cp terraform.tfstate terraform.tfstate.pre-migration
TF_INPUT=1 tofu init -migrate-state
tofu state list
tofu plan
```

Accept the state-copy prompt. Verify the resources remain tracked and the plan shows **no changes**. Keep the backup secure; use a different prefix for each downstream stack.