# Kubernetes Cluster Health Checker and Auto-Healing

Course final project. An automated health checker and auto-healer for Kubernetes, with monitoring, alerting and a dashboard.
- **Health checker:** watches nodes, pods and resource usage.
- **Auto-healer:** fixes common failures such as crash-looping pods, evicted pods and NotReady nodes, and scales workloads when needed.
- **Audit and alerts:** every action is logged and alerts are sent to the team.
- **Dashboard:** Grafana shows health and the healing history.

| Component | Tool |
|---|---|
| Lab infrastructure | AWS EC2 (Terraform), Ubuntu 24.04 |
| Kubernetes | kind: 3 nodes (1 control plane + 2 workers) on the VM |
| Workload being monitored | [GratitudeApp](https://github.com/UnpredictablePrashant/GratitudeApp): 9 microservices + Postgres |
| Metrics | Prometheus, node-exporter, kube-state-metrics, metrics-server |
| Alerts | Alertmanager, sending to Gmail and Slack |
| Dashboard | Grafana |
| Health checker / auto-healer | Python + Kubernetes API, containerised with Docker *(Day 2)* |

---

## Architecture

```
 Laptop (Terraform, AWS CLI, browser)
      │ SSH / HTTP from your IP only
      ▼
 ┌───────────────────── EC2 r6a.large (Ubuntu 24.04)   ─────────────────────┐
 │  Docker ─ kind cluster "hc"                                             │
 │   ┌ control-plane ┐  ┌ worker ┐  ┌ worker2 ┐                             │
 │   ns gratitude   : GratitudeApp (client, api-gateway, gRPC services, PG)│
 │   ns monitoring  : Prometheus · Alertmanager · Grafana · exporters     │
 │   ns healer      : health checker + auto-healer (Day 2)                 │
 │  Host ports: 80 app · 30300 Grafana · 30090 Prometheus · 30093 AM       │
 └─────────────────────────────────────────────────────────────────────────┘
```

## Repository layout

```
terraform/            VPC + public subnet, EC2 VM, security group (your IP only), Elastic IP, key pair, optional AWS Budget
bootstrap/            user_data: installs Docker, kind, kubectl, Helm on first boot
cluster/              kind cluster config (1 control plane + 2 workers, host port mappings)
monitoring/           kube-prometheus-stack Helm values
apps/gratitude/       GratitudeApp manifests adapted for kind (kustomize)
scripts/              VM-side setup scripts + vm.sh (start/stop/ssh from the laptop)
docs/screenshots/     evidence for the submission
```

---

## Day 1: provision the lab and deploy the monitoring stack

### 0. Prerequisites (laptop, Git Bash)

```bash
aws sts get-caller-identity          # AWS CLI works
terraform -version                   # Terraform >= 1.6
aws ec2 describe-vpcs --region ap-south-1 --query 'Vpcs[?IsDefault].VpcId' --output text   # EC2 permissions + default VPC
```
The last command should print a `vpc-...` id. If it says `UnauthorizedOperation`, the IAM user needs EC2 permissions. For the lab, attach `AmazonEC2FullAccess`, and `AWSBudgetsActionsWithAWSResourceControlAccess` if you want the budget alert.

### 1. Create the VM (laptop)

```bash
git clone https://github.com/Sadik247/Kubernetes-health-checker.git
cd Kubernetes-health-checker/terraform
cp terraform.tfvars.example terraform.tfvars    # optional: set budget_email
terraform init
terraform validate
terraform plan
terraform apply                                  # type yes
terraform output
```
Terraform detects your public IP automatically and opens the ports only to that IP. If your IP changes later (home Wi-Fi reconnects, a different network), run `terraform apply` again to update the security group.

### 2. Log in and wait for the bootstrap (about 3–5 minutes after apply)

```bash
cd ..                                   # repo root
scripts/vm.sh ssh
# on the VM:
sudo tail -f /var/log/k8s-hc-bootstrap.log     # wait for "Bootstrap finished", then Ctrl+C
exit                                           # log out and back in so the docker group applies
```

### 3. Build the cluster and the stack (on the VM)

```bash
git clone https://github.com/Sadik247/Kubernetes-health-checker.git
cd Kubernetes-health-checker
scripts/01-create-cluster.sh         # kind (3 nodes), metrics-server, ingress-nginx  (~4 min)
scripts/02-install-monitoring.sh     # Prometheus, Alertmanager, Grafana             (~5 min)
scripts/03-deploy-app.sh             # GratitudeApp                                   (~3 min)
scripts/status.sh
```

### 4. Verify in the browser

| What | URL | Notes |
|---|---|---|
| GratitudeApp | `http://<public_ip>` | |
| Grafana | `http://<public_ip>:30300` | User `admin`. Get the password with `kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' \| base64 -d` |
| Prometheus | `http://<public_ip>:30090` | Status → Targets should be mostly UP |
| Alertmanager | `http://<public_ip>:30093` | |

Screenshots for Day 1 (save in `docs/screenshots/`):
1. `kubectl get nodes -o wide` (3 nodes Ready)
2. `kubectl get pods -A`
3. Grafana → Dashboards → *Kubernetes / Compute Resources / Cluster*
4. Prometheus → Status → Targets
5. GratitudeApp home page

### 5. End of day: stop the VM (laptop)

```bash
scripts/vm.sh stop
```
Next day: run `scripts/vm.sh start`, then `scripts/vm.sh ssh`, then `cd Kubernetes-health-checker && git pull && scripts/00-resume.sh`.

---

## Cost optimization

| Decision | Effect |
|---|---|
| One VM running a 3-node **kind** cluster instead of EKS for development | No EKS control-plane fee (about $0.10/h) and no separate worker VMs |
| Own VPC with one public subnet, **no NAT gateway** | Avoids about $0.056/h NAT charge. The VM reaches the internet through the free internet gateway |
| `r6a.large` (2 vCPU / 16 GiB, about $0.07/h in Mumbai) | The workload is memory-bound, so a memory-optimised `.large` gives the 16 GiB needed at a lower price than a 4-vCPU general-purpose instance. It also fits the lab account policy, which blocks `*.xlarge` and larger |
| Regular Availability Zone only (Local Zones excluded) | Local Zones cost more and offer fewer instance types |
| Stop the VM when not working (`scripts/vm.sh stop`) | Compute billing stops. Only the 40 GB gp3 disk and the Elastic IP are billed |
| `cpu_credits = standard` (only if a `t*` type is chosen) | Avoids "unlimited" burst charges |
| gp3 root volume, 40 GB | Cheapest general-purpose EBS |
| Prometheus retention 3 days / 4 GB, resource limits on every pod | Keeps the cluster within one VM |
| Optional AWS Budget alert (`budget_email`) | Email at 80% and 100% of a $10 monthly budget |
| `terraform destroy` after grading | Nothing left running |
| EKS used only for the short node-autoscaling demo (Day 3), then deleted | Pay for that capability for an hour or two, not for days |

---

## Troubleshooting (Day 1)

| Symptom | Fix |
|---|---|
| `terraform apply`: `UnauthorizedOperation` | The IAM user lacks EC2 permissions. See step 0. If the message says *explicit deny in a service control policy*, decode it with `aws sts decode-authorization-message --encoded-message <msg>`. The lab account blocks `*.xlarge` and larger, hence `r6a.large`. |
| SSH times out | Your public IP changed. Re-run `terraform apply`. Also check `scripts/vm.sh status` shows `running`. |
| `docker: permission denied` on the VM | Log out and back in after the bootstrap, so the `docker` group applies. |
| `kind`/`helm` not found | The bootstrap is still running: `sudo tail -f /var/log/k8s-hc-bootstrap.log` |
| Nodes not back after a VM restart | `scripts/00-resume.sh`. If the cluster is broken, recreate it with `kind delete cluster --name hc` and re-run scripts 01–03. |
| App page shows 503 | `kubectl -n gratitude get pods`. If `client` is not Ready, the image may listen on port 80: change `3000` to `80` for `containerPort`, the probe and `targetPort` in `apps/gratitude/frontend.yaml`, then re-run `scripts/03-deploy-app.sh`. |
| AI features / file upload fail | Expected: they need an OpenAI key and the author's S3 bucket. All other features work. |

---

## Roadmap

- [x] **Day 1:** Terraform VM, kind cluster, Prometheus / Alertmanager / Grafana, GratitudeApp *(Sprint 1, start of Sprint 2)*
- [ ] **Day 2:** Python health checker and auto-healer, RBAC, audit log, healer metrics, alert rules by severity, Gmail + Slack, HPA, failure tests *(Sprints 2, 3, 5, part of 4)*
- [ ] **Day 3:** Grafana dashboards, EKS Cluster Autoscaler demo, final documentation and screenshots *(Sprints 4, 6)*
