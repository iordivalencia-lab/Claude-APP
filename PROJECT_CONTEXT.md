



\# APP RESTAURANTE — CONTEXTO MAESTRO DEL PROYECTO



\*\*Documento:\*\* PROJECT\_CONTEXT.md  

\*\*Proyecto:\*\* APP RESTAURANTE  

\*\*Organización:\*\* PanoramaCafe  

\*\*Versión del documento:\*\* 1.0  

\*\*Fecha de referencia:\*\* 24 de diciembre de 2026  

\*\*Estado:\*\* Documento maestro de contexto y continuidad.



\---



\## 1. IDENTIDAD DEL PROYECTO



APP RESTAURANTE es una plataforma digital multisectorial orientada al descubrimiento, comercialización de productos y servicios, y gestión de negocios.



La experiencia pública tendrá como punto de entrada principal el sector gastronómico, sin limitar la plataforma exclusivamente a restaurantes.



El proyecto busca desarrollar un ecosistema digital que permita:



\- A los consumidores descubrir establecimientos, productos y servicios.

\- A los negocios incorporarse a la plataforma y administrar sus operaciones.

\- A la administración central controlar establecimientos, usuarios, permisos, territorios y funcionamiento general.

\- Incorporar progresivamente nuevos sectores comerciales mediante módulos reutilizables.



La gastronomía será el primer sector de implementación y validación.



\## 2. VISIÓN GENERAL DEL PRODUCTO



La plataforma contempla cinco grandes áreas de experiencia pública:



1\. Gastronomía y alimentos.

2\. Hoteles y hospitalidad.

3\. Tiendas y comercio.

4\. Servicios profesionales, técnicos, salud y belleza.

5\. Entretenimiento y actividades.



Estas áreas no deben convertirse en aplicaciones independientes ni generar arquitecturas duplicadas.



El sistema debe permitir incorporar nuevos giros y categorías mediante configuraciones y módulos reutilizables.



\## 3. EXPERIENCIA PÚBLICA Y MARKETPLACE



\### 3.1 Página principal



La página de inicio debe funcionar como punto de entrada al ecosistema.



La gastronomía tendrá prioridad visual y comercial, pero deben existir accesos a los demás sectores.



\### 3.2 Marketplace gastronómico



La ruta conceptual principal es:



`/comida`



Debe funcionar como un marketplace gastronómico unificado, con una experiencia similar a las plataformas de entrega de alimentos.



El usuario podrá buscar por:



\- Nombre del establecimiento.

\- Platillo.

\- Producto.

\- Categoría.

\- Tipo de comida.



Filtros previstos:



\- Categoría.

\- Establecimientos abiertos o cerrados.

\- Modalidad de servicio.

\- Precio.

\- Tiempo estimado.

\- Promociones.

\- Calificaciones.

\- Distancia.



Las categorías deben facilitar el descubrimiento, no imponer una clasificación rígida de los negocios.



Un establecimiento puede pertenecer a múltiples categorías y un producto también puede clasificarse en diferentes categorías.



Se deben distinguir conceptualmente:



\- Giro del negocio.

\- Categorías del establecimiento.

\- Categorías de productos.

\- Productos comercializados.



\## 4. MODELO MULTISECTORIAL



La estructura conceptual de los negocios será:



\*\*Familia de negocio → Giro → Tipos de servicio y categorías → Módulos y capacidades.\*\*



El sistema debe permitir reutilizar componentes y funcionalidades entre diferentes giros.



No se deben desarrollar aplicaciones independientes para cada tipo de establecimiento cuando una misma funcionalidad pueda resolverse mediante módulos compartidos.



La arquitectura debe favorecer:



\- Modularidad.

\- Reutilización.

\- Configuración por giro.

\- Control de permisos.

\- Escalabilidad.

\- Trazabilidad.

\- Validación de operaciones.



\## 5. INCORPORACIÓN DE NEGOCIOS



La incorporación inicial de establecimientos se realizará mediante revisión y aprobación administrativa.



Se contemplan dos mecanismos:



1\. El usuario registra directamente un negocio y se identifica como propietario.

2\. El propietario realiza una solicitud de incorporación que posteriormente revisa la administración.



Estados conceptuales:



\- Pendiente de revisión.

\- Aprobado.

\- Rechazado.

\- Suspendido.



El territorio inicial será San Agustín Loxicha, Oaxaca.



La cobertura territorial debe ser configurable para permitir la expansión a otras localidades.



Debe distinguirse entre:



\- Ubicación física del establecimiento.

\- Territorio donde opera la plataforma.

\- Cobertura geográfica de los servicios del negocio.



\## 6. ARQUITECTURA GENERAL



\### 6.1 Enfoque arquitectónico



Se establece como dirección arquitectónica inicial un \*\*monolito modular\*\*.



No se comenzará con microservicios.



La plataforma tendrá tres aplicaciones lógicas dentro del mismo proyecto:



1\. Marketplace público.

2\. Panel de administración de negocios.

3\. Panel de administración general de la plataforma.



Los tres entornos compartirán servicios, modelos y componentes comunes cuando corresponda.



\### 6.2 Núcleo compartido



El núcleo conceptual contempla:



\- Usuarios.

\- Autenticación.

\- Roles y permisos.

\- Negocios y establecimientos.

\- Sucursales.

\- Territorios.

\- Planes y módulos.

\- Clientes.

\- Ventas y pagos.



Los módulos especializados se incorporarán progresivamente.



\### 6.3 Rutas conceptuales previstas



\- `/`

\- `/comida`

\- `/hoteles`

\- `/tiendas`

\- `/servicios`

\- `/panel/:slug`

\- `/administracion`



Estas rutas representan la dirección funcional prevista. No deben interpretarse como rutas ya implementadas.



\## 7. TECNOLOGÍAS DEL PROYECTO



Estado tecnológico conocido al 24 de diciembre de 2026:



| Tecnología | Estado |

|---|---|

| React | Implementado |

| Vite | Implementado |

| TypeScript | Implementado |

| React Router | Implementado |

| Supabase JS | Implementado |

| Supabase | Backend activo |

| Git | Instalado y configurado |

| GitHub | Repositorio privado conectado |

| PWA | Pendiente de implementación y validación |

| Capacitor | Pendiente de implementación y validación |



Versiones observadas:



\- Vite: 8.4.6.

\- React: 19.3.1.

\- Supabase JS: `^2.121.0`.

\- Node.js: 26.15.1.

\- npm: 11.21.3.



Las versiones reales deben verificarse en los archivos del proyecto antes de realizar actualizaciones.



La dirección tecnológica es conservar React + Vite y evaluar una estrategia Web + PWA + Capacitor.



No se ha aprobado una migración a React Native.



\## 8. BACKEND Y SUPABASE



Proyecto Supabase:



\- Nombre: App Restaurante.

\- Región: us-east-1.

\- Estado conocido: ACTIVE\_HEALTHY.

\- Identificador del proyecto: `owgtuchohcwtmtyzywxx`.



Las credenciales se encuentran en `.env.local`.



\*\*Regla de seguridad:\*\* nunca copiar, publicar, mostrar ni subir las credenciales privadas del proyecto.



El repositorio Git excluye `.env.local`, `node\_modules` y `dist`.



\### 8.1 Modelo de datos existente



Tablas identificadas:



\- audit\_logs

\- categories

\- customer\_phone\_guards

\- customers

\- loyalty\_ledger

\- order\_items

\- orders

\- product\_variants

\- products

\- promotion\_redemptions

\- promotion\_rewards

\- promotions

\- punch\_cards

\- store\_members

\- store\_secrets

\- stores

\- platform\_members

\- permissions

\- role\_permissions

\- store\_member\_permissions



No crear tablas duplicadas ni modificar estructuras existentes sin revisar primero el modelo actual.



\### 8.2 Identidad y permisos



Se incorporó un sistema de permisos que distingue entre:



\- Administrador general de la plataforma.

\- Propietario del negocio.

\- Administrador del negocio.

\- Personal del negocio.



Se contemplan permisos generales por rol y excepciones individuales de autorización o denegación.



La autorización debe evaluarse tanto en la interfaz como en el backend. La seguridad real no debe depender exclusivamente de ocultar botones o secciones.



\### 8.3 Migraciones de seguridad



Se aplicaron remotamente las migraciones 005 a 010.



Estas incorporaron y reforzaron:



\- Identidad de administración general.

\- Catálogo de permisos.

\- Asignación de permisos por rol.

\- Excepciones individuales.

\- Políticas RLS.

\- Protección de funciones operativas.

\- Control de acceso al equipo y a información de clientes.



La aplicación de estas migraciones no significa que la auditoría de seguridad esté terminada.



Quedan pendientes pruebas reales con cuentas de propietario, administrador y personal, así como pruebas negativas de permisos y revisión de posibles filtraciones de información.



\*\*Importante:\*\* las migraciones remotas todavía deben incorporarse y organizarse en el repositorio local. No asumir que existen archivos SQL locales correspondientes.



\## 9. PILOTO INICIAL: PANORAMA CAFÉ



El primer establecimiento de referencia es Panorama Café, ubicado en San Agustín Loxicha, Oaxaca.



El proyecto debe utilizar este establecimiento como piloto para validar:



\- Administración del negocio.

\- Menú digital.

\- Productos y categorías.

\- Pedidos.

\- Operación y cocina.

\- Promociones.

\- Clientes.

\- Ventas y reportes.

\- Configuración del establecimiento.



El sistema existente contiene funcionalidades y estructuras relacionadas con pedidos, productos, promociones, fidelización e integración POS.



Debe conservarse y revisarse el funcionamiento actual antes de sustituir o reconstruir componentes.



\## 10. MODELO DE NEGOCIO



Se contempla un esquema híbrido de monetización:



\- Suscripciones.

\- Comisiones por operación.

\- Condiciones diferenciadas según giro y características del servicio.



Los precios, planes definitivos y reglas de comisión todavía no están aprobados.



No implementar sistemas de pagos, facturación o liquidaciones sin contar primero con definiciones funcionales y comerciales suficientes.



\## 11. PRINCIPIOS OBLIGATORIOS DE DESARROLLO



Todo trabajo técnico deberá respetar estos principios:



1\. No modificar funcionalidades existentes sin comprender su funcionamiento.

2\. No eliminar código por considerarlo innecesario sin comprobar sus dependencias.

3\. No duplicar modelos de datos ni funcionalidades.

4\. No introducir nuevas dependencias sin justificar su necesidad.

5\. No modificar Supabase directamente sin revisar el impacto y contar con autorización.

6\. No exponer credenciales ni información sensible.

7\. No debilitar las políticas RLS.

8\. Mantener compatibilidad con la arquitectura modular.

9\. Validar los cambios mediante pruebas y compilación.

10\. Documentar las decisiones y modificaciones.

11\. Diferenciar claramente lo implementado, lo pendiente y lo propuesto.

12\. Priorizar estabilidad y seguridad sobre velocidad de implementación.



\## 12. PROTOCOLO DE CONTINUIDAD PARA CHATGPT Y CODEX



Antes de realizar cualquier modificación significativa:



1\. Leer `PROJECT\_CONTEXT.md`.

2\. Leer `CURRENT\_STATUS.md`.

3\. Leer `NEXT\_TASK.md`.

4\. Revisar `CHANGELOG.md` y `SECURITY\_STATUS.md` cuando corresponda.

5\. Inspeccionar el repositorio real.

6\. Verificar que la documentación coincida con el código existente.



Durante el trabajo:



\- Realizar cambios controlados.

\- Evitar modificaciones no solicitadas.

\- Ejecutar pruebas pertinentes.

\- Registrar errores y decisiones.

\- Mantener identificadas las tareas incompletas.



Antes de terminar una sesión o alcanzar límites de uso:



1\. Actualizar el estado real del proyecto.

2\. Registrar los archivos modificados.

3\. Registrar las pruebas ejecutadas y sus resultados.

4\. Documentar los problemas pendientes.

5\. Actualizar `NEXT\_TASK.md` con instrucciones concretas para continuar.

6\. Guardar los cambios mediante Git cuando corresponda.



Una nueva sesión debe poder continuar el trabajo leyendo estos documentos, sin depender del historial de conversaciones anterior.



\## 13. DISTINCIÓN ENTRE DECISIONES Y PROPUESTAS



Este documento registra la dirección general aprobada del proyecto y el estado conocido de sus componentes.



No convierte automáticamente todas las funcionalidades previstas en funcionalidades implementadas.



Cuando exista incertidumbre, se deberá:



\- Inspeccionar el código.

\- Consultar el esquema real de Supabase.

\- Verificar el comportamiento existente.

\- Identificar las decisiones pendientes.

\- Solicitar aprobación cuando una modificación implique un cambio importante de arquitectura, seguridad o alcance.



\*\*Regla fundamental:\*\* el estado real del repositorio y de Supabase prevalece sobre cualquier descripción documental que haya quedado desactualizada.



\---



\*\*FIN DEL DOCUMENTO PROJECT\_CONTEXT.md\*\*





