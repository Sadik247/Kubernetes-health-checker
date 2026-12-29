#!/usr/bin/env bash
# Run on your LAPTOP (Git Bash) from the repo root.
# Usage: scripts/vm.sh start|stop|status|ssh
# Stopping the VM when you are not working is the main cost saving:
# you then pay only for the EBS disk and the Elastic IP.
set -euo pipefail
cd "$(dirname "$0")/../terraform"

ID=$(terraform output -raw instance_id)
IP=$(terraform output -raw public_ip)
REGION=$(terraform output -raw region 2>/dev/null || echo "ap-south-1")

case "${1:-status}" in
  start)
    aws ec2 start-instances --region "$REGION" --instance-ids "$ID" >/dev/null
    aws ec2 wait instance-running --region "$REGION" --instance-ids "$ID"
    echo "VM running: $IP  (kind containers restart automatically; give it ~2 minutes)" ;;
  stop)
    aws ec2 stop-instances --region "$REGION" --instance-ids "$ID" >/dev/null
    aws ec2 wait instance-stopped --region "$REGION" --instance-ids "$ID"
    echo "VM stopped. Compute billing paused." ;;
  status)
    aws ec2 describe-instances --region "$REGION" --instance-ids "$ID" \
      --query 'Reservations[0].Instances[0].[InstanceId,State.Name,InstanceType]' --output text ;;
  ssh)
    exec ssh -o StrictHostKeyChecking=accept-new -i k8s-health-checker.pem "ubuntu@$IP" ;;
  *)
    echo "usage: $0 start|stop|status|ssh"; exit 1 ;;
esac
