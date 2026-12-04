import {describe, expect, it} from 'vitest';

import {ControlPlaneUnreachableError, parseSystemStatus} from './systemStatus';

describe('parseSystemStatus', () => {
  it('accepts a status with one service up and one down', () => {
    const systemStatus = parseSystemStatus({
      controlPlane: {status: 'UP', version: '1.0.0', runtime: 'kotlin 2.4.20 on jvm 25'},
      modelService: {status: 'DOWN', reason: 'UNAVAILABLE'},
    });

    expect(systemStatus.controlPlane).toEqual({status: 'UP', version: '1.0.0', runtime: 'kotlin 2.4.20 on jvm 25'});
    expect(systemStatus.modelService).toEqual({status: 'DOWN', reason: 'UNAVAILABLE'});
  });

  it.each([null, 'ok', {}, {controlPlane: {status: 'UP'}, modelService: {status: 'DOWN', reason: 'X'}}])(
    'rejects a malformed body: %j',
    (body) => {
      expect(() => parseSystemStatus(body)).toThrow(ControlPlaneUnreachableError);
    },
  );
});
