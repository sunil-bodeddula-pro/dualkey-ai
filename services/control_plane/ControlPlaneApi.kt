package dualkey.controlplane

import io.ktor.http.ContentType
import io.ktor.server.application.Application
import io.ktor.server.response.respondText
import io.ktor.server.routing.get
import io.ktor.server.routing.routing
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/** The control plane's HTTP API. M0 exposes liveness and a system status that spans both backend services. */
class ControlPlaneApi(
    private val modelServiceProbe: ModelServiceProbe,
    private val version: String,
) {
    fun install(application: Application) {
        application.routing {
            get("/healthz") { call.respondText("ok") }
            get("/api/v1/system-status") {
                val systemStatus = systemStatusJson(modelServiceProbe.probe())
                call.respondText(systemStatus.toString(), ContentType.Application.Json)
            }
        }
    }

    private fun systemStatusJson(modelServiceStatus: ModelServiceStatus): JsonObject =
        buildJsonObject {
            putJsonObject("controlPlane") {
                put("status", "UP")
                put("version", version)
                put("runtime", "kotlin ${KotlinVersion.CURRENT} on jvm ${Runtime.version().feature()}")
            }
            putJsonObject("modelService") {
                when (modelServiceStatus) {
                    is ModelServiceStatus.Up -> {
                        put("status", "UP")
                        put("version", modelServiceStatus.version)
                        put("runtime", modelServiceStatus.runtime)
                    }
                    is ModelServiceStatus.Down -> {
                        put("status", "DOWN")
                        put("reason", modelServiceStatus.reason)
                    }
                }
            }
        }
}
