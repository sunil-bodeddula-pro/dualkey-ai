"""Starts the model service gRPC server. Configuration comes from environment variables only."""

import logging
import os
import signal
from concurrent import futures

import grpc
from dualkey.model.v1 import model_service_pb2, model_service_pb2_grpc
from grpc_health.v1 import health, health_pb2, health_pb2_grpc

from services.model_service.model_service import ModelService

DEFAULT_PORT = 50051
_SHUTDOWN_GRACE_SECONDS = 5


def build_server(address: str, version: str) -> tuple[grpc.Server, int]:
    """Builds (but does not start) the server; returns it with the bound port (useful when port is 0)."""
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=8))
    model_service_pb2_grpc.add_ModelServiceServicer_to_server(ModelService(version), server)

    health_servicer = health.HealthServicer()
    service_name = model_service_pb2.DESCRIPTOR.services_by_name["ModelService"].full_name
    for name in ("", service_name):
        health_servicer.set(name, health_pb2.HealthCheckResponse.SERVING)
    health_pb2_grpc.add_HealthServicer_to_server(health_servicer, server)

    # Plaintext inside the deployment network for M0; mTLS between services is a tracked shortcut.
    port = server.add_insecure_port(address)
    return server, port


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
    port = int(os.environ.get("MODEL_SERVICE_PORT", DEFAULT_PORT))
    version = os.environ.get("DUALKEY_VERSION", "dev")

    server, bound_port = build_server(f"[::]:{port}", version)
    server.start()
    logging.getLogger(__name__).info("model service listening on port %d", bound_port)

    signal.signal(signal.SIGTERM, lambda *_: server.stop(_SHUTDOWN_GRACE_SECONDS))
    server.wait_for_termination()


if __name__ == "__main__":
    main()
