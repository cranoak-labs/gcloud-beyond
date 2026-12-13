#cloud-config

# Node preparation and k3s installation are owned by Ansible.
packages:
  - python3

final_message: "Cloud-init finished. Check its status, then run ansible/cluster-bootstrap.yml to install the cluster."

# sudo apt-get update && sudo apt-get install -y python3
# python3 --version