

```bash
gcloud compute firewall-rules list \
  --project="cranoaklabs-org-ckad-trial300" \
  --filter="network=default" \
  --format="value(name)"

gcloud compute firewall-rules delete \
  $(gcloud compute firewall-rules list --project="cranoaklabs-org-ckad-trial300" --filter="network=default" --format="value(name)") \
  --project="cranoaklabs-org-ckad-trial300" \
  --quiet

gcloud compute networks delete default \
  --project="cranoaklabs-org-ckad-trial300" \
  --quiet

gcloud compute networks delete default \
  --project="cranoaklabs-org-ckad-trial300" \
  --quiet

gcloud compute networks list --project="cranoaklabs-org-ckad-trial300" --format="value(name)"
```

```bash
gcloud compute disks list \
  --project="cranoaklabs-org-ckad-trial300" \
  --filter="-users:*"

```