import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = 'https://chem-exam.pages.dev';

export const options = {
  stages: [
    { duration: '15s', target: 10 },
    { duration: '30s', target: 20 },
    { duration: '15s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'],
  },
};

export function setup() {
  if (!__ENV.GOOGLE_ID_TOKEN && !__ENV.GOOGLE_ACCESS_TOKEN) {
    return { sessionCookie: '' };
  }

  const payload = JSON.stringify({
    accessToken: __ENV.GOOGLE_ACCESS_TOKEN || '',
    idToken: __ENV.GOOGLE_ID_TOKEN || '',
  });

  const res = http.post(`${BASE_URL}/api/login/google`, payload, {
    headers: { 'Content-Type': 'application/json' },
  });

  check(res, {
    'Google login status is 200': (r) => r.status === 200,
  });

  const sessionCookie = res.cookies['__Host-session']
    ? res.cookies['__Host-session'][0].value
    : '';

  return { sessionCookie };
}

export default function (data) {
  const homeRes = http.get(`${BASE_URL}/`);
  check(homeRes, { 'home 200': (r) => r.status === 200 });

  if (data.sessionCookie) {
    const params = {
      headers: { Cookie: `__Host-session=${data.sessionCookie}` },
    };

    const bootRes = http.get(`${BASE_URL}/api/boot`, params);
    check(bootRes, { 'boot 200': (r) => r.status === 200 });

    const examsRes = http.get(`${BASE_URL}/api/exams`, params);
    check(examsRes, { 'exams 200': (r) => r.status === 200 });
  }

  sleep(1);
}
