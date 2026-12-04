package dualkey.controlplane

import com.google.common.truth.Truth.assertThat
import dualkey.model.v1.GetServiceInfoRequest
import dualkey.model.v1.ModelServiceGrpcKt.ModelServiceCoroutineImplBase
import dualkey.model.v1.ServiceInfo
import dualkey.model.v1.serviceInfo
import io.grpc.ManagedChannel
import io.grpc.Server
import io.grpc.inprocess.InProcessChannelBuilder
import io.grpc.inprocess.InProcessServerBuilder
import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpStatusCode
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.After
import org.junit.Test
import kotlin.time.Duration.Companion.seconds

class ControlPlaneApiTest {
    private val serverName = InProcessServerBuilder.generateName()
    private val channel: ManagedChannel = InProcessChannelBuilder.forName(serverName).directExecutor().build()
    private var modelServiceServer: Server? = null

    @After
    fun tearDown() {
        channel.shutdownNow()
        modelServiceServer?.shutdownNow()
    }

    @Test
    fun systemStatus_reportsModelServiceVersion_whenItAnswers() {
        modelServiceServer =
            InProcessServerBuilder
                .forName(serverName)
                .directExecutor()
                .addService(FakeModelService())
                .build()
                .start()

        val modelService = fetchSystemStatus()["modelService"]!!.jsonObject

        assertThat(modelService["status"]!!.jsonPrimitive.content).isEqualTo("UP")
        assertThat(modelService["version"]!!.jsonPrimitive.content).isEqualTo("1.2.3")
        assertThat(modelService["runtime"]!!.jsonPrimitive.content).isEqualTo("python 3.13")
    }

    @Test
    fun systemStatus_reportsModelServiceDown_withoutFailing_whenItIsUnreachable() {
        val systemStatus = fetchSystemStatus()

        assertThat(systemStatus["controlPlane"]!!.jsonObject["status"]!!.jsonPrimitive.content).isEqualTo("UP")
        val modelService = systemStatus["modelService"]!!.jsonObject
        assertThat(modelService["status"]!!.jsonPrimitive.content).isEqualTo("DOWN")
        assertThat(modelService["reason"]!!.jsonPrimitive.content).isEqualTo("UNAVAILABLE")
    }

    @Test
    fun healthz_answersOk() =
        testApplication {
            application { ControlPlaneApi(ModelServiceProbe(channel, timeout = 1.seconds), version = "test").install(this) }

            val response = client.get("/healthz")

            assertThat(response.status).isEqualTo(HttpStatusCode.OK)
            assertThat(response.bodyAsText()).isEqualTo("ok")
        }

    private fun fetchSystemStatus() =
        run {
            var body = ""
            testApplication {
                application {
                    ControlPlaneApi(ModelServiceProbe(channel, timeout = 1.seconds), version = "test").install(this)
                }
                val response = client.get("/api/v1/system-status")
                assertThat(response.status).isEqualTo(HttpStatusCode.OK)
                body = response.bodyAsText()
            }
            Json.parseToJsonElement(body).jsonObject
        }

    private class FakeModelService : ModelServiceCoroutineImplBase() {
        override suspend fun getServiceInfo(request: GetServiceInfoRequest): ServiceInfo =
            serviceInfo {
                serviceName = "model-service"
                version = "1.2.3"
                runtime = "python 3.13"
            }
    }
}
