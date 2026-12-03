"""Serves the API that Terraform deployed to Moto.

Moto stores HTTP APIs but doesn't answer requests to them, so this does, the way API Gateway would. Every route,
integration, CORS rule and Lambda setting is read back from Moto, so a mistake in the Terraform module fails here too.
"""
import io
import json
import os
import ssl
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import zipfile
from http.server import BaseHTTPRequestHandler
from urllib.parse import parse_qsl, urlsplit

# Runs one invocation in its own process, with only the deployed package and settings.
RUNNER = """
import importlib, json, sys
sys.path.insert(0, sys.argv[1])
module, function = sys.argv[2].rsplit(".", 1)
result = getattr(importlib.import_module(module), function)(json.load(sys.stdin), None)
with open(sys.argv[3], "w") as output:
    json.dump(result, output)
"""


class Gateway(BaseHTTPRequestHandler):
    # Set by backend.py
    aws = None  # function returning a boto3 client for a service name
    deployed_zip = None  # function returning the zip that a Lambda function was created with
    domain = ""
    moto_url = ""
    certificate = ""

    def log_message(self, *args):
        pass

    def deployed_api(self):
        """Return (api, path) for the mapping that matches this request, or None."""
        api_gateway = self.aws("apigatewayv2")
        path = urlsplit(self.path).path
        for mapping in api_gateway.get_api_mappings(DomainName=self.domain)["Items"]:
            prefix = "/" + mapping["ApiMappingKey"]
            if path.startswith(prefix + "/"):
                api_gateway.get_stage(ApiId=mapping["ApiId"], StageName=mapping["Stage"])  # must exist
                return api_gateway.get_api(ApiId=mapping["ApiId"]), path.removeprefix(prefix)
        return None

    def cors_headers(self, api):
        cors = api.get("CorsConfiguration") or {}
        origin = self.headers.get("Origin")
        if not origin or origin not in cors.get("AllowOrigins", []):
            return {}
        headers = {"Access-Control-Allow-Origin": origin}
        if self.command == "OPTIONS":
            headers["Access-Control-Allow-Methods"] = ",".join(cors.get("AllowMethods", []))
            headers["Access-Control-Allow-Headers"] = ",".join(cors.get("AllowHeaders", []))
        return headers

    def handle_request(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        found = self.deployed_api()
        if not found:
            return self.reply(404, {}, b'{"message":"Not Found"}')
        api, path = found
        cors = self.cors_headers(api)

        # With CORS configured, API Gateway answers preflight requests itself.
        if self.command == "OPTIONS" and "Access-Control-Request-Method" in self.headers:
            return self.reply(204, cors, b"")

        api_gateway = self.aws("apigatewayv2")
        route = next((item for item in api_gateway.get_routes(ApiId=api["ApiId"])["Items"]
                      if item["RouteKey"] == f"{self.command} {path}"), None)
        if not route:
            return self.reply(404, cors, b'{"message":"Not Found"}')
        integration = api_gateway.get_integration(
            ApiId=api["ApiId"], IntegrationId=route["Target"].removeprefix("integrations/"))

        try:
            if integration["IntegrationType"] == "AWS_PROXY":
                status, headers, payload = self.invoke_lambda(integration, route, path, body)
            else:
                status, headers, payload = self.proxy(integration, body)
        except Exception as error:
            print(f"gateway: {self.command} {path} failed: {error}", file=sys.stderr, flush=True)
            status, headers, payload = 500, {}, b'{"message":"Internal Server Error"}'
        self.reply(status, headers | cors, payload)

    do_GET = do_POST = do_OPTIONS = handle_request

    def proxy(self, integration, body):
        url = integration["IntegrationUri"]
        query = urlsplit(self.path).query
        if query:
            url += ("&" if "?" in url else "?") + query
        headers = {name: value for name, value in self.headers.items()
                   if name.lower() in ("accept", "authorization", "content-type")}
        request = urllib.request.Request(url, body or None, headers, method=integration["IntegrationMethod"])
        try:
            response = urllib.request.urlopen(request, context=ssl.create_default_context(cafile=self.certificate))
        except urllib.error.HTTPError as error:
            response = error
        with response:
            return response.status, {"Content-Type": response.headers["Content-Type"]}, response.read()

    def invoke_lambda(self, integration, route, path, body):
        # arn:aws:apigateway:<region>:lambda:path/2015-03-31/functions/<function ARN>/invocations
        function_arn = integration["IntegrationUri"].split("/functions/")[1].removesuffix("/invocations")
        client = self.aws("lambda")
        config = client.get_function(FunctionName=function_arn)["Configuration"]

        policy = json.loads(client.get_policy(FunctionName=function_arn)["Policy"])
        if not any(statement["Principal"] == {"Service": "apigateway.amazonaws.com"} and
                   statement["Action"] == "lambda:InvokeFunction" for statement in policy["Statement"]):
            raise PermissionError(f"API Gateway may not invoke {config['FunctionName']}")

        url = urlsplit(self.path)
        event = {
            "version": "2.0", "routeKey": route["RouteKey"], "rawPath": path, "rawQueryString": url.query,
            "headers": {name.lower(): value for name, value in self.headers.items()},
            "queryStringParameters": dict(parse_qsl(url.query)),
            "requestContext": {"http": {"method": self.command, "path": path}},
            "body": body.decode(), "isBase64Encoded": False,
        }
        environment = {
            "PATH": os.environ["PATH"], "AWS_ENDPOINT_URL": self.moto_url, "AWS_DEFAULT_REGION": "eu-west-1",
            "AWS_ACCESS_KEY_ID": "testing", "AWS_SECRET_ACCESS_KEY": "testing", "SSL_CERT_FILE": self.certificate,
        } | config.get("Environment", {}).get("Variables", {})

        with tempfile.TemporaryDirectory() as directory:
            package, output = os.path.join(directory, "package"), os.path.join(directory, "output.json")
            zipfile.ZipFile(io.BytesIO(self.deployed_zip(config["FunctionName"]))).extractall(package)
            subprocess.run([sys.executable, "-c", RUNNER, package, config["Handler"], output], env=environment,
                           input=json.dumps(event), text=True, check=True, timeout=30, stdout=sys.stderr)
            with open(output) as file:
                result = json.load(file)
        return (int(result["statusCode"]), {"Content-Type": "text/plain"} | result.get("headers", {}),
                result.get("body", "").encode())

    def reply(self, status, headers, payload):
        self.send_response(status)
        for name, value in headers.items():
            self.send_header(name, value)
        if status != 204:
            self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)
