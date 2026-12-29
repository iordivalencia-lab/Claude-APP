



\# APP RESTAURANTE — ESTADO ACTUAL DEL PROYECTO



\*\*Documento:\*\* CURRENT\_STATUS.md  

\*\*Versión:\*\* 1.0  

\*\*Fecha de actualización:\*\* 24 de diciembre de 2026  

\*\*Estado general:\*\* Proyecto en desarrollo activo.  

\*\*Repositorio:\*\* PanoramaCafe/APP-RESTAURANTE  

\*\*Rama principal:\*\* main



\---



\## 1. RESUMEN EJECUTIVO



APP RESTAURANTE cuenta con una aplicación web funcional en su etapa inicial, desarrollada con React, Vite y TypeScript, conectada a Supabase.



Se ha establecido un sistema de control de versiones con Git y un repositorio privado en GitHub.



También se han aplicado remotamente las primeras migraciones de identidad, permisos y seguridad de Supabase, hasta la migración 010.



El proyecto se encuentra en una etapa de consolidación de arquitectura, documentación, seguridad e implementación progresiva de funcionalidades.



No debe considerarse que la plataforma multisectorial completa ya está desarrollada.



\## 2. ENTORNO DE DESARROLLO



| Elemento | Estado |

|---|---|

| Sistema operativo | Windows 11 |

| Terminal | PowerShell |

| Node.js | 26.15.1 |

| npm | 11.21.3 |

| Vite | 8.4.6 |

| React | 19.3.1 |

| TypeScript | Instalado |

| React Router | Instalado |

| Supabase JS | ^2.121.0 |

| Git | Instalado |

| GitHub | Conectado |



\### Ubicación local



`C:\\Users\\iordi\\APP-RESTAURANTE`



\### Servidor de desarrollo



`http://localhost:5173/`



El servidor se ejecuta en una ventana de PowerShell independiente. No cerrar esa ventana cuando se encuentre trabajando en la aplicación.



Utilizar una segunda ventana de PowerShell para ejecutar comandos y administrar el proyecto.



\### Particularidades de Windows



Para ejecutar npm desde PowerShell se utiliza:



`npm.cmd`



Esto evita problemas con las políticas de ejecución de scripts.



\## 3. CONTROL DE VERSIONES



\### Git local



\- Repositorio inicializado.

\- Identidad configurada: PanoramaCafe.

\- Correo configurado: panoramaacaffe@gmail.com.

\- Rama principal: main.



\### GitHub



\- Organización/usuario: PanoramaCafe.

\- Repositorio: APP-RESTAURANTE.

\- Visibilidad: Private.

\- URL: https://github.com/PanoramaCafe/APP-RESTAURANTE.git.

\- Rama remota: origin/main.



\### Primera versión registrada



\- Commit inicial: `0105731`.

\- Mensaje: Initial commit - APP RESTAURANTE.

\- Archivos registrados: 27.

\- Líneas agregadas: 4,887.



La primera versión se subió correctamente a GitHub.



En la última comprobación, el repositorio local estaba sincronizado con el remoto y no tenía cambios pendientes.



\### Exclusiones de seguridad



El archivo `.gitignore` excluye:



\- `.env.local`, mediante `\*.local`.

\- `node\_modules/`.

\- `dist/`.



No modificar estas protecciones sin revisar previamente sus implicaciones.



\## 4. ESTRUCTURA LOCAL IDENTIFICADA



Archivos principales:



\- `.gitignore`

\- `README.md`

\- `package.json`

\- `package-lock.json`

\- `index.html`

\- `vite.config.ts`

\- `tsconfig.json`

\- `tsconfig.app.json`

\- `tsconfig.node.json`

\- `eslint.config.js`



Código fuente identificado:



\- `src/App.tsx`

\- `src/App.css`

\- `src/index.css`

\- `src/main.tsx`

\- `src/lib/supabase.ts`

\- `src/features/auth/`

\- `src/features/store-tablet/`

\- `src/assets/`



Archivos relevantes de autenticación:



\- `LoginPage.tsx`

\- `LoginPage.css`

\- `StoreRouteGuard.tsx`

\- `useAuthStore.ts`



Archivos relevantes del panel:



\- `DashboardLayout.tsx`

\- `DashboardLayout.css`



También existe `src/App.backup.tsx`.



No asumir que este archivo es prescindible: revisar su contenido y referencias antes de eliminarlo.



Esta estructura corresponde al estado inicial registrado en Git. Debe verificarse contra el repositorio real antes de realizar cambios.



\## 5. ESTADO DEL FRONTEND



\### Implementado o identificado



\- Aplicación React con Vite.

\- Configuración TypeScript.

\- Integración del cliente Supabase.

\- Componentes de autenticación.

\- Protección de rutas del establecimiento.

\- Estructura inicial del panel de negocio.

\- Establecimiento piloto Panorama Café.



\### Pendiente de auditoría



\- Verificar todas las rutas implementadas.

\- Revisar la arquitectura actual de componentes.

\- Identificar componentes reutilizables.

\- Revisar estados de autenticación.

\- Comprobar la correspondencia entre permisos del backend y permisos visuales.

\- Revisar experiencia de usuario y diseño responsive.

\- Verificar los flujos completos del panel.

\- Evaluar rendimiento y accesibilidad.



\### No considerar implementado sin comprobación



\- Marketplace gastronómico completo.

\- Marketplace multisectorial.

\- Panel administrativo general completo.

\- Gestión integral de múltiples negocios.

\- PWA.

\- Capacitor.

\- Aplicaciones móviles publicadas.



\## 6. ESTADO DE SUPABASE



\### Proyecto



\- Nombre: App Restaurante.

\- ID: `owgtuchohcwtmtyzywxx`.

\- Región: us-east-1.

\- Estado conocido: ACTIVE\_HEALTHY.



\### Tablas identificadas



1\. audit\_logs

2\. categories

3\. customer\_phone\_guards

4\. customers

5\. loyalty\_ledger

6\. order\_items

7\. orders

8\. product\_variants

9\. products

10\. promotion\_redemptions

11\. promotion\_rewards

12\. promotions

13\. punch\_cards

14\. store\_members

15\. store\_secrets

16\. stores

17\. platform\_members

18\. permissions

19\. role\_permissions

20\. store\_member\_permissions



Las 20 tablas identificadas tienen RLS habilitado según las verificaciones realizadas.



\### Migraciones aplicadas remotamente



| Migración | Descripción |

|---|---|

| 001–004 | Migraciones anteriores existentes en Supabase |

| 005 | Identidad de plataforma y permisos |

| 006 | Refuerzo de seguridad de funciones |

| 007 | Catálogo de permisos y reducción de privilegios |

| 008 | Aplicación de permisos en políticas RLS |

| 009 | Aplicación de permisos en funciones operativas |

| 010 | Permisos de clientes, equipo y canje de recompensas |



Las migraciones 005 a 010 fueron aplicadas correctamente en Supabase.



\### Identidad y permisos



Se creó el sistema de administración general mediante `platform\_members`.



Se configuraron:



\- Un superadministrador.

\- 18 permisos en el catálogo.

\- 17 permisos predeterminados para admin.

\- 10 permisos predeterminados para staff.

\- Permisos individuales mediante `store\_member\_permissions`.



El propietario conserva acceso completo al negocio.



\### Funciones operativas protegidas



Se incorporaron verificaciones de permisos en:



\- cancel\_order\_with\_side\_effects

\- complete\_order\_and\_stamp

\- confirm\_order\_and\_queue\_pos

\- grant\_pos\_stamp\_and\_rollover

\- issue\_reward\_and\_rollover\_card



\### Verificaciones realizadas



\- Existencia del catálogo de permisos.

\- Asignaciones predeterminadas por rol.

\- Existencia del superadministrador.

\- RLS habilitado.

\- Protección de determinadas funciones operativas.

\- Restricción de acceso a `store\_secrets`.

\- Prueba de permisos del superadministrador.

\- Pruebas de privilegios de tablas y funciones seleccionadas.



\### Pendientes de seguridad



La seguridad no está certificada como terminada.



Se necesita:



1\. Probar una cuenta real de propietario.

2\. Probar una cuenta real de administrador.

3\. Probar una cuenta real de staff.

4\. Probar permisos individuales de autorización y denegación.

5\. Ejecutar pruebas negativas de acceso.

6\. Revisar posibles problemas de recursividad en políticas RLS.

7\. Auditar las funciones públicas de pedidos y seguimiento.

8\. Verificar exposición de información de clientes.

9\. Revisar privilegios restantes de funciones auxiliares.

10\. Revisar índices y rendimiento de consultas.

11\. Comprobar protección de datos en operaciones entre establecimientos.



No declarar terminada la auditoría hasta contar con resultados documentados.



\## 7. MIGRACIONES LOCALES



Las migraciones 005 a 010 fueron aplicadas remotamente.



Sin embargo, al último estado conocido, el proyecto local no tenía una carpeta `supabase` ni los archivos SQL correspondientes organizados en Git.



Esta es una tarea pendiente prioritaria.



Antes de sincronizar o reconstruir el historial:



\- Revisar qué archivos existen realmente.

\- Recuperar las definiciones exactas de las migraciones.

\- Conservar el orden histórico.

\- Evitar aplicar nuevamente migraciones ya ejecutadas.

\- No inventar archivos SQL basados únicamente en descripciones.

\- Verificar correspondencia entre historial remoto y local.



\## 8. DATOS DEL NEGOCIO PILOTO



El establecimiento inicial es Panorama Café.



El proyecto contempla validar progresivamente:



\- Menú digital.

\- Categorías.

\- Productos y variantes.

\- Disponibilidad.

\- Pedidos.

\- Operación de cocina.

\- Promociones.

\- Clientes.

\- Fidelización.

\- Ventas y reportes.

\- Configuración del negocio.



El modelo de datos ya contiene tablas relacionadas con varias de estas áreas.



La existencia de tablas no implica que todos los flujos estén implementados en el frontend.



\## 9. PWA Y APLICACIÓN MÓVIL



Estado: pendiente de implementación y validación.



La dirección tecnológica recomendada es:



React + Vite → Web responsive → PWA → Evaluación de Capacitor.



No realizar una migración a React Native sin una decisión arquitectónica expresa.



\## 10. RESPALDOS



Se cuenta con:



1\. Repositorio Git local.

2\. Repositorio privado GitHub.

3\. Primer commit registrado.

4\. Archivo ZIP de respaldo previo:



`C:\\Users\\iordi\\APP-RESTAURANTE-respaldo-2026-12-24.zip`



El ZIP fue verificado y excluye `.env.local`, `node\_modules` y `dist`.



\## 11. PRIORIDADES PENDIENTES



\### Prioridad 1 — Documentación y continuidad



\- Crear y mantener el contexto maestro.

\- Mantener actualizado este documento.

\- Crear CHANGELOG.md.

\- Crear SECURITY\_STATUS.md.

\- Crear NEXT\_TASK.md.

\- Establecer protocolo permanente de continuidad con Codex.



\### Prioridad 2 — Consolidación de Supabase



\- Recuperar migraciones SQL exactas.

\- Organizar el historial local.

\- Auditar las políticas RLS.

\- Realizar pruebas con distintos roles.

\- Documentar resultados.



\### Prioridad 3 — Auditoría del frontend



\- Inspeccionar estructura real.

\- Verificar autenticación.

\- Verificar autorización.

\- Revisar panel de negocio.

\- Identificar deuda técnica.

\- Establecer una arquitectura modular progresiva.



\### Prioridad 4 — Expansión funcional



\- Consolidar experiencia gastronómica.

\- Desarrollar marketplace público.

\- Desarrollar administración general.

\- Preparar incorporación de múltiples establecimientos.

\- Incorporar otros sectores progresivamente.



\### Prioridad 5 — Distribución



\- Evaluar PWA.

\- Evaluar Capacitor.

\- Preparar estrategia de publicación móvil.



\## 12. REGLAS PARA ACTUALIZAR ESTE DOCUMENTO



Actualizar este documento cuando:



\- Se complete una funcionalidad importante.

\- Se cambie la arquitectura.

\- Se modifique la estructura del backend.

\- Se aplique una migración.

\- Se corrija un problema de seguridad.

\- Se incorpore una tecnología.

\- Cambie una prioridad importante.



No registrar como terminado algo que solamente se haya propuesto o planificado.



Cada actualización debe distinguir:



\- Implementado.

\- Verificado.

\- Pendiente.

\- En investigación.

\- Propuesto.



\---



\*\*FIN DE CURRENT\_STATUS.md\*\*

