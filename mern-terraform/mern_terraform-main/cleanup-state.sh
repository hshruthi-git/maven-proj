#!/bin/bash

# ========================================
# Terraform State Cleanup Script
# ========================================
# Use this when Terraform state is out of sync with AWS
# and you're getting validation errors for orphaned resources

set -e

echo "=========================================="
echo "Terraform State Cleanup Utility"
echo "=========================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if terraform is available
if ! command -v terraform &> /dev/null; then
    echo -e "${RED}Error: terraform command not found${NC}"
    exit 1
fi

echo -e "${YELLOW}Current resources in state:${NC}"
terraform state list
echo ""

# Ask for confirmation
read -p "Do you want to remove ALL managed resources from state? (yes/no): " confirm
if [ "$confirm" != "yes" ]; then
    echo -e "${RED}Cleanup cancelled${NC}"
    exit 0
fi

echo ""
echo -e "${YELLOW}Removing resources from state...${NC}"

# Get list of all resources (excluding data sources)
resources=$(terraform state list | grep -v "^data\.")

if [ -z "$resources" ]; then
    echo -e "${GREEN}No managed resources found in state${NC}"
    exit 0
fi

# Remove each resource
echo "$resources" | while read -r resource; do
    echo "  Removing: $resource"
    terraform state rm "$resource" 2>/dev/null || echo "    Failed to remove $resource"
done

echo ""
echo -e "${GREEN}State cleanup complete!${NC}"
echo ""
echo -e "${YELLOW}Remaining state items (should only be data sources):${NC}"
terraform state list
echo ""
echo -e "${GREEN}You can now run:${NC}"
echo "  terraform plan   # to see what will be created fresh"
echo "  terraform apply  # to create resources"
