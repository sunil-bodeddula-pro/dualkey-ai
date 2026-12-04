package dualkey.controlplane

/** What the control plane knows about the model service it depends on. */
sealed interface ModelServiceStatus {
    /** The model service answered within the deadline. */
    data class Up(val version: String, val runtime: String) : ModelServiceStatus

    /** The model service did not answer; [reason] is a gRPC status code name, never a message body. */
    data class Down(val reason: String) : ModelServiceStatus
}
