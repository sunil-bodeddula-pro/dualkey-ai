import {useCallback, useEffect, useState} from 'react';

import {type ServiceStatus, type SystemStatus, fetchSystemStatus} from './systemStatus';

type PanelState =
  | {kind: 'loading'}
  | {kind: 'loaded'; systemStatus: SystemStatus; checkedAt: Date}
  | {kind: 'unreachable'};

interface ServiceCardProps {
  title: string;
  role: string;
  serviceStatus: ServiceStatus;
}

function ServiceCard({title, role, serviceStatus}: ServiceCardProps) {
  const isUp = serviceStatus.status === 'UP';
  return (
    <article className={`service-card ${isUp ? 'is-up' : 'is-down'}`} aria-label={title}>
      <header>
        <h3>{title}</h3>
        <span className="status-pill">{isUp ? 'Up' : 'Down'}</span>
      </header>
      <p className="service-role">{role}</p>
      {serviceStatus.status === 'UP' ? (
        <dl>
          <dt>Version</dt>
          <dd>{serviceStatus.version}</dd>
          <dt>Runtime</dt>
          <dd>{serviceStatus.runtime}</dd>
        </dl>
      ) : (
        <p className="service-reason">Not reachable from the control plane ({serviceStatus.reason}).</p>
      )}
    </article>
  );
}

/** Shows whether both backend services are running and connected. */
export function SystemStatusPanel() {
  const [panelState, setPanelState] = useState<PanelState>({kind: 'loading'});

  const refresh = useCallback(async (signal?: AbortSignal) => {
    setPanelState({kind: 'loading'});
    try {
      const systemStatus = await fetchSystemStatus(signal);
      setPanelState({kind: 'loaded', systemStatus, checkedAt: new Date()});
    } catch (error) {
      if (error instanceof DOMException && error.name === 'AbortError') return;
      setPanelState({kind: 'unreachable'});
    }
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    void refresh(controller.signal);
    return () => controller.abort();
  }, [refresh]);

  return (
    <section className="system-status" aria-labelledby="system-status-title">
      <header className="section-header">
        <h2 id="system-status-title">System status</h2>
        <button type="button" onClick={() => void refresh()} disabled={panelState.kind === 'loading'}>
          Check again
        </button>
      </header>
      <div role="status" aria-live="polite">
        {panelState.kind === 'loading' && <p>Checking services…</p>}
        {panelState.kind === 'unreachable' && (
          <p className="panel-error">
            The control plane is not reachable. Start it with <code>bazel run //services/control_plane:server</code>.
          </p>
        )}
        {panelState.kind === 'loaded' && (
          <>
            <div className="service-grid">
              <ServiceCard
                title="Control plane"
                role="Decides and acts: policy gates, approvals, every side effect."
                serviceStatus={panelState.systemStatus.controlPlane}
              />
              <ServiceCard
                title="Model service"
                role="Proposes only: the one component that talks to a model."
                serviceStatus={panelState.systemStatus.modelService}
              />
            </div>
            <p className="checked-at">Checked at {panelState.checkedAt.toLocaleTimeString()}</p>
          </>
        )}
      </div>
    </section>
  );
}
