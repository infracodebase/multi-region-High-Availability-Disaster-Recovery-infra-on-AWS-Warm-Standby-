# Terraform Infrastructure Cost Breakdown - Warm Standby DR Architecture

## Monthly Cost Estimate (USD)

> **Note**: Costs are estimates based on US East (N. Virginia) pricing as of 2024. Actual costs may vary based on usage patterns, regional pricing, and AWS pricing changes.

## Primary Region (us-east-1) - Active Infrastructure

### Compute Resources
| Resource | Quantity | Instance Type | Monthly Cost |
|----------|----------|---------------|--------------|
| ALB | 1 | Application Load Balancer | $22.00 |
| Frontend ASG | 2-4 avg | t3.medium | $30.37 × 3 = $91.11 |
| Application ASG | 2-4 avg | t3.large | $60.74 × 3 = $182.22 |
| NAT Gateways | 2 | - | $45.00 × 2 = $90.00 |
| **Compute Subtotal** | | | **$385.33** |

### Database Resources
| Resource | Quantity | Instance Type | Monthly Cost |
|----------|----------|---------------|--------------|
| Aurora Global Cluster | 1 | - | $0.00 |
| Aurora Primary Instance | 1 | db.r6g.large | $213.12 |
| Aurora Replica Instance | 1 | db.r6g.large | $213.12 |
| Aurora Storage | 100GB avg | gp3 | $10.00 |
| Aurora Backup Storage | 7 days | - | $2.00 |
| **Database Subtotal** | | | **$438.24** |

### Networking Resources
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| VPC | Free tier | $0.00 |
| Internet Gateway | Free tier | $0.00 |
| EIP for NAT | 2 × $3.65 | $7.30 |
| Data Transfer | 1TB out | $90.00 |
| **Networking Subtotal** | | **$97.30** |

### Storage Resources
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| S3 ALB Logs | 10GB/month | $0.23 |
| EBS Volumes | 8 × 20GB gp3 | $12.80 |
| **Storage Subtotal** | | **$13.03** |

### **Primary Region Total: $933.90/month**

## Secondary Region (us-west-2) - Warm Standby

### Compute Resources
| Resource | Quantity | Instance Type | Monthly Cost |
|----------|----------|---------------|--------------|
| ALB | 1 | Application Load Balancer | $22.00 |
| Frontend ASG | 1-2 avg | t3.medium | $30.37 × 1.5 = $45.56 |
| Application ASG | 1-2 avg | t3.large | $60.74 × 1.5 = $91.11 |
| NAT Gateways | 2 | - | $45.00 × 2 = $90.00 |
| **Compute Subtotal** | | | **$248.67** |

### Database Resources
| Resource | Quantity | Instance Type | Monthly Cost |
|----------|----------|---------------|--------------|
| Aurora Read Replica | 1 | db.r6g.large | $213.12 |
| Aurora Storage | 100GB avg | gp3 | $10.00 |
| Aurora Backup Storage | 7 days | - | $2.00 |
| **Database Subtotal** | | | **$225.12** |

### Networking Resources
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| VPC | Free tier | $0.00 |
| Internet Gateway | Free tier | $0.00 |
| EIP for NAT | 2 × $3.65 | $7.30 |
| Data Transfer | 200GB out | $18.00 |
| Cross-Region Replication | Aurora Global DB | $0.00 |
| **Networking Subtotal** | | **$25.30** |

### Storage Resources
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| S3 ALB Logs | 2GB/month | $0.05 |
| EBS Volumes | 4 × 20GB gp3 | $6.40 |
| **Storage Subtotal** | | | **$6.45** |

### **Secondary Region Total: $505.54/month**

## Global Services

### Route 53 Resources
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| Hosted Zone | 1 domain | $0.50 |
| Health Checks | 2 health checks | $1.00 |
| DNS Queries | 1M queries/month | $0.40 |
| **Route 53 Total** | | **$1.90** |

## Additional Services

### Monitoring & Logging
| Resource | Description | Monthly Cost |
|----------|-------------|--------------|
| CloudWatch Metrics | Custom metrics | $10.00 |
| CloudWatch Logs | Application logs | $15.00 |
| **Monitoring Total** | | **$25.00** |

---

## Total Monthly Cost Summary

| Component | Cost |
|-----------|------|
| **Primary Region (Active)** | $933.90 |
| **Secondary Region (Warm Standby)** | $505.54 |
| **Global Services (Route 53)** | $1.90 |
| **Monitoring & Logging** | $25.00 |
| **TOTAL MONTHLY COST** | **$1,466.34** |

## Cost Optimization Strategies

### Immediate Savings (10-20% reduction)
1. **Reserved Instances**: 1-year term for predictable workloads
   - Aurora: ~30% savings = $131.47/month
   - EC2: ~40% savings = $109.33/month
   - **Total RI Savings**: ~$240/month

2. **Aurora Serverless v2**: For non-production or variable workloads
   - Potential 20-50% savings on Aurora costs during low usage

3. **Spot Instances**: For fault-tolerant workloads
   - 70% savings on non-critical application servers
   - **Potential Savings**: $80-120/month

### Long-term Optimizations (20-40% reduction)
1. **Right-sizing**: Monitor and adjust instance types
2. **Storage optimization**: Use appropriate S3 storage classes
3. **Network optimization**: Reduce cross-AZ data transfer
4. **Automated scaling**: Fine-tune Auto Scaling policies

### Emergency Scale-down
- **Minimal warm standby**: Reduce secondary to single instance per tier
- **Cost reduction**: ~$200/month (secondary region)

## Cost Scaling Factors

### Traffic-based scaling:
- **Low traffic** (current estimate): $1,466/month
- **Medium traffic** (2x): $1,800-2,000/month
- **High traffic** (5x): $2,500-3,000/month

### Regional expansion:
- **Each additional region**: ~$500-600/month (warm standby)
- **Global presence** (5 regions): ~$3,500-4,000/month

## Cost Considerations

1. **Data Transfer**: Largest variable cost component
2. **Aurora Storage**: Grows with data volume
3. **Cross-region replication**: Minimal for Aurora Global DB
4. **Disaster Recovery Testing**: Additional costs during DR exercises
5. **Compliance**: Additional services may be required for specific regulations

## Budget Recommendations

- **Monthly Budget**: $1,500-1,800 (including 20% buffer)
- **Annual Budget**: $18,000-21,600
- **Emergency Fund**: 25% additional for unexpected scaling events

This cost breakdown provides a foundation for budgeting and optimization planning for the Terraform-deployed warm standby DR architecture.