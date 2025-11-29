#!/bin/bash

# Warm Standby DR Architecture - CloudFormation Deployment Script

set -e

# Configuration
STACK_NAME="warm-standby-dr"
PRIMARY_REGION="us-east-1"
SECONDARY_REGION="us-west-2"
DOMAIN_NAME="example.com"
PROJECT_NAME="warm-standby-dr"

# Parameters
DB_MASTER_USERNAME="admin"
DB_MASTER_PASSWORD=""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    print_status "Checking prerequisites..."

    # Check if AWS CLI is installed
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        exit 1
    fi

    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured"
        exit 1
    fi

    print_status "Prerequisites check passed"
}

get_db_password() {
    if [ -z "$DB_MASTER_PASSWORD" ]; then
        echo -n "Enter Aurora master password (minimum 8 characters): "
        read -s DB_MASTER_PASSWORD
        echo

        if [ ${#DB_MASTER_PASSWORD} -lt 8 ]; then
            print_error "Password must be at least 8 characters long"
            exit 1
        fi
    fi
}

deploy_primary_region() {
    print_status "Deploying primary region infrastructure in ${PRIMARY_REGION}..."

    aws cloudformation deploy \
        --template-file primary-region.yaml \
        --stack-name "${STACK_NAME}-primary" \
        --region "${PRIMARY_REGION}" \
        --parameter-overrides \
            ProjectName="${PROJECT_NAME}" \
            Environment="production" \
            VpcCidr="10.1.0.0/16" \
            DBMasterUsername="${DB_MASTER_USERNAME}" \
            DBMasterPassword="${DB_MASTER_PASSWORD}" \
            InstanceTypeFrontend="t3.medium" \
            InstanceTypeApplication="t3.large" \
            AuroraInstanceClass="db.r6g.large" \
            MinCapacity="2" \
            MaxCapacity="10" \
        --capabilities CAPABILITY_IAM \
        --no-fail-on-empty-changeset

    if [ $? -eq 0 ]; then
        print_status "Primary region deployment completed successfully"
    else
        print_error "Primary region deployment failed"
        exit 1
    fi
}

get_primary_outputs() {
    print_status "Getting primary region outputs..."

    GLOBAL_CLUSTER_ID=$(aws cloudformation describe-stacks \
        --stack-name "${STACK_NAME}-primary" \
        --region "${PRIMARY_REGION}" \
        --query 'Stacks[0].Outputs[?OutputKey==`GlobalClusterIdentifier`].OutputValue' \
        --output text)

    PRIMARY_ALB_DNS=$(aws cloudformation describe-stacks \
        --stack-name "${STACK_NAME}-primary" \
        --region "${PRIMARY_REGION}" \
        --query 'Stacks[0].Outputs[?OutputKey==`ALBDNSName`].OutputValue' \
        --output text)

    PRIMARY_ALB_ZONE=$(aws cloudformation describe-stacks \
        --stack-name "${STACK_NAME}-primary" \
        --region "${PRIMARY_REGION}" \
        --query 'Stacks[0].Outputs[?OutputKey==`ALBZoneId`].OutputValue' \
        --output text)

    print_status "Global Cluster ID: ${GLOBAL_CLUSTER_ID}"
    print_status "Primary ALB DNS: ${PRIMARY_ALB_DNS}"
}

deploy_secondary_region() {
    print_status "Deploying secondary region infrastructure in ${SECONDARY_REGION}..."

    # Note: This is simplified - in practice, you'd need to create a separate template
    # for the secondary region that connects to the global cluster
    print_warning "Secondary region deployment requires manual setup for Aurora Global Database"
    print_warning "This is because CloudFormation doesn't support cross-region Aurora Global Database setup"
    print_warning "You would need to:"
    print_warning "1. Deploy the VPC and networking components in ${SECONDARY_REGION}"
    print_warning "2. Manually add the secondary Aurora cluster to the global cluster"
    print_warning "3. Deploy the application components"
}

deploy_route53() {
    print_status "Setting up Route53 DNS failover..."

    # This would require the secondary region outputs as well
    print_warning "Route53 setup requires both regions to be deployed"
    print_warning "Manual DNS configuration needed after both regions are ready"
}

cleanup() {
    print_status "Cleanup function - remove stacks if needed"

    read -p "Do you want to delete the stacks? (y/N): " -r
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_status "Deleting primary region stack..."
        aws cloudformation delete-stack \
            --stack-name "${STACK_NAME}-primary" \
            --region "${PRIMARY_REGION}"

        print_status "Waiting for stack deletion to complete..."
        aws cloudformation wait stack-delete-complete \
            --stack-name "${STACK_NAME}-primary" \
            --region "${PRIMARY_REGION}"

        print_status "Cleanup completed"
    fi
}

show_usage() {
    echo "Usage: $0 [deploy|cleanup|status]"
    echo ""
    echo "Commands:"
    echo "  deploy  - Deploy the warm standby DR infrastructure"
    echo "  cleanup - Delete all created resources"
    echo "  status  - Show current deployment status"
    echo ""
    echo "Environment Variables:"
    echo "  DB_MASTER_PASSWORD - Aurora master password (prompted if not set)"
    echo ""
    echo "Example:"
    echo "  $0 deploy"
    echo "  DB_MASTER_PASSWORD=mypassword $0 deploy"
}

show_status() {
    print_status "Checking deployment status..."

    # Check primary region
    PRIMARY_STATUS=$(aws cloudformation describe-stacks \
        --stack-name "${STACK_NAME}-primary" \
        --region "${PRIMARY_REGION}" \
        --query 'Stacks[0].StackStatus' \
        --output text 2>/dev/null || echo "NOT_DEPLOYED")

    echo "Primary Region (${PRIMARY_REGION}): ${PRIMARY_STATUS}"

    if [ "$PRIMARY_STATUS" = "CREATE_COMPLETE" ] || [ "$PRIMARY_STATUS" = "UPDATE_COMPLETE" ]; then
        get_primary_outputs
    fi
}

main() {
    case "${1:-}" in
        deploy)
            check_prerequisites
            get_db_password
            deploy_primary_region
            get_primary_outputs
            deploy_secondary_region
            deploy_route53
            print_status "Deployment process completed"
            print_warning "Manual steps required for secondary region and Route53 setup"
            ;;
        cleanup)
            cleanup
            ;;
        status)
            show_status
            ;;
        *)
            show_usage
            exit 1
            ;;
    esac
}

main "$@"