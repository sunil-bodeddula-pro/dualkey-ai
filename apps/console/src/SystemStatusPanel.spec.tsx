import {cleanup, render, screen, within} from '@testing-library/react';
import {afterEach, describe, expect, it, vi} from 'vitest';

import {SystemStatusPanel} from './SystemStatusPanel';

function stubFetch(response: Promise<Response>) {
  vi.stubGlobal('fetch', vi.fn(() => response));
}

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('SystemStatusPanel', () => {
  it('shows both services with their versions when they are up', async () => {
    stubFetch(
      Promise.resolve(
        Response.json({
          controlPlane: {status: 'UP', version: '1.0.0', runtime: 'kotlin 2.4.20 on jvm 25'},
          modelService: {status: 'UP', version: '1.0.0', runtime: 'python 3.13.5'},
        }),
      ),
    );

    render(<SystemStatusPanel />);

    const modelService = await screen.findByRole('article', {name: 'Model service'});
    expect(within(modelService).getByText('Up')).toBeDefined();
    expect(within(modelService).getByText('python 3.13.5')).toBeDefined();
  });

  it('explains when the model service is down', async () => {
    stubFetch(
      Promise.resolve(
        Response.json({
          controlPlane: {status: 'UP', version: '1.0.0', runtime: 'kotlin 2.4.20 on jvm 25'},
          modelService: {status: 'DOWN', reason: 'UNAVAILABLE'},
        }),
      ),
    );

    render(<SystemStatusPanel />);

    const modelService = await screen.findByRole('article', {name: 'Model service'});
    expect(within(modelService).getByText('Down')).toBeDefined();
    expect(within(modelService).getByText(/UNAVAILABLE/)).toBeDefined();
  });

  it('tells the operator how to start the control plane when it is unreachable', async () => {
    stubFetch(Promise.reject(new TypeError('Failed to fetch')));

    render(<SystemStatusPanel />);

    expect(await screen.findByText(/control plane is not reachable/)).toBeDefined();
  });
});
