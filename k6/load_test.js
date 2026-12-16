import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = 'https://chem-exam.pages.dev';

export const options = {
  stages: [
    { duration: '10s', target: 50 },
    { duration: '20s', target: 200 },
    { duration: '30s', target: 500 },
    { duration: '30s', target: 500 },
    { duration: '15s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<3000'],
    http_req_failed: ['rate<0.05'],
  },
};

export function setup() {
  const raw = (__ENV.SESSION_COOKIE || __ENV.GOOGLE_ID_TOKEN || '').trim();
  if (!raw) return { sessionCookie: '' };

  // إذا كان التوكن كوكي جلسة مباشر (__Host-session يتكون من جزأين مفصولين بنقطة)
  if (raw.split('.').length === 2) {
    return { sessionCookie: raw.replace(/^__Host-session=/, '') };
  }

  // إذا كان Google ID Token (3 أجزاء)
  const payload = JSON.stringify({ idToken: raw });
  const res = http.post(`${BASE_URL}/api/login/google`, payload, {
    headers: { 'Content-Type': 'application/json' },
  });
  check(res, { 'Google login 200': (r) => r.status === 200 });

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
