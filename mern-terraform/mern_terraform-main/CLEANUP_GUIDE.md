# Cleanup Guide

## When Things Go Wrong

If you encounter errors like:
- "not a valid load balancer ARN"
- "drift detected (delete)"
- State is out of sync with AWS

Use these scripts to clean up.

## Scripts Overview

### 1. `cleanup-state.sh` - Clean Terraform State
Removes orphaned resources from Terraform state without touching AWS.

```bash
chmod +x cleanup-state.sh
./cleanup-state.sh
```

**When to use:**
- Terraform state references resources that don't exist in AWS
- Getting validation errors for ARNs
- Resources were manually deleted from AWS

**What it does:**
- Lists all resources in state
- Removes managed resources (keeps data sources)
- Leaves your AWS infrastructure untouched

### 2. `cleanup-aws.sh` - Delete AWS Resources
Actually deletes AWS resources matching your project name.

```bash
chmod +x cleanup-aws.sh
./cleanup-aws.sh
```

**When to use:**
- Want to delete ALL project resources from AWS
- Starting completely fresh
- Resources exist in AWS but state is corrupted

**What it does:**
- Deletes ALBs matching project name
- Deletes Target Groups
- Deletes Security Groups
- Lists Route53 records (doesn't delete them)

⚠️ **WARNING**: This actually deletes resources from AWS!

## Common Scenarios

### Scenario 1: State references deleted resources
```bash
# Clean state only
./cleanup-state.sh
terraform plan
terraform apply
```

### Scenario 2: Want to start completely fresh
```bash
# Delete AWS resources first
./cleanup-aws.sh

# Then clean state
./cleanup-state.sh

# Now recreate everything
terraform plan
terraform apply
```

### Scenario 3: Wrong region in state
```bash
# Remove old region resources from state
./cleanup-state.sh

# Update terraform.tfvars with correct region
# Then apply
terraform apply
```

## Manual Cleanup Commands

If scripts don't work, use these manual commands:

### Remove specific resource from state
```bash
terraform state rm module.frontend_alb.aws_lb.this
```

### Remove all ALB resources
```bash
terraform state rm $(terraform state list | grep "aws_lb")
```

### Remove all resources except data sources
```bash
terraform state list | grep -v "^data\." | xargs -n1 terraform state rm
```

### List orphaned AWS resources
```bash
aws elbv2 describe-load-balancers --region us-east-1 | grep mern-3tier
aws elbv2 describe-target-groups --region us-east-1 | grep mern-3tier
aws ec2 describe-security-groups --region us-east-1 --filters "Name=group-name,Values=*mern-3tier*"
```

## Prevention Tips

1. **Always use Terraform Cloud/Backend** - Prevents state divergence
2. **Don't manually delete resources** - Use `terraform destroy`
3. **Lock your region** - Don't switch regions mid-project
4. **Regular state backups** - Keep backups before major changes
5. **Use workspaces** - Separate environments properly

## Emergency: Nuclear Option

If everything is broken beyond repair:

```bash
# Backup current state
cp terraform.tfstate terraform.tfstate.backup

# Delete ALL AWS resources manually
./cleanup-aws.sh

# Remove all state
rm -rf .terraform
rm -f terraform.tfstate*

# Start fresh
terraform init
terraform plan
terraform apply
```

## Your K8s Cluster is Always Safe

These cleanup scripts will NOT:
- Delete your K8s EC2 instances
- Destroy your K8s cluster
- Remove K8s deployments or pods
- Delete your VPC or subnets

They only clean up:
- Load Balancers
- Target Groups
- Security Groups (only ones created by Terraform)
- Route53 records
