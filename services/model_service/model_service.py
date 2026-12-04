"""The ModelService gRPC servicer: the only component that talks to a language model.

It returns proposals and never performs side effects; the Kotlin control plane decides and acts.
"""

import platform

import grpc
from dualkey.model.v1 import model_service_pb2, model_service_pb2_grpc

SERVICE_NAME = "model-service"


class ModelService(model_service_pb2_grpc.ModelServiceServicer):
    """Implements dualkey.model.v1.ModelService."""

    def __init__(self, version: str) -> None:
        self._version = version

    def GetServiceInfo(
        self,
        request: model_service_pb2.GetServiceInfoRequest,
        context: grpc.ServicerContext,
    ) -> model_service_pb2.ServiceInfo:
        return model_service_pb2.ServiceInfo(
            service_name=SERVICE_NAME,
            version=self._version,
            runtime=f"python {platform.python_version()}",
        )
