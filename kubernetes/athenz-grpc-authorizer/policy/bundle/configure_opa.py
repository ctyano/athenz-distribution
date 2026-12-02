"""Fill the OPA bundle verification config with ZTS's current signing key."""

import json
import ssl
import time
import urllib.request
from pathlib import Path

CONFIG = Path("/etc/opa/config/config.yaml")
OUTPUT = Path("/etc/opa/runtime/config.yaml")
PUBLIC_KEY = Path("/etc/opa/keys/zts.public.pem")
CA = "/var/run/athenz/ca.crt"
JWKS = "https://athenz-zts-server.athenz:4443/zts/v1/oauth2/keys?rfc=true"

context = ssl.create_default_context(cafile=CA)
for attempt in range(30):
    try:
        with urllib.request.urlopen(JWKS, context=context, timeout=5) as response:
            keys = json.load(response)["keys"]
        key_id = next(key["kid"] for key in keys if key.get("alg") == "RS256")
        break
    except (OSError, KeyError, StopIteration, ValueError):
        if attempt == 29:
            raise
        time.sleep(2)

config = CONFIG.read_text().replace("__KEY_ID__", json.dumps(key_id))
config = config.replace("__PUBLIC_KEY__", json.dumps(PUBLIC_KEY.read_text()))
OUTPUT.write_text(config)
