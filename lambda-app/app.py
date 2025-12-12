"""
Sample application demonstrating IRSA with S3, DynamoDB, and Secrets Manager
This app runs in EKS and uses IRSA to authenticate to AWS services
"""

import os
import json
import boto3
from datetime import datetime
from flask import Flask, request, jsonify

app = Flask(__name__)

# AWS clients - automatically use IRSA credentials
s3_client = boto3.client('s3')
dynamodb = boto3.resource('dynamodb')
secrets_client = boto3.client('secretsmanager')

# Environment variables (set in deployment)
S3_BUCKET = os.environ.get('S3_BUCKET_NAME')
DYNAMODB_TABLE = os.environ.get('DYNAMODB_TABLE_NAME')
SECRET_NAME = os.environ.get('SECRET_NAME')


@app.route('/health', methods=['GET'])
def health_check():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'timestamp': datetime.utcnow().isoformat()
    })


@app.route('/whoami', methods=['GET'])
def whoami():
    """Check which AWS identity the app is using"""
    try:
        sts_client = boto3.client('sts')
        identity = sts_client.get_caller_identity()
        return jsonify({
            'account': identity['Account'],
            'arn': identity['Arn'],
            'user_id': identity['UserId']
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/s3/upload', methods=['POST'])
def upload_to_s3():
    """Upload a file to S3"""
    try:
        data = request.get_json()
        file_name = data.get('file_name')
        content = data.get('content')

        if not file_name or not content:
            return jsonify({'error': 'file_name and content are required'}), 400

        # Upload to S3
        s3_client.put_object(
            Bucket=S3_BUCKET,
            Key=file_name,
            Body=content.encode('utf-8'),
            ContentType='text/plain'
        )

        return jsonify({
            'message': 'File uploaded successfully',
            'bucket': S3_BUCKET,
            'key': file_name,
            'url': f'https://{S3_BUCKET}.s3.amazonaws.com/{file_name}'
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/s3/list', methods=['GET'])
def list_s3_objects():
    """List objects in S3 bucket"""
    try:
        response = s3_client.list_objects_v2(Bucket=S3_BUCKET)

        objects = []
        if 'Contents' in response:
            for obj in response['Contents']:
                objects.append({
                    'key': obj['Key'],
                    'size': obj['Size'],
                    'last_modified': obj['LastModified'].isoformat()
                })

        return jsonify({
            'bucket': S3_BUCKET,
            'count': len(objects),
            'objects': objects
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/s3/download/<path:file_name>', methods=['GET'])
def download_from_s3(file_name):
    """Download a file from S3"""
    try:
        response = s3_client.get_object(Bucket=S3_BUCKET, Key=file_name)
        content = response['Body'].read().decode('utf-8')

        return jsonify({
            'file_name': file_name,
            'content': content,
            'content_type': response['ContentType'],
            'size': response['ContentLength']
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/dynamodb/item', methods=['POST'])
def create_dynamodb_item():
    """Create an item in DynamoDB"""
    try:
        data = request.get_json()
        item_id = data.get('id')
        item_data = data.get('data')

        if not item_id:
            return jsonify({'error': 'id is required'}), 400

        table = dynamodb.Table(DYNAMODB_TABLE)

        item = {
            'id': item_id,
            'data': item_data,
            'created_at': datetime.utcnow().isoformat(),
            'updated_at': datetime.utcnow().isoformat()
        }

        table.put_item(Item=item)

        return jsonify({
            'message': 'Item created successfully',
            'item': item
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/dynamodb/item/<item_id>', methods=['GET'])
def get_dynamodb_item(item_id):
    """Get an item from DynamoDB"""
    try:
        table = dynamodb.Table(DYNAMODB_TABLE)
        response = table.get_item(Key={'id': item_id})

        if 'Item' not in response:
            return jsonify({'error': 'Item not found'}), 404

        return jsonify({
            'item': response['Item']
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/dynamodb/items', methods=['GET'])
def list_dynamodb_items():
    """List all items in DynamoDB"""
    try:
        table = dynamodb.Table(DYNAMODB_TABLE)
        response = table.scan()

        return jsonify({
            'count': len(response['Items']),
            'items': response['Items']
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/secrets/config', methods=['GET'])
def get_secret():
    """Get application configuration from Secrets Manager"""
    try:
        response = secrets_client.get_secret_value(SecretId=SECRET_NAME)

        if 'SecretString' in response:
            secret = json.loads(response['SecretString'])

            # Don't expose actual secret values in response
            return jsonify({
                'secret_name': SECRET_NAME,
                'version_id': response['VersionId'],
                'created_date': response['CreatedDate'].isoformat(),
                'keys': list(secret.keys())  # Only show keys, not values
            })
        else:
            return jsonify({'error': 'Secret is binary, not string'}), 500

    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/demo/full-workflow', methods=['POST'])
def full_workflow():
    """
    Demonstrate a complete workflow using all three services:
    1. Get config from Secrets Manager
    2. Upload file to S3
    3. Store metadata in DynamoDB
    """
    try:
        data = request.get_json()
        workflow_id = data.get('workflow_id', f'workflow-{int(datetime.utcnow().timestamp())}')
        content = data.get('content', 'Sample content')

        results = {}

        # Step 1: Get config from Secrets Manager
        secret_response = secrets_client.get_secret_value(SecretId=SECRET_NAME)
        secret = json.loads(secret_response['SecretString'])
        results['secret_retrieved'] = True
        results['secret_keys'] = list(secret.keys())

        # Step 2: Upload to S3
        file_name = f'{workflow_id}.txt'
        s3_client.put_object(
            Bucket=S3_BUCKET,
            Key=file_name,
            Body=content.encode('utf-8')
        )
        results['s3_upload'] = {
            'bucket': S3_BUCKET,
            'key': file_name
        }

        # Step 3: Store metadata in DynamoDB
        table = dynamodb.Table(DYNAMODB_TABLE)
        metadata = {
            'id': workflow_id,
            'file_name': file_name,
            'bucket': S3_BUCKET,
            'content_length': len(content),
            'created_at': datetime.utcnow().isoformat()
        }
        table.put_item(Item=metadata)
        results['dynamodb_metadata'] = metadata

        return jsonify({
            'message': 'Workflow completed successfully',
            'workflow_id': workflow_id,
            'results': results
        })

    except Exception as e:
        return jsonify({'error': str(e)}), 500


if __name__ == '__main__':
    # Verify environment variables are set
    if not S3_BUCKET:
        print("ERROR: S3_BUCKET_NAME environment variable not set")
    if not DYNAMODB_TABLE:
        print("ERROR: DYNAMODB_TABLE_NAME environment variable not set")
    if not SECRET_NAME:
        print("ERROR: SECRET_NAME environment variable not set")

    # Check IRSA configuration
    web_identity_token_file = os.environ.get('AWS_WEB_IDENTITY_TOKEN_FILE')
    role_arn = os.environ.get('AWS_ROLE_ARN')

    if web_identity_token_file and role_arn:
        print(f"✅ IRSA configured")
        print(f"   Role ARN: {role_arn}")
        print(f"   Token file: {web_identity_token_file}")
    else:
        print("⚠️  IRSA not detected. Using default credentials.")

    # Start Flask app
    app.run(host='0.0.0.0', port=8080)
