#!/bin/bash

# Secure Multi-Region DR Architecture - CloudFormation Deployment Script
# This script deploys the complete infrastructure with all security fixes

set -euo pipefail

# Configuration
PROJECT_NAME=${PROJECT_NAME:-"multi-region-dr"}
ENVIRONMENT=${ENVIRONMENT:-"prod"}
PRIMARY_REGION=${PRIMARY_REGION:-"us-east-1"}
SECONDARY_REGION=${SECONDARY_REGION:-"us-west-2"}
NOTIFICATION_EMAIL=${NOTIFICATION_EMAIL:-""}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

success() {
    echo -e "${GREEN}[SUCCESS] $1${NC}"
}

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

# Validation functions
validate_prerequisites() {
    log "Validating prerequisites..."

    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        error "AWS CLI is not installed"
    fi

    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        error "AWS credentials not configured or invalid"
    fi

    # Check notification email
    if [[ -z "$NOTIFICATION_EMAIL" ]]; then
        error "NOTIFICATION_EMAIL environment variable is required"
    fi

    # Validate email format
    if [[ ! "$NOTIFICATION_EMAIL" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        error "Invalid email format for NOTIFICATION_EMAIL"
    fi

    success "Prerequisites validated"
}

# Check if running in multiple regions
check_regions() {
    log "Checking AWS regions..."

    # Verify primary region
    if ! aws ec2 describe-regions --region-names "$PRIMARY_REGION" &> /dev/null; then
        error "Primary region $PRIMARY_REGION is not valid"
    fi

    # Verify secondary region
    if ! aws ec2 describe-regions --region-names "$SECONDARY_REGION" &> /dev/null; then
        error "Secondary region $SECONDARY_REGION is not valid"
    fi

    if [[ "$PRIMARY_REGION" == "$SECONDARY_REGION" ]]; then
        error "Primary and secondary regions cannot be the same"
    fi

    success "Regions validated: $PRIMARY_REGION (primary), $SECONDARY_REGION (secondary)"
}

# Upload CloudFormation templates to S3
upload_templates() {
    log "Uploading CloudFormation templates to S3..."

    # Create unique bucket name
    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    BUCKET_NAME="$PROJECT_NAME-cfn-templates-$ACCOUNT_ID-$PRIMARY_REGION"

    # Create S3 bucket for templates
    if ! aws s3api head-bucket --bucket "$BUCKET_NAME" --region "$PRIMARY_REGION" 2>/dev/null; then
        log "Creating S3 bucket for templates: $BUCKET_NAME"
        aws s3api create-bucket \
            --bucket "$BUCKET_NAME" \
            --region "$PRIMARY_REGION" \
            ${PRIMARY_REGION:+--create-bucket-configuration LocationConstraint=$PRIMARY_REGION}

        # Enable versioning
        aws s3api put-bucket-versioning \
            --bucket "$BUCKET_NAME" \
            --versioning-configuration Status=Enabled

        # Block public access
        aws s3api put-public-access-block \
            --bucket "$BUCKET_NAME" \
            --public-access-block-configuration \
            BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    fi

    # Upload all templates
    for template in *.yaml; do
        log "Uploading $template..."
        aws s3 cp "$template" "s3://$BUCKET_NAME/templates/$template"
    done

    TEMPLATE_URL_BASE="https://s3.$PRIMARY_REGION.amazonaws.com/$BUCKET_NAME/templates"
    success "Templates uploaded to $BUCKET_NAME"
}

# Deploy stack
deploy_stack() {
    log "Deploying CloudFormation stack..."

    STACK_NAME="$PROJECT_NAME-$ENVIRONMENT"
    TEMPLATE_URL="$TEMPLATE_URL_BASE/main-template.yaml"

    # Prepare parameters
    PARAMETERS="ParameterKey=ProjectName,ParameterValue=$PROJECT_NAME"
    PARAMETERS="$PARAMETERS ParameterKey=Environment,ParameterValue=$ENVIRONMENT"
    PARAMETERS="$PARAMETERS ParameterKey=PrimaryRegion,ParameterValue=$PRIMARY_REGION"
    PARAMETERS="$PARAMETERS ParameterKey=SecondaryRegion,ParameterValue=$SECONDARY_REGION"
    PARAMETERS="$PARAMETERS ParameterKey=NotificationEmail,ParameterValue=$NOTIFICATION_EMAIL"

    # Check if stack exists
    if aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$PRIMARY_REGION" &>/dev/null; then
        log "Stack exists, updating..."

        aws cloudformation update-stack \
            --stack-name "$STACK_NAME" \
            --template-url "$TEMPLATE_URL" \
            --parameters $PARAMETERS \
            --capabilities CAPABILITY_NAMED_IAM \
            --region "$PRIMARY_REGION"

        log "Waiting for stack update to complete..."
        aws cloudformation wait stack-update-complete \
            --stack-name "$STACK_NAME" \
            --region "$PRIMARY_REGION"
    else
        log "Creating new stack..."

        aws cloudformation create-stack \
            --stack-name "$STACK_NAME" \
            --template-url "$TEMPLATE_URL" \
            --parameters $PARAMETERS \
            --capabilities CAPABILITY_NAMED_IAM \
            --enable-termination-protection \
            --region "$PRIMARY_REGION" \
            --tags "Key=Project,Value=$PROJECT_NAME" "Key=Environment,Value=$ENVIRONMENT"

        log "Waiting for stack creation to complete..."
        aws cloudformation wait stack-create-complete \
            --stack-name "$STACK_NAME" \
            --region "$PRIMARY_REGION"
    fi

    success "Stack deployment completed successfully"
}

# Get stack outputs
get_outputs() {
    log "Retrieving stack outputs..."

    STACK_NAME="$PROJECT_NAME-$ENVIRONMENT"

    echo ""
    echo "=== DEPLOYMENT OUTPUTS ==="
    aws cloudformation describe-stacks \
        --stack-name "$STACK_NAME" \
        --region "$PRIMARY_REGION" \
        --query 'Stacks[0].Outputs[*].[OutputKey,OutputValue,Description]' \
        --output table

    # Save outputs to file
    aws cloudformation describe-stacks \
        --stack-name "$STACK_NAME" \
        --region "$PRIMARY_REGION" \
        --query 'Stacks[0].Outputs' > "deployment-outputs-$(date +%Y%m%d-%H%M%S).json"

    success "Deployment completed! Check outputs above for important URLs and endpoints."
}

# Verify deployment
verify_deployment() {
    log "Verifying deployment..."

    STACK_NAME="$PROJECT_NAME-$ENVIRONMENT"

    # Check stack status
    STACK_STATUS=$(aws cloudformation describe-stacks \
        --stack-name "$STACK_NAME" \
        --region "$PRIMARY_REGION" \
        --query 'Stacks[0].StackStatus' \
        --output text)

    if [[ "$STACK_STATUS" == "CREATE_COMPLETE" || "$STACK_STATUS" == "UPDATE_COMPLETE" ]]; then
        success "Stack is in good state: $STACK_STATUS"
    else
        warning "Stack status: $STACK_STATUS"
    fi

    # Get application URL
    APP_URL=$(aws cloudformation describe-stacks \
        --stack-name "$STACK_NAME" \
        --region "$PRIMARY_REGION" \
        --query 'Stacks[0].Outputs[?OutputKey==`ApplicationDNSName`].OutputValue' \
        --output text)

    if [[ -n "$APP_URL" ]]; then
        log "Testing application connectivity..."
        if curl -s --max-time 10 "https://$APP_URL" > /dev/null; then
            success "Application is accessible at: https://$APP_URL"
        else
            warning "Application may not be ready yet. URL: https://$APP_URL"
        fi
    fi
}

# Cleanup function
cleanup() {
    local exit_code=$?
    if [[ $exit_code -ne 0 ]]; then
        error "Deployment failed. Check CloudFormation console for details."
    fi
}

# Main function
main() {
    echo "=========================================="
    echo "  Secure Multi-Region DR Deployment"
    echo "=========================================="
    echo "Project: $PROJECT_NAME"
    echo "Environment: $ENVIRONMENT"
    echo "Primary Region: $PRIMARY_REGION"
    echo "Secondary Region: $SECONDARY_REGION"
    echo "Notification Email: $NOTIFICATION_EMAIL"
    echo "=========================================="

    trap cleanup EXIT

    validate_prerequisites
    check_regions
    upload_templates
    deploy_stack
    get_outputs
    verify_deployment

    echo ""
    echo "=========================================="
    success "Deployment completed successfully!"
    echo "=========================================="
    echo ""
    echo "Next Steps:"
    echo "1. Check the application URLs in the outputs"
    echo "2. Review the CloudWatch dashboards"
    echo "3. Configure DNS if using custom domain"
    echo "4. Set up backup testing schedule"
    echo "5. Review Security Hub findings"
    echo ""
    echo "Security Features Enabled:"
    echo "- Customer-managed KMS encryption"
    echo "- AWS Secrets Manager for credentials"
    echo "- HTTPS/TLS with ACM certificates"
    echo "- WAF protection with OWASP rules"
    echo "- VPC Flow Logs"
    echo "- GuardDuty threat detection"
    echo "- Security Hub compliance monitoring"
    echo "- Comprehensive monitoring & alerting"
    echo "- Auto-scaling policies"
    echo "- Backup testing automation"
    echo "- Least-privilege security groups"
    echo ""
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --project-name)
            PROJECT_NAME="$2"
            shift 2
            ;;
        --environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        --primary-region)
            PRIMARY_REGION="$2"
            shift 2
            ;;
        --secondary-region)
            SECONDARY_REGION="$2"
            shift 2
            ;;
        --notification-email)
            NOTIFICATION_EMAIL="$2"
            shift 2
            ;;
        --help)
            echo "Usage: $0 [options]"
            echo "Options:"
            echo "  --project-name          Project name (default: multi-region-dr)"
            echo "  --environment          Environment (default: prod)"
            echo "  --primary-region       Primary AWS region (default: us-east-1)"
            echo "  --secondary-region     Secondary AWS region (default: us-west-2)"
            echo "  --notification-email   Email for alerts (required)"
            echo "  --help                 Show this help message"
            exit 0
            ;;
        *)
            error "Unknown option: $1"
            ;;
    esac
done

# Run main function
main "$@"