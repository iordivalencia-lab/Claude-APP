



\# APP RESTAURANTE — HISTORIAL DE CAMBIOS



\*\*Documento:\*\* CHANGELOG.md  

\*\*Proyecto:\*\* APP RESTAURANTE  

\*\*Organización:\*\* PanoramaCafe  

\*\*Formato:\*\* Historial cronológico de cambios técnicos y funcionales.



Este documento registra las modificaciones realizadas al proyecto. Su objetivo es mantener trazabilidad y facilitar la continuidad entre sesiones de desarrollo.



\---



\## \[2026-12-24] — Inicialización del control de versiones



\*\*Categoría:\*\* Infraestructura y control de versiones.



\### Cambios realizados



\- Instalación de Git para Windows.

\- Configuración de identidad global:

&#x20; - Usuario: PanoramaCafe.

&#x20; - Correo: panoramaacaffe@gmail.com.

\- Inicialización del repositorio Git local.

\- Configuración de la rama principal `main`.

\- Configuración del repositorio remoto `origin`.

\- Conexión con GitHub.

\- Verificación del archivo `.gitignore`.

\- Confirmación de exclusión de `.env.local`.

\- Confirmación de exclusión de `node\_modules/`.

\- Confirmación de exclusión de `dist/`.



\### Primer commit



\- Identificador: `0105731`.

\- Mensaje: `Initial commit - APP RESTAURANTE`.

\- Archivos registrados: 27.

\- Líneas agregadas: 4,887.



\### Respaldo remoto



\- Repositorio: `PanoramaCafe/APP-RESTAURANTE`.

\- Visibilidad: privado.

\- Rama: `main`.

\- Primera publicación realizada correctamente mediante `git push`.



\### Resultado



Repositorio local y remoto conectados y sincronizados.



\---



\## \[2026-12-24] — Consolidación documental del proyecto



\*\*Categoría:\*\* Documentación y continuidad.



\### Documentos creados



\- `PROJECT\_CONTEXT.md`

\- `CURRENT\_STATUS.md`

\- `CHANGELOG.md`



\### Objetivo



Establecer documentación permanente para conservar:



\- Visión general.

\- Arquitectura.

\- Estado técnico.

\- Decisiones.

\- Cambios históricos.

\- Pendientes.



\### Resultado



Documentación inicial de continuidad en construcción.



\---



\## \[2026-12-24] — Estado inicial de Supabase documentado



\*\*Categoría:\*\* Backend y seguridad.



\### Antecedentes



Se documentaron las migraciones remotas 005 a 010, aplicadas antes de la creación de este historial.



\### Cambios registrados



\- Identidad de administración general.

\- Catálogo de permisos.

\- Asignación de permisos por rol.

\- Excepciones individuales.

\- Refuerzo de políticas RLS.

\- Protección de funciones operativas.

\- Control de permisos de clientes y equipo.



\### Observación



Este registro documenta cambios previamente realizados y no representa una nueva aplicación de migraciones en esta fecha.



La sincronización del historial SQL local permanece pendiente.



\---



\## Plantilla para futuros cambios



Cada modificación importante deberá registrarse utilizando esta estructura:



\### \[AAAA-MM-DD] — Nombre del cambio



\*\*Categoría:\*\* Frontend / Backend / Seguridad / Base de datos / Arquitectura / Infraestructura / Documentación.



\*\*Objetivo:\*\*



Descripción del propósito del cambio.



\*\*Archivos modificados:\*\*



\- Ruta del archivo.

\- Ruta del archivo.



\*\*Cambios realizados:\*\*



\- Descripción concreta.

\- Descripción concreta.



\*\*Validaciones:\*\*



\- Pruebas ejecutadas.

\- Resultados obtenidos.



\*\*Impacto:\*\*



Descripción de las funcionalidades afectadas.



\*\*Pendientes:\*\*



Problemas o tareas que continúan abiertas.



\*\*Commit:\*\*



Identificador del commit relacionado, cuando exista.



\---



\## Reglas de mantenimiento



1\. Registrar cambios reales, no planes.

2\. No eliminar registros anteriores.

3\. Mantener el orden cronológico.

4\. Identificar archivos modificados.

5\. Registrar pruebas y resultados.

6\. Identificar cambios que afecten a Supabase.

7\. Documentar cambios de seguridad.

8\. Registrar correcciones y regresiones.

9\. Vincular los cambios con sus commits cuando sea posible.

10\. No declarar una tarea terminada sin evidencia de validación.



\---



\*\*FIN DE CHANGELOG.md\*\*



## 2026-12-28 — Acceso y navegación del panel

- Corregido: tras iniciar sesión o recargar podía aparecer por un instante "Cuenta sin restaurante asignado".
- Corregido: un fallo al cargar membresías se mostraba como cuenta sin restaurante; ahora permite reintentar.
- Corregido: el panel mostraba "Propietario:" seguido del rol, para cualquier rol.
- Cada módulo tiene dirección propia (`/panel/:slug/:module`); recargar conserva la sección.
- Nuevas pruebas (`npm test`) y consultas de solo lectura en `supabase/`.
- Validación: build, lint, 3 pruebas y prueba en navegador con Supabase simulado. Sin probar contra el Supabase real.
- Supabase: sin cambios.


## 2026-12-28 — Migraciones recuperadas y corrección 011 (pendiente de aplicar)

- Recuperadas 001–010 desde Supabase a `supabase/migrations/` (idénticas por MD5).
- `supabase/seed_desarrollo.sql`: paso previo a la 005 en una base vacía.
- Nueva 011: el público vuelve a poder leer el menú; una variante o categoría no puede cruzar negocios; con `team.manage` ya no se puede ascender uno mismo ni tocar propietarios.
- Probado en PostgreSQL 16 local con un sustituto de `auth`. Supabase usa PostgreSQL 17.
- 011 NO aplicada a ningún proyecto. La base original solo se leyó.
- Pendiente: auditar `create_order_from_cart` y el resto de funciones públicas.
