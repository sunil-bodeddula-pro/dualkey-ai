"""dualkey_proto — one call per .proto file generates every language binding the services use.

    dualkey_proto(name = "model_service", src = "model_service.proto")

defines:
    :model_service_proto         proto_library
    :model_service_java_proto    java_proto_library
    :model_service_kt_proto      kt_jvm_proto_library   (messages + Kotlin DSL builders)
    :model_service_kt_grpc       kt_jvm_grpc_library    (coroutine stubs and service bases)
    :model_service_py_grpc       py_grpc_library        (messages + grpc stubs, locked grpcio-tools)

so a contract change can never leave one language behind.
"""

load("@com_google_protobuf//bazel:java_proto_library.bzl", "java_proto_library")
load("@grpc_kotlin//:kt_jvm_grpc.bzl", "kt_jvm_grpc_library", "kt_jvm_proto_library")
load("@rules_proto//proto:defs.bzl", "proto_library")
load("//rules/python:defs.bzl", "py_grpc_library")

def dualkey_proto(name, src, deps = [], visibility = ["//visibility:public"]):
    """Generates the proto_library and its Java, Kotlin and Python bindings for one .proto file.

    Args:
        name: prefix of the generated targets.
        src: the .proto file in this package.
        deps: proto_library targets that `src` imports.
        visibility: visibility of every generated target.
    """
    proto_library(
        name = name + "_proto",
        srcs = [src],
        deps = deps,
        visibility = visibility,
    )
    java_proto_library(
        name = name + "_java_proto",
        deps = [":" + name + "_proto"],
        visibility = visibility,
    )
    kt_jvm_proto_library(
        name = name + "_kt_proto",
        deps = [":" + name + "_proto"],
        visibility = visibility,
    )
    kt_jvm_grpc_library(
        name = name + "_kt_grpc",
        srcs = [":" + name + "_proto"],
        deps = [":" + name + "_kt_proto"],
        visibility = visibility,
    )
    py_grpc_library(
        name = name + "_py_grpc",
        proto_src = src,
        visibility = visibility,
    )
