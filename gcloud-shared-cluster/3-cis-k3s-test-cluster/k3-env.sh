#!/usr/bin/env bash

export ZONE="us-east1-b"
export PROJECT_ID="cranoak-share-platform"
export PROJECT_NAME="cranoak-share-platform"
#export PROJECT_NAME=$(
#   gcloud projects describe "$PROJECT_ID" \
#     --format="value(name)"
# )

#gcloud config set project "$PROJECT_ID"
gcloud config get-value project

## this takes to long
# echo "Project ID:   $(gcloud projects describe "$PROJECT_ID" --format='value(projectId)')"
# echo "Project Name: $(gcloud projects describe "$PROJECT_ID" --format='value(name)')"
# echo "Project Num:  $(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"


export KUBECONFIG=~/.kube/gcp-k3s-config

export CONTROLPLANE_IP="$(gcloud compute instances describe k3s-vm --project="$PROJECT_ID" --zone="$ZONE" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"


echo "***** SSH PORT FORWARD COMMAND *****"
echo "ssh  -L 6443:127.0.0.1:6443 rocky@$CONTROLPLANE_IP"

echo "***** Check Cluster *****"


echo "kubectl get nodes"