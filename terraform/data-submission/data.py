import json
import boto3
import uuid
import os
import logging
import http.client
import fastjsonschema

from typing import Optional


logger = logging.getLogger()
logger.setLevel(os.environ['LOG_LEVEL'])

s3 = boto3.client('s3')
bucket_name = os.environ['S3_DATA_BUCKET']

schema_file_path = os.path.join(os.path.dirname(__file__), 'data-submission-schema.json')
with open(schema_file_path) as schema_file:
    schema = json.load(schema_file)

validate_json = fastjsonschema.compile(schema)


def lambda_handler(event_data: dict, context):
    try:
        # Parse the JSON payload from the API Gateway request body
        data = json.loads(event_data['body'])

        # Validate the data against the schema
        validate_json(data)
    
        # Generate a unique filename
        file_name = f"{uuid.uuid4()}.json"
        
        # Convert the data to JSON and save it to the S3 bucket
        s3.put_object(
            Bucket=bucket_name,
            Key=file_name,
            Body=json.dumps(data),
            ContentType='application/json'
        )
        
        # Return a success message
        return {
            'statusCode': 200,
            'body': json.dumps({'message': f'File {file_name} saved successfully.'})
        }

    except fastjsonschema.JsonSchemaException as e:
        return {
            'statusCode': 400,
            'body': json.dumps({'error': f'Invalid input: {e.message}'})
        }
    
    except Exception as e:
        return {
            'statusCode': 500,
            'body': json.dumps({'error': str(e)})
        }
