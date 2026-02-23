# Terraform Resource Dependencies

## What Gets Created (in order)
1. **Data Sources** - Queries existing AWS resources
   - Default VPC
   - Public subnets
   - K8s node instances (by tag: `k8s=prod`)

2. **Security Groups**
   - `alb_security_group` - Allows HTTP/HTTPS from internet
   - `instances_security_group` - Allows traffic from ALB to K8s nodes

3. **Target Groups**
   - `frontend_target_group` - Routes to K8s nodes on port 32580
   - `backend_target_group` - Routes to K8s nodes on port 32580

4. **Application Load Balancers**
   - `frontend_alb` - Public ALB for frontend (acadcart.com)
   - `backend_alb` - Public ALB for backend (backend.acadcart.com)

5. **ALB Listeners**
   - HTTP listeners (redirect to HTTPS)
   - HTTPS listeners (forward to target groups)

6. **Route53 DNS Records**
   - `frontend_dns` - acadcart.com → Frontend ALB
   - `backend_dns` - backend.acadcart.com → Backend ALB
   - www.acadcart.com (if enabled)

7. **Instance Configuration**
   - Attach security group to existing K8s nodes
   - Register instances to target groups

## What Gets Destroyed (in reverse order)
1. **Route53 Records** - DNS entries removed
2. **ALB Listeners** - HTTPS/HTTP listeners deleted
3. **Application Load Balancers** - ALBs destroyed
4. **Detach from Instances**
   - Deregister instances from target groups
   - Remove security group from instances
5. **Target Groups** - Destroyed after deregistration
6. **Security Groups** - Deleted last

## Your K8s Cluster is SAFE
- **EC2 Instances**: Not managed by Terraform (only referenced via data source)
- **VPC/Subnets**: Uses existing default VPC (not created/destroyed)
- **EKS/K8s Resources**: Not managed by this Terraform code

## What Gets Modified on Your K8s Nodes
- **Security Group**: Added to allow ALB traffic (removed on destroy)
- **Target Group Registration**: Added to ALBs (removed on destroy)
- **No changes to**: K8s cluster, pods, deployments, or node configuration

## Destroy Process
```bash
terraform destroy
```

The destroy provisioner in `null_resource.attach_sg_to_instances` ensures:
1. Instances are deregistered from target groups before deletion
2. Security group is detached from instances before deletion
3. Your K8s nodes remain untouched and running
