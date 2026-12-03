"""Runs one Lambda invocation. Usage: run_lambda.py PACKAGE_DIR HANDLER OUTPUT_FILE, with the event on stdin."""
import importlib
import json
import sys

from settings import keep_osm_local

keep_osm_local()
package, handler, output = sys.argv[1:]
sys.path[0] = package  # replaces this folder, so the function can only import what was deployed
module, function = handler.rsplit(".", 1)
result = getattr(importlib.import_module(module), function)(json.load(sys.stdin), None)
with open(output, "w") as file:
    json.dump(result, file)
