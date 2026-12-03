"""Where everything runs, worked out from the settings the site was built with.

A site built for a real environment uses real hostnames. Those are mapped to the local servers below, both here and in the
browser (see playwright.config.ts), so the files that get deployed can be tested unchanged and offline.
"""
import os
import socket
from urllib.parse import urlsplit

SITE_PORT, OSM_PORT, API_PORT = 3100, 4443, 4444


def origin(url):
    parts = urlsplit(url)
    return f"{parts.scheme}://{parts.netloc}"


CLIENT_ID = os.environ["NEXT_PUBLIC_CLIENT_ID"]
REDIRECT_URI = os.environ["NEXT_PUBLIC_REDIRECT_URI"]
SITE_ORIGIN = origin(REDIRECT_URI)
OSM_ORIGIN = origin(os.environ["NEXT_PUBLIC_ISSUER_URL"])
SUBMIT_URL = urlsplit(os.environ["NEXT_PUBLIC_SUBMIT_URL"])
API_DOMAIN = SUBMIT_URL.netloc
API_BASE_PATH = SUBMIT_URL.path.strip("/").split("/")[0]

HOSTNAMES = {urlsplit(url).hostname for url in (SITE_ORIGIN, OSM_ORIGIN, f"https://{API_DOMAIN}")}


def keep_osm_local():
    """Send this process's connections for OSM to the fake one."""
    osm = urlsplit(OSM_ORIGIN)
    connect = socket.create_connection

    def create_connection(address, *args, **kwargs):
        if address == (osm.hostname, osm.port or 443):
            address = ("127.0.0.1", OSM_PORT)
        return connect(address, *args, **kwargs)

    socket.create_connection = create_connection
