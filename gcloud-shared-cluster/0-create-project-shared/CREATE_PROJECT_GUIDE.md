

### Set values

```bash
export ZONE="us-east1-b"
export PROJECT_ID="cranoak-share-platform"
export PROJECT_ID="cranoak-share-platform"
export PROJECT_NAME=$(
  gcloud projects describe "$PROJECT_ID" \
    --format="value(name)"
)


gcloud config set project "$PROJECT_ID"
gcloud config get-value project

gcloud auth application-default set-quota-project cranoak-share-platform 
```

## Run Terraform

```bash
# setenv-tofu-project.sh
source setenv-tofu-project.sh
tofu init
tofu plan -out=tfplan
tofu apply tfplan
```

## Add this backend block:
```hcl
terraform {
  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/0-create-project-shared"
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