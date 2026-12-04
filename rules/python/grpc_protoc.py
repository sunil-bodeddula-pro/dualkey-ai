"""Runs protoc from the locked grpcio-tools wheel, with its bundled well-known-type protos on the include path.

Used by the genrules that turn proto/ files into Python modules, so Python codegen uses exactly the
protobuf and gRPC versions the service runs with.
"""

import sys
from importlib import resources

from grpc_tools import protoc


def main() -> int:
    well_known_protos = str(resources.files("grpc_tools") / "_proto")
    return protoc.main(["grpc_tools.protoc", f"-I{well_known_protos}", *sys.argv[1:]])


if __name__ == "__main__":
    sys.exit(main())
