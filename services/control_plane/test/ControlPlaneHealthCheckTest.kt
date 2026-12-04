package dualkey.controlplane

import com.google.common.truth.Truth.assertThat
import io.grpc.inprocess.InProcessChannelBuilder
import io.ktor.server.cio.CIO
import io.ktor.server.engine.embeddedServer
import kotlinx.coroutines.runBlocking
import org.junit.Test
import java.net.ServerSocket
import kotlin.time.Duration.Companion.seconds

class ControlPlaneHealthCheckTest {
    @Test
    fun isHealthy_isTrue_whenTheServerAnswersHealthz() {
        val port = freePort()
        val channel = InProcessChannelBuilder.forName("unused").build()
        val server =
            embeddedServer(CIO, port = port, host = "127.0.0.1") {
                ControlPlaneApi(ModelServiceProbe(channel, timeout = 1.seconds), version = "test").install(this)
            }.start(wait = false)
        try {
            val baseUrl = runBlocking { "http://127.0.0.1:${server.engine.resolvedConnectors().first().port}" }

            assertThat(ControlPlaneHealthCheck.isHealthy(baseUrl)).isTrue()
        } finally {
            server.stop(gracePeriodMillis = 0, timeoutMillis = 1_000)
            channel.shutdownNow()
        }
    }

    @Test
    fun isHealthy_isFalse_whenNothingListens() {
        assertThat(ControlPlaneHealthCheck.isHealthy("http://127.0.0.1:${freePort()}")).isFalse()
    }

    private fun freePort(): Int = ServerSocket(0).use { it.localPort }
}
