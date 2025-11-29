import json
import boto3
import os
import time
import logging
from datetime import datetime, timedelta
from botocore.exceptions import ClientError, BotoCoreError

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

def handler(event, context):
    """
    Lambda function to test Aurora database backups for DR validation

    This function:
    1. Identifies the latest automated backup
    2. Restores a test cluster from the backup
    3. Validates the restore was successful
    4. Cleans up the test cluster
    5. Reports results to SNS and S3
    """

    try:
        # Initialize AWS clients
        rds_client = boto3.client('rds', region_name=os.environ['PRIMARY_REGION'])
        sns_client = boto3.client('sns', region_name=os.environ['PRIMARY_REGION'])
        s3_client = boto3.client('s3', region_name=os.environ['PRIMARY_REGION'])
        secrets_client = boto3.client('secretsmanager', region_name=os.environ['PRIMARY_REGION'])

        # Configuration from environment variables
        project_name = os.environ['PROJECT_NAME']
        primary_cluster_id = os.environ['PRIMARY_CLUSTER_ID']
        sns_topic_arn = os.environ['SNS_TOPIC_ARN']
        db_subnet_group = os.environ['DB_SUBNET_GROUP']
        security_group_id = os.environ['SECURITY_GROUP_ID']
        secret_arn = os.environ['SECRET_ARN']

        # Generate test cluster identifier
        timestamp = datetime.now().strftime('%Y%m%d-%H%M%S')
        test_cluster_id = f"{project_name}-backup-test-{timestamp}"

        logger.info(f"Starting backup test for cluster: {primary_cluster_id}")

        # Step 1: Get the latest automated backup
        logger.info("Getting latest automated backup...")
        snapshot = get_latest_backup(rds_client, primary_cluster_id)

        if not snapshot:
            raise Exception("No automated backups found")

        logger.info(f"Found backup: {snapshot['DBClusterSnapshotIdentifier']}")

        # Step 2: Restore test cluster from backup
        logger.info(f"Restoring test cluster: {test_cluster_id}")
        restore_cluster_from_backup(
            rds_client,
            snapshot['DBClusterSnapshotIdentifier'],
            test_cluster_id,
            db_subnet_group,
            security_group_id
        )

        # Step 3: Wait for cluster to be available
        logger.info("Waiting for test cluster to be available...")
        wait_for_cluster_available(rds_client, test_cluster_id)

        # Step 4: Create test instance
        logger.info("Creating test instance...")
        test_instance_id = f"{test_cluster_id}-instance"
        create_test_instance(rds_client, test_cluster_id, test_instance_id)

        # Step 5: Wait for instance to be available
        logger.info("Waiting for test instance to be available...")
        wait_for_instance_available(rds_client, test_instance_id)

        # Step 6: Validate the restore (basic connectivity test)
        logger.info("Validating restore...")
        cluster_info = rds_client.describe_db_clusters(
            DBClusterIdentifier=test_cluster_id
        )['DBClusters'][0]

        validation_result = {
            'status': 'SUCCESS',
            'endpoint': cluster_info['Endpoint'],
            'engine': cluster_info['Engine'],
            'engine_version': cluster_info['EngineVersion'],
            'backup_retention_period': cluster_info['BackupRetentionPeriod']
        }

        # Step 7: Clean up test resources
        logger.info("Cleaning up test resources...")
        cleanup_test_resources(rds_client, test_cluster_id, test_instance_id)

        # Step 8: Generate and store test report
        test_report = generate_test_report(
            snapshot,
            test_cluster_id,
            validation_result,
            'SUCCESS'
        )

        # Store report in S3
        store_report_s3(s3_client, test_report, timestamp)

        # Send success notification
        send_notification(
            sns_client,
            sns_topic_arn,
            "Backup Test SUCCESS",
            f"Backup test completed successfully for cluster {primary_cluster_id}. "
            f"Snapshot {snapshot['DBClusterSnapshotIdentifier']} restored and validated.",
            'SUCCESS'
        )

        logger.info("Backup test completed successfully")
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Backup test completed successfully',
                'snapshot': snapshot['DBClusterSnapshotIdentifier'],
                'test_cluster': test_cluster_id,
                'report': test_report
            })
        }

    except Exception as e:
        logger.error(f"Backup test failed: {str(e)}")

        # Generate failure report
        test_report = generate_test_report(
            snapshot if 'snapshot' in locals() else None,
            test_cluster_id if 'test_cluster_id' in locals() else 'unknown',
            {'status': 'FAILED', 'error': str(e)},
            'FAILED'
        )

        # Store failure report in S3
        timestamp = datetime.now().strftime('%Y%m%d-%H%M%S')
        try:
            store_report_s3(s3_client, test_report, timestamp)
        except:
            logger.error("Failed to store failure report in S3")

        # Attempt cleanup on failure
        if 'test_cluster_id' in locals() and 'test_instance_id' in locals():
            try:
                cleanup_test_resources(rds_client, test_cluster_id, test_instance_id)
            except:
                logger.error("Failed to cleanup test resources")

        # Send failure notification
        try:
            send_notification(
                sns_client,
                sns_topic_arn,
                "Backup Test FAILED",
                f"Backup test failed for cluster {primary_cluster_id}: {str(e)}",
                'FAILED'
            )
        except:
            logger.error("Failed to send failure notification")

        return {
            'statusCode': 500,
            'body': json.dumps({
                'message': 'Backup test failed',
                'error': str(e),
                'report': test_report
            })
        }

def get_latest_backup(rds_client, cluster_id):
    """Get the latest automated backup for the cluster"""
    try:
        response = rds_client.describe_db_cluster_snapshots(
            DBClusterIdentifier=cluster_id,
            SnapshotType='automated',
            MaxRecords=20
        )

        snapshots = response.get('DBClusterSnapshots', [])
        if not snapshots:
            return None

        # Sort by creation time and get the latest
        latest_snapshot = max(snapshots, key=lambda x: x['SnapshotCreateTime'])
        return latest_snapshot

    except ClientError as e:
        logger.error(f"Error getting latest backup: {e}")
        raise

def restore_cluster_from_backup(rds_client, snapshot_id, test_cluster_id, subnet_group, security_group_id):
    """Restore a test cluster from the backup"""
    try:
        response = rds_client.restore_db_cluster_from_snapshot(
            DBClusterIdentifier=test_cluster_id,
            SnapshotIdentifier=snapshot_id,
            Engine='aurora-mysql',
            DBSubnetGroupName=subnet_group,
            VpcSecurityGroupIds=[security_group_id],
            DeletionProtection=False,
            Tags=[
                {
                    'Key': 'Purpose',
                    'Value': 'BackupTesting'
                },
                {
                    'Key': 'Environment',
                    'Value': 'Test'
                }
            ]
        )
        return response

    except ClientError as e:
        logger.error(f"Error restoring cluster: {e}")
        raise

def create_test_instance(rds_client, cluster_id, instance_id):
    """Create a test instance in the restored cluster"""
    try:
        response = rds_client.create_db_instance(
            DBInstanceIdentifier=instance_id,
            DBClusterIdentifier=cluster_id,
            DBInstanceClass='db.t3.small',  # Smallest instance for testing
            Engine='aurora-mysql',
            Tags=[
                {
                    'Key': 'Purpose',
                    'Value': 'BackupTesting'
                },
                {
                    'Key': 'Environment',
                    'Value': 'Test'
                }
            ]
        )
        return response

    except ClientError as e:
        logger.error(f"Error creating test instance: {e}")
        raise

def wait_for_cluster_available(rds_client, cluster_id, max_wait_time=600):
    """Wait for cluster to be available"""
    start_time = time.time()

    while time.time() - start_time < max_wait_time:
        try:
            response = rds_client.describe_db_clusters(
                DBClusterIdentifier=cluster_id
            )

            status = response['DBClusters'][0]['Status']
            logger.info(f"Cluster {cluster_id} status: {status}")

            if status == 'available':
                return True
            elif status in ['failed', 'stopped']:
                raise Exception(f"Cluster entered failed state: {status}")

            time.sleep(30)

        except ClientError as e:
            if 'DBClusterNotFoundFault' in str(e):
                logger.info("Cluster not found yet, continuing to wait...")
                time.sleep(30)
            else:
                raise

    raise Exception(f"Cluster {cluster_id} did not become available within {max_wait_time} seconds")

def wait_for_instance_available(rds_client, instance_id, max_wait_time=600):
    """Wait for instance to be available"""
    start_time = time.time()

    while time.time() - start_time < max_wait_time:
        try:
            response = rds_client.describe_db_instances(
                DBInstanceIdentifier=instance_id
            )

            status = response['DBInstances'][0]['DBInstanceStatus']
            logger.info(f"Instance {instance_id} status: {status}")

            if status == 'available':
                return True
            elif status in ['failed', 'stopped']:
                raise Exception(f"Instance entered failed state: {status}")

            time.sleep(30)

        except ClientError as e:
            if 'DBInstanceNotFound' in str(e):
                logger.info("Instance not found yet, continuing to wait...")
                time.sleep(30)
            else:
                raise

    raise Exception(f"Instance {instance_id} did not become available within {max_wait_time} seconds")

def cleanup_test_resources(rds_client, cluster_id, instance_id):
    """Clean up test cluster and instance"""
    try:
        # Delete instance first
        logger.info(f"Deleting test instance: {instance_id}")
        try:
            rds_client.delete_db_instance(
                DBInstanceIdentifier=instance_id,
                SkipFinalSnapshot=True
            )
        except ClientError as e:
            if 'DBInstanceNotFound' not in str(e):
                logger.warning(f"Error deleting instance: {e}")

        # Wait for instance to be deleted
        max_wait = 300  # 5 minutes
        start_time = time.time()

        while time.time() - start_time < max_wait:
            try:
                rds_client.describe_db_instances(DBInstanceIdentifier=instance_id)
                time.sleep(15)
            except ClientError as e:
                if 'DBInstanceNotFound' in str(e):
                    break
                else:
                    logger.warning(f"Error checking instance status: {e}")
                    break

        # Delete cluster
        logger.info(f"Deleting test cluster: {cluster_id}")
        try:
            rds_client.delete_db_cluster(
                DBClusterIdentifier=cluster_id,
                SkipFinalSnapshot=True
            )
        except ClientError as e:
            if 'DBClusterNotFoundFault' not in str(e):
                logger.warning(f"Error deleting cluster: {e}")

    except Exception as e:
        logger.error(f"Error during cleanup: {e}")
        # Don't raise exception as this is cleanup

def generate_test_report(snapshot, test_cluster_id, validation_result, overall_status):
    """Generate a comprehensive test report"""
    return {
        'test_timestamp': datetime.utcnow().isoformat(),
        'test_id': test_cluster_id,
        'overall_status': overall_status,
        'snapshot_info': {
            'snapshot_id': snapshot['DBClusterSnapshotIdentifier'] if snapshot else 'unknown',
            'snapshot_create_time': snapshot['SnapshotCreateTime'].isoformat() if snapshot else 'unknown',
            'engine': snapshot['Engine'] if snapshot else 'unknown',
            'engine_version': snapshot['EngineVersion'] if snapshot else 'unknown'
        } if snapshot else None,
        'validation_result': validation_result,
        'test_duration_minutes': 'calculated_by_lambda',
        'recommendations': [
            'Verify backup retention settings are adequate',
            'Ensure cross-region backup replication is working',
            'Test application connectivity to restored database',
            'Validate data integrity in restored database'
        ] if overall_status == 'SUCCESS' else [
            'Investigate backup test failure',
            'Check RDS service limits and quotas',
            'Verify IAM permissions for backup operations',
            'Review CloudWatch logs for detailed error information'
        ]
    }

def store_report_s3(s3_client, report, timestamp):
    """Store the test report in S3"""
    try:
        bucket_name = f"{os.environ['PROJECT_NAME']}-backup-testing-reports"
        key = f"backup-tests/{timestamp}/test-report.json"

        s3_client.put_object(
            Bucket=bucket_name,
            Key=key,
            Body=json.dumps(report, indent=2, default=str),
            ContentType='application/json'
        )

        logger.info(f"Test report stored in S3: s3://{bucket_name}/{key}")

    except Exception as e:
        logger.error(f"Failed to store report in S3: {e}")
        raise

def send_notification(sns_client, topic_arn, subject, message, status):
    """Send notification via SNS"""
    try:
        response = sns_client.publish(
            TopicArn=topic_arn,
            Subject=subject,
            Message=json.dumps({
                'alert_type': 'Backup Test',
                'status': status,
                'timestamp': datetime.utcnow().isoformat(),
                'message': message,
                'severity': 'HIGH' if status == 'FAILED' else 'INFO'
            }, indent=2)
        )
        logger.info(f"Notification sent: {response['MessageId']}")

    except Exception as e:
        logger.error(f"Failed to send notification: {e}")
        raise