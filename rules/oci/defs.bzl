"""Container image macros. Each defines `<name>` (oci_image) and `<name>_load`, which loads the image into the
local Docker daemon as `<repository>:dev`:

    bazel run //services/control_plane:image_load

jvm_service_image — a java_binary's deploy jar on distroless Java 25.
py_service_image  — a py_binary with its runfiles (hermetic interpreter, locked wheels, our code) on distroless
                    Python. Third-party files and our code go in separate layers, so a code change rebuilds and
                    ships only the small layer.
static_site_image — a built static site behind unprivileged nginx with the given server config.

Every base runs as a non-root user. Images are linux/amd64.
"""

load("@aspect_bazel_lib//lib:tar.bzl", "mtree_spec", "tar")
load("@rules_oci//oci:defs.bzl", "oci_image", "oci_load")
load("@rules_pkg//pkg:tar.bzl", "pkg_tar")

_SOURCE = "https://github.com/sunil-bodeddula-pro/dualkey-ai"

def _labels(title):
    return {
        "org.opencontainers.image.licenses": "Apache-2.0",
        "org.opencontainers.image.source": _SOURCE,
        "org.opencontainers.image.title": title,
    }

def _load(name, repository):
    oci_load(
        name = name + "_load",
        image = ":" + name,
        repo_tags = [repository + ":dev"],
        # //deploy:load_images loads every image at once.
        visibility = ["//deploy:__pkg__"],
    )

def _same_package_target(label, macro):
    if not label.startswith(":"):
        fail("%s: `binary` must be a target in this package, like \":server\" (got %s)" % (macro, label))
    return label.removeprefix(":")

def jvm_service_image(name, binary, repository, ports, jvm_flags = []):
    """A java_binary's `_deploy.jar` on distroless Java 25.

    Args:
        name: the image target.
        binary: a java_binary in this package, e.g. ":server".
        repository: image repository, e.g. "dualkey/control-plane".
        ports: exposed ports, e.g. ["8080/tcp"].
        jvm_flags: extra flags for `java` (container-aware heap sizing is always on).
    """
    binary_name = _same_package_target(binary, "jvm_service_image")
    jar_path = "/%s/%s_deploy.jar" % (native.package_name(), binary_name)
    tar(
        name = name + "_layer",
        srcs = [binary + "_deploy.jar"],
    )
    oci_image(
        name = name,
        base = "@distroless_java25",
        entrypoint = ["java", "-XX:MaxRAMPercentage=75"] + jvm_flags + ["-jar", jar_path],
        exposed_ports = ports,
        labels = _labels(repository),
        tars = [":" + name + "_layer"],
    )
    _load(name, repository)

def py_service_image(name, binary, repository, ports):
    """A py_binary and its runfiles on distroless Python, split into a third-party layer and an app layer.

    Args:
        name: the image target.
        binary: a py_binary in this package, e.g. ":server".
        repository: image repository, e.g. "dualkey/model-service".
        ports: exposed ports, e.g. ["50051/tcp"].
    """
    binary_name = _same_package_target(binary, "py_service_image")
    mtree_spec(
        name = name + "_mtree",
        srcs = [binary],
    )

    # Third-party layer: rules_python's repositories (interpreter, locked wheels) — large, rarely changing.
    # App layer: our code and generated protos. See split_py_runfiles_mtree.sh.
    native.genrule(
        name = name + "_split_mtree",
        srcs = [":" + name + "_mtree"],
        outs = [
            name + "_third_party.mtree",
            name + "_app.mtree",
        ],
        cmd = "$(execpath //rules/oci:split_py_runfiles_mtree.sh) $(execpath :%s_mtree) $(OUTS)" % name,
        tools = ["//rules/oci:split_py_runfiles_mtree.sh"],
    )
    for layer in ("third_party", "app"):
        tar(
            name = "%s_%s_layer" % (name, layer),
            srcs = [binary],
            mtree = ":%s_%s.mtree" % (name, layer),
        )
    oci_image(
        name = name,
        base = "@distroless_python3",
        # The launcher is a Python script; distroless has no /usr/bin/env for its shebang, so name python3.
        entrypoint = ["python3", "/%s/%s" % (native.package_name(), binary_name)],
        env = {
            "PYTHONDONTWRITEBYTECODE": "1",
            "PYTHONUNBUFFERED": "1",
        },
        exposed_ports = ports,
        labels = _labels(repository),
        tars = [
            ":%s_third_party_layer" % name,
            ":%s_app_layer" % name,
        ],
    )
    _load(name, repository)

def static_site_image(name, site, nginx_config, repository, ports = ["8080/tcp"]):
    """A built static site (a directory target such as a vite_build) behind unprivileged nginx.

    The site's directory lands under /usr/share/nginx/html/<directory name>; point the config's `root` there.

    Args:
        name: the image target.
        site: the directory target with the built site.
        nginx_config: a server config file; installed as /etc/nginx/conf.d/default.conf.
        repository: image repository, e.g. "dualkey/console".
        ports: exposed ports.
    """
    pkg_tar(
        name = name + "_site_layer",
        srcs = [site],
        package_dir = "/usr/share/nginx/html",
    )
    pkg_tar(
        name = name + "_config_layer",
        srcs = [nginx_config],
        package_dir = "/etc/nginx/conf.d",
        remap_paths = {"/" + nginx_config.split(":")[-1]: "/default.conf"},
    )
    oci_image(
        name = name,
        base = "@nginx_unprivileged",
        exposed_ports = ports,
        labels = _labels(repository),
        tars = [
            ":" + name + "_config_layer",
            ":" + name + "_site_layer",
        ],
    )
    _load(name, repository)
