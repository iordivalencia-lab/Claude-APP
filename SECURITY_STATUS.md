



\# APP RESTAURANTE — ESTADO DE SEGURIDAD



\*\*Documento:\*\* SECURITY\_STATUS.md  

\*\*Versión:\*\* 1.0  

\*\*Fecha de referencia:\*\* 24 de diciembre de 2026  

\*\*Proyecto:\*\* APP RESTAURANTE  

\*\*Backend:\*\* Supabase  

\*\*Estado general:\*\* Seguridad parcialmente reforzada; auditoría pendiente.



\---



\## 1. OBJETIVO



Este documento registra el estado de seguridad de APP RESTAURANTE.



Su propósito es conservar evidencia sobre:



\- Autenticación.

\- Autorización.

\- Roles y permisos.

\- Políticas RLS.

\- Funciones de base de datos.

\- Protección de información.

\- Credenciales.

\- Riesgos pendientes.

\- Pruebas realizadas.



La seguridad debe proteger la información de cada establecimiento y evitar accesos no autorizados entre negocios.



\## 2. PRINCIPIOS DE SEGURIDAD



1\. Aplicar el principio de mínimo privilegio.

2\. Separar la administración general de la administración de negocios.

3\. Aislar los datos de cada establecimiento.

4\. Validar permisos en el backend.

5\. Mantener RLS habilitado en las tablas correspondientes.

6\. No exponer credenciales privadas.

7\. Proteger información de clientes.

8\. Registrar operaciones importantes.

9\. Evitar que una cuenta de un negocio acceda a información de otro.

10\. Documentar y probar cada cambio de seguridad.



\## 3. PROTECCIÓN DE CREDENCIALES



\### Estado conocido



Las variables de conexión de Supabase se encuentran en:



`.env.local`



El archivo está excluido mediante la regla `\*.local` del `.gitignore`.



También están excluidos:



\- `node\_modules/`

\- `dist/`



\### Reglas obligatorias



\- Nunca subir `.env.local`.

\- Nunca compartir claves privadas.

\- Nunca insertar claves `service\_role` en el frontend.

\- Nunca incluir tokens de integraciones en el código público.

\- No mostrar valores de credenciales en registros, capturas o documentos.

\- No copiar credenciales en archivos Markdown.

\- Utilizar mecanismos seguros de almacenamiento para secretos del backend.



La clave pública de Supabase tampoco debe confundirse con una autorización de acceso: las políticas RLS siguen siendo obligatorias.



\## 4. IDENTIDAD Y ROLES



Se incorporó una estructura de identidad diferenciada.



\### Administración general



Tabla:



`platform\_members`



Rol identificado:



`super\_admin`



El administrador general tiene permisos de plataforma independientes de su pertenencia a un establecimiento.



\### Administración del negocio



Tabla:



`store\_members`



Roles existentes:



\- owner

\- admin

\- staff



El propietario tiene acceso completo al negocio.



El administrador y el personal reciben permisos según las asignaciones configuradas.



\## 5. SISTEMA DE PERMISOS



Tablas:



\- `permissions`

\- `role\_permissions`

\- `store\_member\_permissions`



Estado conocido:



\- 18 permisos registrados.

\- 17 permisos predeterminados para admin.

\- 10 permisos predeterminados para staff.

\- Excepciones individuales de autorización y denegación.



La evaluación de permisos considera:



1\. Administración general.

2\. Propiedad del establecimiento.

3\. Permisos predeterminados por rol.

4\. Excepciones individuales.



Las excepciones deben respetar el ámbito del establecimiento correspondiente.



\## 6. ROW LEVEL SECURITY (RLS)



Las 20 tablas identificadas tenían RLS habilitado en la última verificación.



Tablas:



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



\### Observaciones



La activación de RLS no demuestra por sí sola que todas las políticas sean correctas.



Se requiere comprobar:



\- SELECT.

\- INSERT.

\- UPDATE.

\- DELETE.

\- Acceso entre establecimientos.

\- Acceso de clientes a sus propios registros.

\- Acceso de personal según permisos.

\- Comportamiento de excepciones individuales.

\- Acceso de administración general.



\## 7. FUNCIONES Y RPC



Se aplicó la migración 006 para reforzar funciones y restringir ejecución pública de operaciones sensibles.



La migración 009 incorporó verificaciones de permisos en:



\- `cancel\_order\_with\_side\_effects`

\- `complete\_order\_and\_stamp`

\- `confirm\_order\_and\_queue\_pos`

\- `grant\_pos\_stamp\_and\_rollover`

\- `issue\_reward\_and\_rollover\_card`



Las funciones públicas necesarias para operaciones de clientes y seguimiento de pedidos deben conservarse únicamente con las validaciones y limitaciones correspondientes.



\### Funciones pendientes de auditoría específica



\- `create\_order\_from\_cart`

\- `get\_order\_by\_tracking\_token`

\- `is\_platform\_admin`

\- `is\_store\_member`

\- `is\_store\_owner\_or\_admin`

\- `resolve\_store\_actor\_role`



Se debe revisar su definición, exposición, permisos de ejecución y datos que pueden devolver.



No revocar indiscriminadamente funciones auxiliares que puedan ser necesarias para las políticas RLS.



\## 8. INFORMACIÓN SENSIBLE



\### Clientes



La tabla `customers` contiene información de clientes y debe limitar el acceso a los datos según identidad, relación con el establecimiento y permisos.



\### Pedidos



Las tablas `orders` y `order\_items` deben mantener aislamiento entre negocios y proteger los datos de los compradores.



\### Secretos de establecimientos



La tabla `store\_secrets` contiene información sensible de integraciones.



En verificaciones anteriores:



\- anon no tenía acceso.

\- authenticated no tenía acceso directo.



Su acceso debe permanecer limitado a los mecanismos seguros del backend.



\### Registros de auditoría



La tabla `audit\_logs` debe proteger la integridad y confidencialidad de los registros.



\## 9. MIGRACIONES DE SEGURIDAD APLICADAS



| Migración | Alcance |

|---|---|

| 005 | Identidad de plataforma y permisos |

| 006 | Refuerzo de funciones |

| 007 | Catálogo de permisos y privilegios |

| 008 | Políticas RLS por permisos |

| 009 | Permisos en funciones operativas |

| 010 | Clientes, equipo y canje de recompensas |



Todas fueron aplicadas remotamente.



Los archivos SQL locales correspondientes todavía deben recuperarse y organizarse.



No volver a aplicar migraciones existentes sin comprobar el historial remoto.



\## 10. PRUEBAS REALIZADAS



Se documentaron las siguientes verificaciones:



\- Existencia de 18 permisos.

\- Asignaciones predeterminadas para admin y staff.

\- Existencia de un superadministrador.

\- RLS habilitado en 20 tablas.

\- Funciones operativas protegidas.

\- Restricción de acceso directo a `store\_secrets`.

\- Restricciones de privilegios para `anon`.

\- Prueba de permisos del superadministrador.



Estas verificaciones son parciales y no sustituyen una auditoría integral.



\## 11. PRUEBAS PENDIENTES



\### 11.1 Pruebas por rol



\- \[ ] Propietario.

\- \[ ] Administrador.

\- \[ ] Staff.

\- \[ ] Superadministrador.

\- \[ ] Cliente autenticado.

\- \[ ] Usuario anónimo.



\### 11.2 Pruebas de aislamiento



\- \[ ] Un negocio no puede consultar pedidos de otro.

\- \[ ] Un negocio no puede consultar clientes de otro sin autorización.

\- \[ ] Un miembro no puede modificar permisos de otro establecimiento.

\- \[ ] Un usuario no puede modificar su propio rol para elevar privilegios.

\- \[ ] Un cliente no puede consultar pedidos ajenos.

\- \[ ] Los tokens de seguimiento no permiten obtener información excesiva.



\### 11.3 Pruebas de permisos



\- \[ ] Permiso concedido individualmente.

\- \[ ] Permiso denegado individualmente.

\- \[ ] Precedencia de excepciones.

\- \[ ] Permisos de equipo.

\- \[ ] Permisos de promociones.

\- \[ ] Permisos de pedidos.

\- \[ ] Permisos de clientes.

\- \[ ] Permisos de fidelización.

\- \[ ] Permisos de reportes.



\### 11.4 Pruebas técnicas



\- \[ ] Auditoría de funciones SECURITY DEFINER.

\- \[ ] Revisión de search\_path.

\- \[ ] Revisión de privilegios EXECUTE.

\- \[ ] Revisión de políticas permisivas duplicadas.

\- \[ ] Revisión de índices y claves foráneas.

\- \[ ] Pruebas de operaciones concurrentes.

\- \[ ] Pruebas de errores y estados inválidos.



\## 12. REGLAS PARA CODEX Y DESARROLLADORES



Antes de modificar seguridad:



1\. Inspeccionar la definición actual.

2\. Identificar dependencias.

3\. Revisar las políticas existentes.

4\. Determinar el impacto sobre todos los roles.

5\. Preparar una migración reversible cuando sea viable.

6\. No aplicar cambios remotos sin autorización.

7\. Probar casos permitidos y denegados.

8\. Documentar resultados.

9\. Actualizar este documento.

10\. Actualizar CHANGELOG.md.



No utilizar políticas generales de acceso para resolver errores de autorización.



No desactivar RLS para facilitar el desarrollo.



No introducir credenciales privilegiadas en el frontend.



\## 13. ESTADO GENERAL Y CRITERIOS DE CIERRE



<badge color="warning">Auditoría pendiente</badge>



La seguridad de APP RESTAURANTE ha recibido mejoras importantes, pero no debe considerarse completamente auditada.



La auditoría podrá considerarse cerrada cuando:



\- Las pruebas por rol sean satisfactorias.

\- El aislamiento entre negocios esté comprobado.

\- Las funciones públicas estén auditadas.

\- Las excepciones de permisos estén verificadas.

\- No existan accesos no autorizados conocidos.

\- Las credenciales estén protegidas.

\- Los resultados estén documentados.



\---



\*\*FIN DE SECURITY\_STATUS.md\*\*

