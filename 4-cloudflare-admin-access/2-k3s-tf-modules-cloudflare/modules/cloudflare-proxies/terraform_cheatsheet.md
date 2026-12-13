# Terraform Cheat Sheet


```shell
tofu import cloudflare_dns_record.k3s_api_tunnel 0a929672092be8aaf9c5cc48fdf28e41/7a5737924b962adedcbb954935c014ab

tofu import cloudflare_zero_trust_access_application.k3s_api zones/0a929672092be8aaf9c5cc48fdf28e41/c3780a39-cc0b-43fe-bda5-25caa5d08079

tofu plan -out tfplan    # review: DNS record target should update to the NEW tunnel (0e0cb93c-6a72-4cba-9f02-327bffede58a), and the access app's policy should consolidate onto the Terraform-managed policy
tofu apply tfplan

```