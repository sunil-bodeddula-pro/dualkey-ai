"""Starts the real server on a free local port and calls it over gRPC, as the control plane does."""

import sys

import grpc
import pytest
from dualkey.model.v1 import model_service_pb2, model_service_pb2_grpc
from grpc_health.v1 import health_pb2, health_pb2_grpc

from services.model_service.server import build_server


@pytest.fixture
def channel():
    server, port = build_server("127.0.0.1:0", version="1.2.3")
    server.start()
    with grpc.insecure_channel(f"127.0.0.1:{port}") as grpc_channel:
        yield grpc_channel
    server.stop(grace=None)


def test_get_service_info_reports_name_version_and_runtime(channel):
    stub = model_service_pb2_grpc.ModelServiceStub(channel)

    service_info = stub.GetServiceInfo(model_service_pb2.GetServiceInfoRequest(), timeout=5)

    assert service_info.service_name == "model-service"
    assert service_info.version == "1.2.3"
    assert service_info.runtime.startswith("python 3.13")


def test_health_check_reports_model_service_serving(channel):
    stub = health_pb2_grpc.HealthStub(channel)

    response = stub.Check(health_pb2.HealthCheckRequest(service="dualkey.model.v1.ModelService"), timeout=5)

    assert response.status == health_pb2.HealthCheckResponse.SERVING


if __name__ == "__main__":
    sys.exit(pytest.main([__file__, "-q", "-p", "no:cacheprovider"]))
