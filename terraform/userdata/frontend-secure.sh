#!/bin/bash
# Secure Frontend User Data Script
# Addresses OWASP Top 10 Infrastructure Security Risks

# Enable strict error handling
set -euo pipefail

# Set secure umask
umask 022

# Log all commands for audit trail
exec 1> >(logger -s -t user-data)
exec 2>&1

# Update system packages first (security best practice)
yum update -y --security

# Install required packages
yum install -y amazon-cloudwatch-agent nginx

# Create non-root user for nginx
useradd -r -s /bin/false -d /var/www nginx-app || true
chown nginx-app:nginx-app /var/www/html

# Create secure index page without exposing internal metadata
cat > /var/www/html/index.html <<'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Frontend Server</title>
    <meta http-equiv="Content-Security-Policy" content="default-src 'self'">
</head>
<body>
    <h1>Frontend Server</h1>
    <p>Status: Running</p>
    <p>Server: ${region}</p>
</body>
</html>
EOF

# Create health check endpoint
cat > /var/www/html/health <<'EOF'
OK
EOF

# Secure nginx configuration
cat > /etc/nginx/nginx.conf <<'EOF'
user nginx-app;
worker_processes auto;
error_log /var/log/nginx/error.log warn;
pid /run/nginx.pid;

events {
    worker_connections 1024;
    use epoll;
}

http {
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Hide nginx version
    server_tokens off;

    # Basic settings
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
    client_max_body_size 1M;

    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    # Logging format
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';

    access_log /var/log/nginx/access.log main;

    # Gzip compression
    gzip on;
    gzip_vary on;
    gzip_min_length 10240;
    gzip_comp_level 1;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml application/xml+rss text/javascript;

    # Rate limiting
    limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;
    limit_req_status 429;

    server {
        listen 80 default_server;
        server_name _;
        root /var/www/html;
        index index.html;

        # Rate limiting
        limit_req zone=api burst=20 nodelay;

        # Health check endpoint
        location = /health {
            access_log off;
            add_header Content-Type text/plain;
            return 200 "OK\n";
        }

        # Static files
        location / {
            try_files $uri $uri/ =404;
            expires 1h;
            add_header Cache-Control "public, no-transform";
        }

        # Security: Deny access to hidden files
        location ~ /\. {
            deny all;
        }

        # Security: Deny access to backup files
        location ~* \.(bak|config|sql|fla|psd|ini|log|sh|inc|swp|dist)$ {
            deny all;
        }
    }
}
EOF

# Set secure file permissions
chmod 644 /var/www/html/index.html
chmod 644 /var/www/html/health
chmod 644 /etc/nginx/nginx.conf
chown root:root /etc/nginx/nginx.conf
chown -R nginx-app:nginx-app /var/www/html

# Test nginx configuration
nginx -t

# Start and enable nginx
systemctl start nginx
systemctl enable nginx

# Create IAM role for CloudWatch agent (if not exists)
# Note: This should be handled by Terraform IAM resources

# Configure CloudWatch agent with secure settings
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'EOF'
{
    "agent": {
        "metrics_collection_interval": 60,
        "run_as_user": "cwagent"
    },
    "metrics": {
        "namespace": "${project_name}/EC2/Frontend",
        "metrics_collected": {
            "cpu": {
                "measurement": [
                    "cpu_usage_idle",
                    "cpu_usage_iowait",
                    "cpu_usage_user",
                    "cpu_usage_system"
                ],
                "metrics_collection_interval": 60,
                "totalcpu": true
            },
            "disk": {
                "measurement": [
                    "used_percent",
                    "inodes_free"
                ],
                "metrics_collection_interval": 60,
                "resources": [
                    "*"
                ]
            },
            "mem": {
                "measurement": [
                    "mem_used_percent"
                ],
                "metrics_collection_interval": 60
            },
            "netstat": {
                "measurement": [
                    "tcp_established",
                    "tcp_time_wait"
                ],
                "metrics_collection_interval": 60
            }
        }
    },
    "logs": {
        "logs_collected": {
            "files": {
                "collect_list": [
                    {
                        "file_path": "/var/log/nginx/access.log",
                        "log_group_name": "/aws/ec2/frontend/${region}",
                        "log_stream_name": "{instance_id}-nginx-access",
                        "timezone": "UTC"
                    },
                    {
                        "file_path": "/var/log/nginx/error.log",
                        "log_group_name": "/aws/ec2/frontend/${region}",
                        "log_stream_name": "{instance_id}-nginx-error",
                        "timezone": "UTC"
                    },
                    {
                        "file_path": "/var/log/secure",
                        "log_group_name": "/aws/ec2/frontend/${region}",
                        "log_stream_name": "{instance_id}-secure",
                        "timezone": "UTC"
                    }
                ]
            }
        }
    }
}
EOF

# Set secure permissions for CloudWatch agent config
chmod 600 /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
chown root:root /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# Start CloudWatch agent with error handling
if /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config -m ec2 -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json; then
    echo "CloudWatch agent started successfully"
else
    echo "Failed to start CloudWatch agent" >&2
    exit 1
fi

# Configure automatic security updates
yum install -y yum-cron
sed -i 's/apply_updates = no/apply_updates = yes/' /etc/yum/yum-cron.conf
systemctl enable yum-cron
systemctl start yum-cron

# Set up log rotation for nginx
cat > /etc/logrotate.d/nginx <<'EOF'
/var/log/nginx/*.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    create 0644 nginx-app nginx-app
    sharedscripts
    postrotate
        if [ -f /run/nginx.pid ]; then
            kill -USR1 $(cat /run/nginx.pid)
        fi
    endscript
}
EOF

# Disable unnecessary services
systemctl disable postfix || true
systemctl stop postfix || true

# Configure fail2ban for basic intrusion detection
if yum list installed fail2ban &>/dev/null; then
    systemctl enable fail2ban
    systemctl start fail2ban
fi

# Final security check - ensure all files have correct ownership
chown root:root /etc/nginx/nginx.conf
chmod 644 /etc/nginx/nginx.conf

echo "Frontend server setup completed successfully"