#!/bin/bash
yum update -y

# Install CloudWatch agent and dependencies
yum install -y amazon-cloudwatch-agent mysql

# Install Node.js for sample application
curl -sL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs

# Create application directory
mkdir -p /opt/app
cd /opt/app

# Create a simple Node.js application
cat > package.json <<EOF
{
  "name": "sample-app",
  "version": "1.0.0",
  "description": "Sample application server",
  "main": "app.js",
  "scripts": {
    "start": "node app.js"
  },
  "dependencies": {
    "express": "^4.18.0",
    "mysql2": "^3.6.0"
  }
}
EOF

cat > app.js <<'EOF'
const express = require('express');
const mysql = require('mysql2');
const app = express();
const port = 8080;

// Database connection configuration
const dbConfig = {
  host: '${db_endpoint}',
  user: process.env.DB_USER || 'admin',
  password: process.env.DB_PASSWORD || 'defaultpassword',
  database: 'appdb',
  connectionLimit: 10
};

// Create connection pool
const pool = mysql.createPool(dbConfig);

app.get('/', (req, res) => {
  res.json({
    message: 'Application Server Running',
    region: '${region}',
    timestamp: new Date().toISOString(),
    instanceId: process.env.INSTANCE_ID || 'unknown'
  });
});

app.get('/health', (req, res) => {
  res.status(200).send('OK');
});

app.get('/db-test', (req, res) => {
  pool.execute('SELECT 1 as test', (err, results) => {
    if (err) {
      res.status(500).json({ error: 'Database connection failed', details: err.message });
    } else {
      res.json({ message: 'Database connection successful', results });
    }
  });
});

app.listen(port, '0.0.0.0', () => {
  console.log(`Application server running on port $${port}`);
});
EOF

# Install dependencies
npm install

# Create systemd service
cat > /etc/systemd/system/app.service <<EOF
[Unit]
Description=Sample Application Server
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/app
ExecStart=/usr/bin/node app.js
Restart=on-failure
Environment=NODE_ENV=production
Environment=INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)

[Install]
WantedBy=multi-user.target
EOF

# Enable and start the service
systemctl enable app
systemctl start app

# Configure CloudWatch agent
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<EOF
{
    "metrics": {
        "namespace": "CWAgent",
        "metrics_collected": {
            "cpu": {
                "measurement": [
                    "cpu_usage_idle",
                    "cpu_usage_iowait",
                    "cpu_usage_user",
                    "cpu_usage_system"
                ],
                "metrics_collection_interval": 60
            },
            "disk": {
                "measurement": [
                    "used_percent"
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
            }
        }
    },
    "logs": {
        "logs_collected": {
            "files": {
                "collect_list": [
                    {
                        "file_path": "/var/log/messages",
                        "log_group_name": "/aws/ec2/application",
                        "log_stream_name": "{instance_id}-messages"
                    }
                ]
            }
        }
    }
}
EOF

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config -m ec2 -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json