import json
import os
import logging
import http.client

from typing import Optional


class EnvConfig:
    def __init__(self):
        self.log_level = os.environ['LOG_LEVEL']
        self.logger = logging.getLogger()
        self.logger.setLevel(self.log_level)

        self.well_known_url = os.environ['WELL_KNOWN_URL']
        self.token_url = os.environ['TOKEN_URL']
        self.base_url = os.environ['BASE_URL']
        self.well_known_resource = os.environ['WELL_KNOWN_RESOURCE']
        self.resource_url = os.environ['RESOURCE_URL']


def lambda_handler(event_data: dict, context):
    config = EnvConfig()

    config.logger.info(f'## TRIGGER: {json.dumps(event_data)}')
    config.logger.debug(f'## CONTEXT: {context}')
    config.logger.info(f'## CONFIG: {config}')

    def respond(err, res=None):
        return {
            'statusCode': '400' if err else '200',
            'body': str(err) if err else json.dumps(res),
            'headers': {
                'Content-Type': 'application/json',
            },
        }

    conn = http.client.HTTPSConnection(config.base_url)
    conn.request("GET", config.well_known_resource)
    res = conn.getresponse()

    config.logger.info(f'## STATUS: {res.status}')
    data = res.read().decode("utf-8")

    well_known_config = json.loads(data)
    well_known_config['token_endpoint'] = config.token_url
    well_known_config['userinfo_endpoint'] = config.resource_url

    return respond(None, well_known_config)
