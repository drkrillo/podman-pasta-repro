"""Print the parts of `podman info --format json` that matter for the lab."""
import json
import sys

d = json.load(open(sys.argv[1]))
host = d.get("host", {})
for key in ("networkBackend", "rootlessNetworkCmd", "pasta", "slirp4netns", "security",
            "ociRuntime", "conmon", "kernel", "distribution", "arch", "idMappings"):
    print(f"host.{key} = {json.dumps(host.get(key))[:600]}")
print(f"store.graphDriverName = {d.get('store', {}).get('graphDriverName')}")
print(f"version = {d.get('version', {}).get('Version')}")
