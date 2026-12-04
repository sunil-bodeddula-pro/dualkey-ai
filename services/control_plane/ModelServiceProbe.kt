package dualkey.controlplane

import dualkey.model.v1.ModelServiceGrpcKt.ModelServiceCoroutineStub
import dualkey.model.v1.getServiceInfoRequest
import io.grpc.Channel
import io.grpc.StatusException
import java.util.concurrent.TimeUnit
import kotlin.time.Duration

/** Asks the model service who it is, bounded by [timeout], and reports it as up or down — never throws. */
class ModelServiceProbe(
    channel: Channel,
    private val timeout: Duration,
) {
    private val stub = ModelServiceCoroutineStub(channel)

    suspend fun probe(): ModelServiceStatus =
        try {
            // The deadline is fixed when the stub is derived, so derive one per call.
            val serviceInfo =
                stub
                    .withDeadlineAfter(timeout.inWholeMilliseconds, TimeUnit.MILLISECONDS)
                    .getServiceInfo(getServiceInfoRequest {})
            ModelServiceStatus.Up(version = serviceInfo.version, runtime = serviceInfo.runtime)
        } catch (statusException: StatusException) {
            ModelServiceStatus.Down(reason = statusException.status.code.name)
        }
}
