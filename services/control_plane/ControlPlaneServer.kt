package dualkey.controlplane

import io.grpc.netty.shaded.io.grpc.netty.NettyChannelBuilder
import io.ktor.server.cio.CIO
import io.ktor.server.engine.embeddedServer
import java.util.concurrent.TimeUnit
import kotlin.time.Duration.Companion.seconds

/** Starts the control plane. Configuration comes from environment variables only. */
object ControlPlaneServer {
    private const val DEFAULT_PORT = 8080
    private const val DEFAULT_MODEL_SERVICE_TARGET = "localhost:50051"

    @JvmStatic
    fun main(args: Array<String>) {
        val port = System.getenv("CONTROL_PLANE_PORT")?.toInt() ?: DEFAULT_PORT
        val modelServiceTarget = System.getenv("MODEL_SERVICE_TARGET") ?: DEFAULT_MODEL_SERVICE_TARGET
        val version = System.getenv("DUALKEY_VERSION") ?: "dev"

        // Plaintext inside the deployment network for M0; mTLS between services is a tracked shortcut.
        val modelServiceChannel = NettyChannelBuilder.forTarget(modelServiceTarget).usePlaintext().build()
        val controlPlaneApi = ControlPlaneApi(ModelServiceProbe(modelServiceChannel, timeout = 2.seconds), version)

        val server = embeddedServer(CIO, port = port) { controlPlaneApi.install(this) }
        Runtime.getRuntime().addShutdownHook(
            Thread {
                server.stop(gracePeriodMillis = 1_000, timeoutMillis = 5_000)
                modelServiceChannel.shutdown().awaitTermination(5, TimeUnit.SECONDS)
            },
        )
        server.start(wait = true)
    }
}
