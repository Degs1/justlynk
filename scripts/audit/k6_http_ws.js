import http from 'k6/http';
import ws from 'k6/ws';
import { check, sleep } from 'k6';
import { Counter, Trend } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'http://127.0.0.1:18080';
const WS_URL = __ENV.WS_URL || 'ws://127.0.0.1:18080/ws/app';
const ACCESS_TOKEN = __ENV.ACCESS_TOKEN || '';
const PROJECT_ID = __ENV.PROJECT_ID || '';
const DEVICE_ID = __ENV.DEVICE_ID || '';
const DEVICE_SECRET = __ENV.DEVICE_SECRET || '';
const DURATION = __ENV.DURATION || '15s';

const httpLatency = new Trend('jl_http_latency_ms', true);
const wsMessages = new Counter('jl_ws_messages');
const wsErrors = new Counter('jl_ws_errors');
const apiErrors = new Counter('jl_api_errors');

export const options = {
  scenarios: {
    http_api_and_ingest: {
      executor: 'constant-vus',
      vus: Number(__ENV.HTTP_VUS || 40),
      duration: DURATION,
      exec: 'httpWorkload',
    },
    ws_app_clients: {
      executor: 'constant-vus',
      vus: Number(__ENV.WS_VUS || 20),
      duration: DURATION,
      exec: 'wsWorkload',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.05'],
  },
};

export function httpWorkload() {
  const authHeaders = {
    headers: {
      Authorization: `Bearer ${ACCESS_TOKEN}`,
      'Content-Type': 'application/json',
    },
  };

  const r1 = http.get(`${BASE_URL}/api/v1/projects`, authHeaders);
  httpLatency.add(r1.timings.duration);
  if (!check(r1, { 'projects 200': (r) => r.status === 200 })) {
    apiErrors.add(1);
  }

  const r2 = http.get(`${BASE_URL}/api/v1/projects/${PROJECT_ID}/dashboard`, authHeaders);
  httpLatency.add(r2.timings.duration);
  if (!check(r2, { 'dashboard 200': (r) => r.status === 200 })) {
    apiErrors.add(1);
  }

  const ingestPayload = JSON.stringify({
    values: {
      temperature: 22.0 + Math.random() * 12.0,
      humidity: Math.round(45 + Math.random() * 30),
    },
  });
  const r3 = http.post(`${BASE_URL}/api/v1/ingest/telemetry`, ingestPayload, {
    headers: {
      'Content-Type': 'application/json',
      'X-Device-ID': DEVICE_ID,
      'X-Device-Secret': DEVICE_SECRET,
    },
  });
  httpLatency.add(r3.timings.duration);
  if (
    !check(r3, {
      'ingest 200 or 429': (r) => r.status === 200 || r.status === 429,
    })
  ) {
    apiErrors.add(1);
  }

  if (Math.random() < 0.25) {
    const cmdPayload = JSON.stringify({ value: Math.random() > 0.5 });
    const r4 = http.post(
      `${BASE_URL}/api/v1/projects/${PROJECT_ID}/variables/pump_status/command`,
      cmdPayload,
      authHeaders
    );
    httpLatency.add(r4.timings.duration);
    if (
      !check(r4, {
        'cmd 200 or 429 or 409': (r) =>
          r.status === 200 || r.status === 429 || r.status === 409,
      })
    ) {
      apiErrors.add(1);
    }
  }

  sleep(0.15);
}

export function wsWorkload() {
  const url = `${WS_URL}?token=${encodeURIComponent(ACCESS_TOKEN)}`;
  const res = ws.connect(url, {}, function (socket) {
    socket.on('open', () => {
      socket.send(
        JSON.stringify({
          type: 'subscribe',
          project_id: PROJECT_ID,
        })
      );
    });
    socket.on('message', () => {
      wsMessages.add(1);
    });
    socket.on('error', () => {
      wsErrors.add(1);
    });
    socket.setTimeout(() => {
      socket.close();
    }, 13000);
  });
  if (!check(res, { 'ws status 101': (r) => r && r.status === 101 })) {
    wsErrors.add(1);
  }
  sleep(0.5);
}
