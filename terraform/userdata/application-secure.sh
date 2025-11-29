#!/bin/bash
# Secure Application Server User Data Script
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
yum install -y amazon-cloudwatch-agent mysql

# Install Node.js from official repository (more secure than curl | bash)
yum install -y https://rpm.nodesource.com/pub_18.x/nodistro/repo/nodesource-release-nodistro-1.noarch.rpm
yum install -y nodejs

# Create application user (non-root)
useradd -r -s /bin/false -d /opt/app app-user || true

# Create application directory with secure permissions
mkdir -p /opt/app
chown app-user:app-user /opt/app
chmod 755 /opt/app

# Switch to application directory
cd /opt/app

# Create package.json with specific versions (security best practice)
cat > package.json <<'EOF'
{
  "name": "sample-app",
  "version": "1.0.0",
  "description": "Secure application server",
  "main": "app.js",
  "scripts": {
    "start": "node app.js",
    "test": "echo \"No tests specified\" && exit 0"
  },
  "dependencies": {
    "express": "4.18.2",
    "mysql2": "3.6.3",
    "helmet": "7.0.0",
    "express-rate-limit": "6.10.0",
    "dotenv": "16.3.1"
  },
  "engines": {
    "node": ">=18.0.0"
  }
}
EOF

# Create secure application with proper error handling and security measures
cat > app.js <<'EOF'
const express = require('express');
const mysql = require('mysql2/promise');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const app = express();
const port = process.env.PORT || 8080;

// Security middleware
app.use(helmet({
    contentSecurityPolicy: {
        directives: {
            defaultSrc: ["'self'"],
            styleSrc: ["'self'", "'unsafe-inline'"],
            scriptSrc: ["'self'"],
            imgSrc: ["'self'", "data:", "https:"],
        },
    },
    hsts: {
        maxAge: 31536000,
        includeSubDomains: true,
        preload: true
    }
}));

// Rate limiting
const limiter = rateLimit({
    windowMs: 15 * 60 * 1000, // 15 minutes
    max: 100, // Limit each IP to 100 requests per windowMs
    message: 'Too many requests from this IP, please try again later.',
    standardHeaders: true,
    legacyHeaders: false,
});
app.use(limiter);

// Request size limiting
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// Database connection configuration
const dbConfig = {
    host: process.env.DB_HOST || '${db_endpoint}',
    user: process.env.DB_USER || 'admin',
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME || 'appdb',
    connectionLimit: 10,
    acquireTimeout: 60000,
    timeout: 60000,
    ssl: process.env.DB_SSL === 'true' ? {
        rejectUnauthorized: false
    } : false
};

// Create connection pool with error handling
let pool;
try {
    pool = mysql.createPool(dbConfig);
} catch (error) {
    console.error('Failed to create database pool:', error);
    process.exit(1);
}

// Health check endpoint
app.get('/health', async (req, res) => {
    try {
        // Basic health check
        res.status(200).json({
            status: 'OK',
            timestamp: new Date().toISOString(),
            uptime: process.uptime()
        });
    } catch (error) {
        console.error('Health check failed:', error);
        res.status(503).json({
            status: 'ERROR',
            message: 'Service temporarily unavailable'
        });
    }
});

// Database health check
app.get('/health/db', async (req, res) => {
    try {
        const [rows] = await pool.execute('SELECT 1 as health_check');
        res.status(200).json({
            status: 'OK',
            database: 'connected',
            timestamp: new Date().toISOString()
        });
    } catch (error) {
        console.error('Database health check failed:', error);
        res.status(503).json({
            status: 'ERROR',
            database: 'disconnected',
            message: 'Database connection failed'
        });
    }
});

// Main endpoint with minimal information exposure
app.get('/', (req, res) => {
    res.json({
        service: 'application-server',
        status: 'running',
        version: '1.0.0',
        region: process.env.AWS_REGION || '${region}',
        timestamp: new Date().toISOString()
    });
});

// Graceful shutdown handling
process.on('SIGINT', async () => {
    console.log('Received SIGINT, shutting down gracefully...');
    try {
        if (pool) {
            await pool.end();
            console.log('Database connections closed');
        }
        process.exit(0);
    } catch (error) {
        console.error('Error during shutdown:', error);
        process.exit(1);
    }
});

process.on('SIGTERM', async () => {
    console.log('Received SIGTERM, shutting down gracefully...');
    try {
        if (pool) {
            await pool.end();
            console.log('Database connections closed');
        }
        process.exit(0);
    } catch (error) {
        console.error('Error during shutdown:', error);
        process.exit(1);
    }
});

// Global error handler
app.use((err, req, res, next) => {
    console.error('Unhandled error:', err);
    res.status(500).json({
        status: 'ERROR',
        message: 'Internal server error'
    });
});

// Start server
const server = app.listen(port, '0.0.0.0', () => {
    console.log(`Secure application server running on port ${port}`);
});

// Set keepalive timeout
server.keepAliveTimeout = 120 * 1000;
server.headersTimeout = 120 * 1000;
EOF

# Create environment file template (will be populated by Terraform)
cat > .env.template <<'EOF'
NODE_ENV=production
PORT=8080
DB_HOST=${db_endpoint}
DB_USER=${db_username}
DB_NAME=appdb
DB_SSL=true
AWS_REGION=${region}
EOF

# Set secure permissions
chown -R app-user:app-user /opt/app
chmod 644 package.json app.js .env.template
chmod 755 /opt/app

# Install dependencies as app user
sudo -u app-user npm ci --only=production

# Create systemd service with security hardening
cat > /etc/systemd/system/app.service <<'EOF'
[Unit]
Description=Secure Application Server
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=app-user
Group=app-user
WorkingDirectory=/opt/app
ExecStart=/usr/bin/node app.js
Restart=always
RestartSec=5
StartLimitInterval=60s
StartLimitBurst=3

# Security hardening
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/opt/app
PrivateTmp=true
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictRealtime=true
RestrictSUIDSGID=true
LockPersonality=true
MemoryDenyWriteExecute=true
RestrictNamespaces=true
SystemCallFilter=@system-service
SystemCallErrorNumber=EPERM

# Environment variables
Environment=NODE_ENV=production
Environment=AWS_REGION=${region}
EnvironmentFile=-/opt/app/.env

# Logging
StandardOutput=journal
StandardError=journal
SyslogIdentifier=app

[Install]
WantedBy=multi-user.target
EOF

# Create log directory
mkdir -p /var/log/app
chown app-user:app-user /var/log/app
chmod 755 /var/log/app

# Enable and start the service
systemctl daemon-reload
systemctl enable app

# Configure CloudWatch agent with security best practices
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'EOF'
{
    "agent": {
        "metrics_collection_interval": 60,
        "run_as_user": "cwagent"
    },
    "metrics": {
        "namespace": "${project_name}/EC2/Application",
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
            },
            "processes": {
                "measurement": [
                    "running",
                    "sleeping",
                    "dead"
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
                        "file_path": "/var/log/messages",
                        "log_group_name": "/aws/ec2/application/${region}",
                        "log_stream_name": "{instance_id}-system",
                        "timezone": "UTC"
                    },
                    {
                        "file_path": "/var/log/secure",
                        "log_group_name": "/aws/ec2/application/${region}",
                        "log_stream_name": "{instance_id}-secure",
                        "timezone": "UTC"
                    }
                ]
            },
            "journald": {
                "log_group_name": "/aws/ec2/application/${region}",
                "log_stream_name": "{instance_id}-journal"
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
sed -i 's/update_cmd = default/update_cmd = security/' /etc/yum/yum-cron.conf
systemctl enable yum-cron
systemctl start yum-cron

# Install and configure fail2ban for intrusion detection
yum install -y epel-release
yum install -y fail2ban

cat > /etc/fail2ban/jail.local <<'EOF'
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5
backend = systemd

[sshd]
enabled = true
port = ssh
logpath = %(sshd_log)s
maxretry = 3
bantime = 7200
EOF

systemctl enable fail2ban
systemctl start fail2ban

# Configure log rotation
cat > /etc/logrotate.d/app <<'EOF'
/var/log/app/*.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    create 0644 app-user app-user
    postrotate
        systemctl reload app || true
    endscript
}
EOF

# Disable unnecessary services for security
systemctl disable postfix || true
systemctl stop postfix || true
systemctl disable chronyd || true
systemctl stop chronyd || true

# Configure firewalld for additional security
if command -v firewall-cmd &> /dev/null; then
    systemctl enable firewalld
    systemctl start firewalld
    firewall-cmd --permanent --add-port=8080/tcp
    firewall-cmd --reload
fi

# Start the application service
systemctl start app

# Verify service is running
if systemctl is-active --quiet app; then
    echo "Application service started successfully"
else
    echo "Failed to start application service" >&2
    journalctl -u app --no-pager --lines=20
    exit 1
fi

echo "Secure application server setup completed successfully"