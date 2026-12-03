"""Runs the local stack: Moto with the Terraform module applied, a fake OSM, the API gateway and the built site."""
import functools
import logging
import os
import signal
import ssl
import subprocess
import sys
import threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import quote

os.environ["MOTO_IAM_LOAD_MANAGED_POLICIES"] = "true"  # read when Moto is imported

import boto3
from moto.apigateway.models import apigateway_backends
from moto.apigatewayv2.models import apigatewayv2_backends
from moto.awslambda.models import lambda_backends
from moto.core import DEFAULT_ACCOUNT_ID
from moto.server import ThreadedMotoServer

import settings
from fake_osm import FakeOsm
from gateway import Gateway
from settings import API_DOMAIN

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / ".e2e"
CERTIFICATE, KEY = WORK / "cert.pem", WORK / "key.pem"
MOTO_URL = "http://localhost:4566"
SITE = ROOT / os.environ.get("E2E_SITE_DIR", ".e2e/site")


def aws(service):
    return boto3.client(service, region_name="eu-west-1", endpoint_url=MOTO_URL,
                        aws_access_key_id="testing", aws_secret_access_key="testing")


def deployed_zip(function_name):
    """Moto has no working download link for a function's code, so take it from the in-process backend."""
    return lambda_backends[DEFAULT_ACCOUNT_ID]["eu-west-1"].get_function(function_name).code_bytes


def make_certificate():
    """OSM and the API are https in production, and the module insists on it, so use a throwaway certificate."""
    names = ",".join(f"DNS:{name}" for name in sorted(settings.HOSTNAMES | {"localhost"}))
    subprocess.run([
        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "7", "-subj", "/CN=localhost",
        "-addext", f"subjectAltName={names}", "-addext", "keyUsage=critical,digitalSignature,keyCertSign",
        "-keyout", str(KEY), "-out", str(CERTIFICATE),
    ], check=True, capture_output=True)
    KEY.chmod(0o600)


def create_api_domain():
    """The module expects the custom domain to exist. Moto keeps the v1 and v2 APIs' domains apart; AWS doesn't."""
    aws("apigateway").create_domain_name(domainName=API_DOMAIN)
    aws("apigatewayv2").create_domain_name(DomainName=API_DOMAIN, DomainNameConfigurations=[{}])
    # Moto doesn't URL-decode names when looking them up, so the one with a port also needs its encoded form.
    for backends in (apigateway_backends, apigatewayv2_backends):
        names = backends[DEFAULT_ACCOUNT_ID]["eu-west-1"].domain_names
        names[quote(API_DOMAIN, safe="")] = names[API_DOMAIN]


def apply_terraform():
    (WORK / "terraform.tfstate").unlink(missing_ok=True)  # Moto starts empty, so earlier state is meaningless
    environment = {name: value for name, value in os.environ.items() if not name.startswith(("AWS_", "TF_"))}
    environment |= {
        "TF_DATA_DIR": str(WORK / "terraform"),
        "TF_VAR_api_domain": API_DOMAIN,
        "TF_VAR_api_base_path": settings.API_BASE_PATH,
        "TF_VAR_site_origin": settings.SITE_ORIGIN,
        "TF_VAR_osm_url": settings.OSM_ORIGIN,
    }
    for command in (["init", "-input=false"], ["apply", "-auto-approve", "-input=false"]):
        result = subprocess.run(["terraform", f"-chdir={ROOT / 'e2e/terraform'}", *command, "-no-color"],
                                env=environment, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if result.returncode:
            sys.exit(f"{result.stdout}\nterraform {command[0]} failed")


class Server(ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        # Browsers drop connections when they leave a page; only report real errors.
        if not isinstance(sys.exc_info()[1], ConnectionError):
            super().handle_error(request, client_address)


def serve(port, handler, tls=False):
    server = Server(("127.0.0.1", port), handler)
    if tls:
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(CERTIFICATE, KEY)
        server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()


class Site(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def main():
    logging.getLogger("werkzeug").setLevel(logging.ERROR)  # Moto logs every request otherwise
    if not (SITE / "index.html").is_file():
        sys.exit(f"No built site in {SITE}")
    make_certificate()
    settings.keep_osm_local()
    ThreadedMotoServer(ip_address="127.0.0.1", port=4566, verbose=False).start()
    create_api_domain()
    print("Applying the Terraform module to Moto...", flush=True)
    apply_terraform()

    Gateway.aws, Gateway.deployed_zip = staticmethod(aws), staticmethod(deployed_zip)
    Gateway.domain, Gateway.moto_url, Gateway.certificate = API_DOMAIN, MOTO_URL, str(CERTIFICATE)
    serve(settings.OSM_PORT, FakeOsm, tls=True)
    serve(settings.API_PORT, Gateway, tls=True)
    site_tls = settings.SITE_ORIGIN.startswith("https:")
    site_handler = functools.partial(Site, directory=str(SITE))
    serve(settings.SITE_PORT, site_handler, tls=site_tls)  # last: Playwright waits for this one
    print(f"Ready: {'https' if site_tls else 'http'}://localhost:{settings.SITE_PORT} (Ctrl-C to stop)", flush=True)

    signal.signal(signal.SIGTERM, lambda *_: os._exit(0))
    try:
        signal.pause()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
