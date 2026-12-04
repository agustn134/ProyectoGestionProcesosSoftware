// Prueba de carga controlada del despliegue en AWS (Unidad 3 - Rendimiento).
// Rutas sin credenciales: ninguna contrasena ni dato real entra en este archivo.
//  - GET  /                    pagina de inicio servida por el cliente
//  - GET  /login               pantalla de acceso (estatica)
//  - POST /consultarProyectos  cliente -> API -> base de datos (recorre toda la cadena)
import http from 'k6/http';
import { check, sleep, group } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://77.112.49.81:8080';

export const options = {
  stages: [
    { duration: '30s', target: 5 },   // calentamiento
    { duration: '1m',  target: 5 },   // carga baja
    { duration: '30s', target: 15 },
    { duration: '1m',  target: 15 },  // carga media
    { duration: '30s', target: 30 },
    { duration: '1m',  target: 30 },  // carga alta para 2 vCPU
    { duration: '30s', target: 0 },   // enfriamiento
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],                                // menos de 1 % de errores
    'http_req_duration{tipo:pagina}': ['p(95)<800'],               // paginas del cliente
    'http_req_duration{tipo:api}': ['p(95)<1500'],                 // cadena cliente -> API -> BD
    checks: ['rate>0.99'],
  },
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'max'],
};

export default function () {
  group('paginas', () => {
    const r1 = http.get(`${BASE_URL}/`, { tags: { tipo: 'pagina' } });
    check(r1, { 'GET / responde 200': (r) => r.status === 200 });
    const r2 = http.get(`${BASE_URL}/login`, { tags: { tipo: 'pagina' } });
    check(r2, { 'GET /login responde 200': (r) => r.status === 200 });
  });
  group('api', () => {
    const r3 = http.post(`${BASE_URL}/consultarProyectos`, null, {
      headers: { 'Content-Type': 'application/json' },
      tags: { tipo: 'api' },
    });
    check(r3, { 'POST /consultarProyectos responde 200': (r) => r.status === 200 });
  });
  sleep(1); // tiempo de lectura de un usuario
}
