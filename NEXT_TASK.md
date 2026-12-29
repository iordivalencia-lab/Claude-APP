



\# APP RESTAURANTE — INSTRUCCIONES DE CONTINUIDAD



\*\*Documento:\*\* NEXT\_TASK.md  

\*\*Versión:\*\* 1.0  

\*\*Fecha:\*\* 24 de diciembre de 2026  

\*\*Proyecto:\*\* APP RESTAURANTE  

\*\*Responsable del proyecto:\*\* PanoramaCafe



\---



\## 1. OBJETIVO



Este documento establece el punto de partida obligatorio para cualquier nueva sesión de desarrollo con Codex o ChatGPT.



Su finalidad es evitar la pérdida de contexto, decisiones, avances y tareas pendientes cuando:



\- Se agoten los límites de uso.

\- Se cierre una sesión.

\- Se cambie de conversación.

\- Se incorpore otro desarrollador.

\- Se interrumpa temporalmente el trabajo.



La continuidad debe depender de la documentación y del estado real del repositorio, no exclusivamente del historial de conversaciones.



\## 2. LECTURA OBLIGATORIA ANTES DE TRABAJAR



Al iniciar una nueva sesión, leer en este orden:



1\. `PROJECT\_CONTEXT.md`

2\. `CURRENT\_STATUS.md`

3\. `NEXT\_TASK.md`

4\. `CHANGELOG.md`

5\. `SECURITY\_STATUS.md`



Después:



\- Inspeccionar el repositorio.

\- Verificar la rama actual.

\- Verificar los cambios pendientes.

\- Revisar los últimos commits.

\- Comprobar que la documentación coincide con el código.



No asumir que los documentos están actualizados sin comprobarlos.



\## 3. ESTADO DE PARTIDA CONOCIDO



El proyecto cuenta con:



\- React.

\- Vite.

\- TypeScript.

\- React Router.

\- Supabase.

\- Autenticación inicial.

\- Panel inicial de negocio.

\- Sistema de permisos en Supabase.

\- Repositorio Git local.

\- Repositorio privado en GitHub.

\- Primer commit registrado y publicado.



Las migraciones remotas 005 a 010 ya fueron aplicadas.



La aplicación se encuentra en desarrollo y no debe interpretarse como una plataforma multisectorial terminada.



\## 4. PRIMERA TAREA: AUDITORÍA DEL REPOSITORIO



Antes de programar nuevas funcionalidades, realizar una inspección técnica del estado real.



\### Objetivos



1\. Identificar la estructura completa del proyecto.

2\. Revisar `package.json`.

3\. Revisar las rutas actuales.

4\. Revisar autenticación.

5\. Revisar protección de rutas.

6\. Revisar el panel de negocio.

7\. Revisar la integración con Supabase.

8\. Identificar componentes reutilizables.

9\. Identificar duplicaciones.

10\. Detectar deuda técnica.

11\. Verificar la compilación.

12\. Identificar funcionalidades existentes que deben conservarse.



\### Archivos de interés inicial



\- `src/App.tsx`

\- `src/App.css`

\- `src/index.css`

\- `src/main.tsx`

\- `src/lib/supabase.ts`

\- `src/features/auth/`

\- `src/features/store-tablet/`

\- `package.json`

\- `vite.config.ts`



La inspección debe ampliarse a cualquier otro archivo que resulte relevante.



\### Restricciones



No modificar archivos durante la primera fase de auditoría.



No eliminar componentes.



No instalar dependencias.



No modificar el esquema de Supabase.



No cambiar rutas ni comportamiento de autenticación.



El primer resultado debe ser un diagnóstico técnico documentado.



\## 5. SEGUNDA TAREA: RECONCILIACIÓN DE MIGRACIONES SUPABASE



Después de la auditoría inicial, revisar el historial de migraciones.



Las migraciones 005 a 010 fueron aplicadas remotamente, pero los archivos SQL locales no están organizados en el repositorio según el estado conocido.



Se debe:



1\. Inspeccionar el historial de migraciones remoto.

2\. Recuperar las definiciones SQL exactas.

3\. Identificar las migraciones 001 a 010.

4\. Comparar el historial local y remoto.

5\. Documentar diferencias.

6\. Organizar los archivos locales.

7\. Evitar aplicar migraciones repetidas.

8\. Verificar que el esquema documentado coincide con el real.



No inventar migraciones ni reconstruirlas únicamente a partir de descripciones.



No ejecutar cambios remotos durante esta etapa sin autorización.



\## 6. TERCERA TAREA: AUDITORÍA DE SEGURIDAD



Una vez reconciliado el esquema:



\- Probar propietario.

\- Probar administrador.

\- Probar staff.

\- Probar superadministrador.

\- Probar cliente.

\- Probar usuario anónimo.



Verificar:



\- RLS.

\- Permisos.

\- Excepciones individuales.

\- Aislamiento entre establecimientos.

\- Protección de clientes.

\- Protección de pedidos.

\- Funciones públicas.

\- Funciones SECURITY DEFINER.

\- Privilegios EXECUTE.



Actualizar `SECURITY\_STATUS.md` con resultados reales.



\## 7. CUARTA TAREA: PLAN DE ARQUITECTURA



Después de conocer el estado real, establecer un plan de evolución de la arquitectura.



Respetar la dirección aprobada:



\- Monolito modular.

\- Marketplace público.

\- Panel de negocio.

\- Administración general.

\- Núcleo compartido.

\- Módulos especializados.



No reorganizar toda la aplicación sin presentar primero un plan técnico y justificar sus beneficios.



\## 8. PROTOCOLO DE TRABAJO



Cada tarea debe seguir este proceso:



\### Fase 1 — Diagnóstico



\- Comprender el problema.

\- Revisar archivos afectados.

\- Identificar dependencias.

\- Determinar el impacto.



\### Fase 2 — Propuesta



\- Explicar qué se pretende modificar.

\- Identificar archivos afectados.

\- Justificar el cambio.

\- Identificar riesgos.

\- Definir cómo se validará.



\### Fase 3 — Implementación



\- Realizar cambios controlados.

\- Evitar modificaciones ajenas al objetivo.

\- Mantener compatibilidad.

\- Proteger credenciales.

\- Respetar las decisiones arquitectónicas.



\### Fase 4 — Validación



\- Ejecutar pruebas pertinentes.

\- Ejecutar compilación.

\- Revisar errores.

\- Verificar el funcionamiento afectado.



\### Fase 5 — Documentación



Actualizar:



\- `CURRENT\_STATUS.md`

\- `CHANGELOG.md`

\- `SECURITY\_STATUS.md`, cuando corresponda.

\- `NEXT\_TASK.md`



\### Fase 6 — Respaldo



\- Revisar `git status`.

\- Revisar diferencias.

\- Crear un commit descriptivo.

\- Subir a GitHub cuando corresponda.



\## 9. PROTOCOLO ANTE LÍMITES DE CODEX



Cuando la sesión se aproxime a su límite:



1\. Detener nuevas tareas no esenciales.

2\. Registrar el estado exacto del trabajo.

3\. Identificar los archivos modificados.

4\. Registrar los cambios terminados.

5\. Identificar los cambios incompletos.

6\. Registrar errores y pruebas.

7\. Actualizar `NEXT\_TASK.md`.

8\. Actualizar los demás documentos pertinentes.

9\. Crear un commit si el trabajo está en condiciones de guardarse.

10\. Indicar claramente cómo continuar.



No dejar modificaciones importantes sin documentar.



Si existen cambios incompletos, no presentarlos como terminados.



No descartar cambios sin autorización.



\## 10. FORMATO DE ENTREGA DE CADA SESIÓN



Toda sesión de desarrollo deberá finalizar con:



\*\*A. Resultado\*\*



Qué se hizo y qué se consiguió.



\*\*B. Archivos modificados\*\*



Lista de archivos afectados.



\*\*C. Validaciones\*\*



Pruebas realizadas y resultados.



\*\*D. Seguridad\*\*



Cambios de permisos, datos, autenticación o backend.



\*\*E. Estado de Git\*\*



Rama, commit y estado de sincronización.



\*\*F. Pendientes\*\*



Qué falta y por qué.



\*\*G. Continuación\*\*



Instrucciones concretas para la próxima sesión.



\## 11. REGLAS INNEGOCIABLES



\- No asumir que algo está implementado sin comprobarlo.

\- No modificar Supabase sin revisar el impacto.

\- No exponer credenciales.

\- No eliminar archivos sin autorización.

\- No instalar dependencias innecesarias.

\- No duplicar funcionalidades.

\- No debilitar la seguridad.

\- No reemplazar funcionalidades existentes sin evaluar su impacto.

\- No declarar pruebas exitosas si no se ejecutaron.

\- No alterar decisiones aprobadas sin documentar y justificar el cambio.



\## 12. INSTRUCCIÓN FINAL DE ARRANQUE



Al recibir este documento, no comenzar inmediatamente a programar.



Primero:



1\. Leer toda la documentación.

2\. Inspeccionar el repositorio.

3\. Verificar el estado actual.

4\. Comparar el estado real con la documentación.

5\. Entregar un diagnóstico.

6\. Identificar discrepancias.

7\. Proponer el siguiente trabajo.



La primera actividad será la auditoría técnica sin modificaciones del código.



\*\*El objetivo es continuar el proyecto con conocimiento verificable, trazabilidad y seguridad, no empezar de cero ni reconstruir decisiones ya tomadas.\*\*



\---



\*\*FIN DE NEXT\_TASK.md\*\*



## Continuación (2026-12-28)

1. Ejecutar `supabase/inspeccion_migraciones.sql` y `supabase/inspeccion_esquema.sql` en Supabase (solo lectura) y compartir el resultado.
2. Con eso: versionar las migraciones exactas, auditar RLS y construir Productos y categorías sobre las tablas existentes.
3. La visibilidad de módulos usa el rol; falta usar los permisos individuales de la base de datos.
