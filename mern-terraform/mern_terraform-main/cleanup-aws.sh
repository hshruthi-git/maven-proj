#!/bin/bash

# ========================================
# AWS Resources Cleanup Script
# ========================================
# Use this to manually delete orphaned AWS resources
# that Terraform can't manage anymore

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
PROJECT_NAME="mern-3tier"
REGION="${AWS_REGION:-us-east-1}"

echo "=========================================="
echo "AWS Resources Cleanup Utility"
echo "=========================================="
echo "Project: $PROJECT_NAME"
echo "Region: $REGION"
echo ""

# Check AWS CLI
if ! command -v aws &> /dev/null; then
    echo -e "${RED}Error: aws cli not found${NC}"
    exit 1
fi

echo -e "${YELLOW}This will DELETE AWS resources matching project: $PROJECT_NAME${NC}"
read -p "Are you sure? (type 'delete' to confirm): " confirm
if [ "$confirm" != "delete" ]; then
    echo -e "${RED}Cleanup cancelled${NC}"
    exit 0
fi

echo ""
echo -e "${BLUE}Step 1: Deleting Load Balancers...${NC}"
albs=$(aws elbv2 describe-load-balancers \
    --region $REGION \
    --query "LoadBalancers[?contains(LoadBalancerName, '$PROJECT_NAME')].LoadBalancerArn" \
    --output text)

if [ -n "$albs" ]; then
    for alb in $albs; do
        echo "  Deleting ALB: $alb"
        aws elbv2 delete-load-balancer --load-balancer-arn "$alb" --region $REGION
    done
    echo "  Waiting 30 seconds for ALBs to delete..."
    sleep 30
else
    echo "  No ALBs found"
fi

echo ""
echo -e "${BLUE}Step 2: Deleting Target Groups...${NC}"
tgs=$(aws elbv2 describe-target-groups \
    --region $REGION \
    --query "TargetGroups[?contains(TargetGroupName, '$PROJECT_NAME')].TargetGroupArn" \
    --output text)

if [ -n "$tgs" ]; then
    for tg in $tgs; do
        echo "  Deleting TG: $tg"
        aws elbv2 delete-target-group --target-group-arn "$tg" --region $REGION
    done
else
    echo "  No Target Groups found"
fi

echo ""
echo -e "${BLUE}Step 3: Deleting Security Groups...${NC}"
sgs=$(aws ec2 describe-security-groups \
    --region $REGION \
    --filters "Name=group-name,Values=*$PROJECT_NAME*" \
    --query "SecurityGroups[?GroupName!=\`default\`].GroupId" \
    --output text)

if [ -n "$sgs" ]; then
    echo "  Waiting 10 seconds for dependencies to clear..."
    sleep 10
    for sg in $sgs; do
        echo "  Deleting SG: $sg"
        aws ec2 delete-security-group --group-id "$sg" --region $REGION 2>/dev/null || \
            echo "    Failed (may have dependencies)"
    done
else
    echo "  No Security Groups found"
fi

echo ""
echo -e "${BLUE}Step 4: Cleaning up Route53 records...${NC}"
echo "  NOTE: Route53 records should be deleted manually if needed"
echo "  They won't be deleted automatically to prevent DNS issues"

echo ""
echo -e "${GREEN}AWS cleanup complete!${NC}"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "  1. Run: ./cleanup-state.sh    # Clean Terraform state"
echo "  2. Run: terraform plan        # Verify clean state"
echo "  3. Run: terraform apply       # Create resources fresh"
