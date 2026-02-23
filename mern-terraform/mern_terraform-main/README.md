# MERN 3-Tier Infrastructure with Terraform Cloud

Production-grade ALB setup for Kubernetes clusters using Terraform Cloud state management.

## 🎯 What This Does

Automates AWS infrastructure for MERN stack:
- **2 Application Load Balancers** (frontend + backend)
- **Auto-registers K8s nodes** as targets
- **Security groups** with proper ingress/egress
- **Route53 DNS** with SSL/TLS (ACM certificates)
- **Zero K8s disruption** - only adds ALBs, never touches cluster

## 📋 Prerequisites

```bash
# Required tools
terraform >= 1.0
aws-cli configured
Existing K8s cluster with nodes tagged (k8s=prod)
ACM certificates in same region as cluster
```

## 🚀 Quick Start

### 1. Clone & Configure
```bash
git clone <repo>
cd mern_terraform
cp terraform.tfvars.example terraform.tfvars
```

### 2. Update `terraform.tfvars`
```hcl
aws_region   = "ap-south-1"              # Your K8s region
domain_name  = "yourdomain.com"
target_instance_tag_key   = "k8s"       # Tag on your nodes
target_instance_tag_value = "prod"
frontend_certificate_arn  = "arn:aws:acm:..."
backend_certificate_arn   = "arn:aws:acm:..."
ingress_nodeport         = 32580         # NGINX Ingress NodePort
```

### 3. Login to Terraform Cloud
```bash
terraform login
# Opens browser → Generate token → Paste back
```

### 4. Deploy
```bash
terraform init
terraform plan     # Review changes
terraform apply    # Deploy (takes 3-5 min)
```

### 5. Verify
```bash
# Check ALBs created
aws elbv2 describe-load-balancers --region ap-south-1 | grep mern-3tier

# Test DNS
curl https://yourdomain.com
curl https://backend.yourdomain.com/api/health
```

## 🏢 Terraform Cloud - Production Setup

### How to Register (1-time setup)

1. **Sign up**: https://app.terraform.io/signup
2. **Create Organization**: `your-company-name`
3. **Generate Token**: Settings → Tokens → Create API Token
4. **Login locally**: `terraform login` (paste token)

### Key Concepts (Interview Ready)

| Term | What It Is | Real Use Case |
|------|-----------|---------------|
| **Organization** | Top-level container | One per company (e.g., "acme-corp") |
| **Workspace** | Environment-specific state | `prod`, `staging`, `dev` - separate states |
| **Run** | Single terraform operation | Each `apply`/`destroy` = 1 run with logs |
| **State** | Current infrastructure snapshot | Stored remotely, locked during operations |
| **Project** | Logical grouping of workspaces | e.g., "frontend-infra", "backend-infra" |

### How Companies Use in Production

#### Pattern 1: Jenkins + Terraform Cloud (Most Common)
```groovy
// Jenkinsfile
pipeline {
    agent any
    environment {
        TF_CLOUD_TOKEN = credentials('terraform-cloud-token')
    }
    stages {
        stage('Plan') {
            steps {
                sh 'terraform plan -out=tfplan'
            }
        }
        stage('Approve') {
            steps {
                input 'Deploy to production?'
            }
        }
        stage('Apply') {
            steps {
                sh 'terraform apply tfplan'
            }
        }
    }
}
```

**Real workflow I've used:**
1. Developer pushes to `main` branch
2. Jenkins webhook triggers
3. Terraform Cloud runs plan remotely
4. Slack notification with plan summary
5. Senior dev approves in Jenkins
6. Terraform Cloud applies changes
7. State automatically saved with version history

#### Pattern 2: GitLab CI + Terraform Cloud
```yaml
# .gitlab-ci.yml
terraform_apply:
  stage: deploy
  script:
    - terraform init
    - terraform apply -auto-approve
  only:
    - main
  environment:
    name: production
```

#### Pattern 3: GitHub Actions (Startups/Modern Setups)
```yaml
# .github/workflows/terraform.yml
- name: Terraform Apply
  run: terraform apply -auto-approve
  env:
    TF_TOKEN_app_terraform_io: ${{ secrets.TF_CLOUD_TOKEN }}
```

### Why Terraform Cloud in Production?

**Interview Points:**

✅ **Remote State Management**
- No `.tfstate` in Git (security risk)
- Team collaboration without conflicts
- Automatic state locking

✅ **Audit Trail**
- Every change tracked with who/when/what
- Compliance teams love this
- Easy rollback to any previous state

✅ **Access Control**
- Team-based permissions (who can apply/destroy)
- Separate workspaces for dev/staging/prod
- Token-based auth for CI/CD

✅ **Policy as Code** (Sentinel)
- Prevent costly mistakes (e.g., no `t3.2xlarge` in dev)
- Enforce tagging standards
- Cost estimation before apply

✅ **Cost Estimation**
- See AWS bill impact before applying
- "This change will cost $250/month"

### Workspace Strategy (Real Experience)

```
Organization: acme-corp
├── Project: frontend-infrastructure
│   ├── Workspace: frontend-prod     (auto-apply disabled)
│   ├── Workspace: frontend-staging  (auto-apply enabled)
│   └── Workspace: frontend-dev      (auto-apply enabled)
└── Project: backend-infrastructure
    ├── Workspace: backend-prod
    ├── Workspace: backend-staging
    └── Workspace: backend-dev
```

**Interview Story:**
> "In my previous project, we used separate workspaces for each environment. Dev and staging had auto-apply enabled through CI/CD, but production required manual approval. The Terraform Cloud dashboard showed cost estimates before applying - once it flagged a $2000/month RDS instance someone accidentally configured. State was locked automatically when someone was applying changes, preventing conflicts."

## 🔧 Common Operations

### Check Current State
```bash
terraform state list
terraform state show module.frontend_alb.aws_lb.this
```

### Update Single Resource
```bash
# Change certificate ARN in terraform.tfvars
terraform apply -target=module.frontend_alb
```

### Destroy Everything (Safe - K8s untouched)
```bash
terraform destroy  # Removes ALBs, keeps K8s cluster
```

### Emergency Cleanup
```bash
./cleanup-state.sh  # Fix state issues
./cleanup-aws.sh    # Delete orphaned AWS resources
```

## 🎤 Interview Questions I've Been Asked

**Q: How do you handle Terraform state in a team?**
> "We use Terraform Cloud workspaces with remote state. Each environment (dev/staging/prod) has its own workspace. State locking prevents conflicts when multiple engineers work simultaneously. The state is encrypted at rest and team members need specific permissions to modify production."

**Q: How do you integrate Terraform with CI/CD?**
> "In our Jenkins pipeline, we authenticate using a Terraform Cloud API token stored in Jenkins credentials. On PR merge to main, Jenkins triggers a terraform plan in Terraform Cloud. The plan output is posted to Slack. For production, we require manual approval before terraform apply. All operations are logged in Terraform Cloud for audit."

**Q: What if terraform apply fails midway?**
> "Terraform maintains state consistency. If apply fails, partially created resources are in state. We check the error, fix the issue (usually IAM permissions or resource conflicts), and run apply again - it continues from where it failed. Terraform Cloud keeps run history, so we can see exactly what failed."

**Q: How do you prevent accidental deletions?**
> "Multiple layers: 1) Terraform Cloud has team permissions - only senior devs can apply to prod. 2) We use lifecycle rules with prevent_destroy for critical resources like RDS. 3) Prod workspace requires manual approval in Jenkins. 4) Sentinel policies block destructive changes during business hours."

**Q: Cost optimization with Terraform?**
> "Terraform Cloud's cost estimation feature shows AWS bill impact before apply. We also tag all resources with Environment and CostCenter tags. For non-prod environments, we use terraform destroy on weekends via scheduled Jenkins job to save costs - recreate on Monday morning."

## 📁 Project Structure

```
mern_terraform/
├── main.tf                    # Root module - orchestrates everything
├── provider.tf                # AWS provider + Terraform Cloud config
├── variables.tf               # Input variables
├── outputs.tf                 # Outputs (ALB DNS, ARNs)
├── terraform.tfvars           # Your environment values (gitignored)
├── modules/
│   ├── alb/                   # Load balancer module
│   ├── target-group/          # Target group module
│   ├── route53/               # DNS records module
│   └── security-group/        # Security group module
├── cleanup-state.sh           # Fix state issues
├── cleanup-aws.sh             # Delete AWS resources
├── DEPENDENCIES.md            # Resource creation order
└── CLEANUP_GUIDE.md           # Troubleshooting guide
```

## 🔒 Security Best Practices

```hcl
# .gitignore (CRITICAL)
*.tfstate
*.tfstate.*
.terraform/
terraform.tfvars              # Has secrets!
*.tfvars                      # All tfvars ignored
.terraform.tfstate.lock.info
```

**Never commit:**
- State files (use Terraform Cloud)
- `.tfvars` files (have certificate ARNs, secrets)
- AWS credentials

## 🐛 Troubleshooting

### State Errors
```bash
./cleanup-state.sh  # Removes orphaned resources from state
```

### AWS Resources Don't Exist
```bash
./cleanup-aws.sh    # Deletes actual AWS resources
```

### Region Mismatch
```bash
# Update terraform.tfvars with correct region
# Then: ./cleanup-state.sh && terraform apply
```

### Authentication Issues
```bash
terraform logout
terraform login     # Re-authenticate
```

## 📊 Outputs After Apply

```bash
alb_security_group_id       = "sg-xxxx"
backend_alb_dns             = "mern-3tier-backend-alb-xxx.ap-south-1.elb.amazonaws.com"
backend_domain              = "https://backend.acadcart.com"
frontend_alb_dns            = "mern-3tier-frontend-alb-xxx.ap-south-1.elb.amazonaws.com"
frontend_domain             = "https://acadcart.com"
frontend_www_domain         = "https://www.acadcart.com"
target_instance_count       = 5
target_instance_ids         = ["i-xxx", "i-yyy", ...]
```

## 💡 Tips for Production

1. **Always use Terraform Cloud** - Never store state locally in prod
2. **Separate workspaces** - One per environment
3. **Enable deletion protection** - For ALBs in production
4. **Tag everything** - Environment, CostCenter, ManagedBy
5. **Use modules** - Reusable, tested components
6. **Plan before apply** - Always review changes
7. **Backup state** - Terraform Cloud does this automatically
8. **Document everything** - Comments in code, README updates

## 🤝 Contributing

```bash
# Feature branch workflow
git checkout -b feature/add-waf
# Make changes
terraform fmt        # Format code
terraform validate   # Validate syntax
git commit -am "Add WAF to ALBs"
git push origin feature/add-waf
# Create PR → Review → Merge
```

## 📄 License

MIT

## 🙋 Need Help?

- Terraform Cloud Docs: https://developer.hashicorp.com/terraform/cloud-docs
- AWS ELB Docs: https://docs.aws.amazon.com/elasticloadbalancing/
- Check `CLEANUP_GUIDE.md` for troubleshooting
- Review `DEPENDENCIES.md` for resource order