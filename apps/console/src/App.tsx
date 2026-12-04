import {SystemStatusPanel} from './SystemStatusPanel';

export function App() {
  return (
    <main className="console">
      <header className="console-header">
        <h1>Dualkey</h1>
        <p>LLMs propose; deterministic policy and humans hold the second key.</p>
      </header>
      <SystemStatusPanel />
    </main>
  );
}
