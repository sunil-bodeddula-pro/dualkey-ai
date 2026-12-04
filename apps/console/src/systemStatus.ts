/** What the control plane reports about itself and the model service (GET /api/v1/system-status). */

export type ServiceStatus =
  | {status: 'UP'; version: string; runtime: string}
  | {status: 'DOWN'; reason: string};

export interface SystemStatus {
  controlPlane: ServiceStatus;
  modelService: ServiceStatus;
}

const SYSTEM_STATUS_PATH = '/api/v1/system-status';

/** Thrown when the control plane itself cannot be reached or answers with something unexpected. */
export class ControlPlaneUnreachableError extends Error {}

function parseServiceStatus(value: unknown): ServiceStatus {
  if (typeof value !== 'object' || value === null) {
    throw new ControlPlaneUnreachableError('malformed service status');
  }
  const record = value as Record<string, unknown>;
  if (record.status === 'UP' && typeof record.version === 'string' && typeof record.runtime === 'string') {
    return {status: 'UP', version: record.version, runtime: record.runtime};
  }
  if (record.status === 'DOWN' && typeof record.reason === 'string') {
    return {status: 'DOWN', reason: record.reason};
  }
  throw new ControlPlaneUnreachableError('malformed service status');
}

/** Validates the response shape instead of trusting it, so a bad deploy shows an error rather than a blank panel. */
export function parseSystemStatus(body: unknown): SystemStatus {
  if (typeof body !== 'object' || body === null) {
    throw new ControlPlaneUnreachableError('malformed system status');
  }
  const record = body as Record<string, unknown>;
  return {
    controlPlane: parseServiceStatus(record.controlPlane),
    modelService: parseServiceStatus(record.modelService),
  };
}

export async function fetchSystemStatus(signal?: AbortSignal): Promise<SystemStatus> {
  let response: Response;
  try {
    response = await fetch(SYSTEM_STATUS_PATH, {signal, headers: {Accept: 'application/json'}});
  } catch (error) {
    if (error instanceof DOMException && error.name === 'AbortError') throw error;
    throw new ControlPlaneUnreachableError('network error');
  }
  if (!response.ok) {
    throw new ControlPlaneUnreachableError(`HTTP ${response.status}`);
  }
  return parseSystemStatus(await response.json());
}
