package dualkey.controlplane

import java.io.IOException
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration
import kotlin.system.exitProcess

/**
 * Container health check: exits 0 when the control plane on this host answers `/healthz` with 200, else 1.
 *
 * The image is distroless (no shell, no curl), so Docker Compose runs this class from the server's own jar.
 */
object ControlPlaneHealthCheck {
    private val requestTimeout = Duration.ofSeconds(2)

    fun isHealthy(baseUrl: String): Boolean {
        val client = HttpClient.newBuilder().connectTimeout(requestTimeout).build()
        val request = HttpRequest.newBuilder(URI.create("$baseUrl/healthz")).timeout(requestTimeout).GET().build()
        return try {
            client.send(request, HttpResponse.BodyHandlers.discarding()).statusCode() == 200
        } catch (ioException: IOException) {
            false
        }
    }

    @JvmStatic
    fun main(args: Array<String>) {
        val port = System.getenv("CONTROL_PLANE_PORT") ?: "8080"
        exitProcess(if (isHealthy("http://127.0.0.1:$port")) 0 else 1)
    }
}
