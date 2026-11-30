# Alerta Vecinal

Aplicación web para reportar y dar seguimiento a incidencias de servicios públicos urbanos (agua, electricidad, gas, aseo, alumbrado y vialidad) en el **estado Zulia, Venezuela**.

🔗 Demo: [https://alerta-vecinal-web.vercel.app/]

![Captura del mapa](docs/mapa.png)

## Funciones

- **Mapa público** con filtros por estado, buscador y leyenda. El modo invitado permite explorar sin registrarse.
- **Reportes con ubicación y fotos** (hasta 4, JPG/PNG/WEBP de hasta 5 MB), con búsqueda de direcciones y puntos de referencia. Solo se aceptan ubicaciones dentro de Zulia.
- **Moderación previa:** cada reporte nuevo queda «en revisión» y solo se publica cuando un operador o administrador lo aprueba. Si lo rechaza, el autor ve el motivo en Mis Seguimientos y recibe un aviso en el menú.
- **«También me afecta»:** los vecinos respaldan reportes de otros.
- **Mis Seguimientos:** avance de cada reporte, historial de estados y exportación a CSV.
- **Panel de gestión** (operadores y administradores): aprobar o rechazar, cambiar estados, ver detalle y eliminar.

## Tecnologías

Angular (componentes standalone y signals) · Tailwind CSS · Leaflet + OpenStreetMap · Supabase (PostgreSQL, Auth, Storage y RLS) · Photon y Overpass · Vercel

## Seguridad

- **Row Level Security** en todas las tablas: el público solo lee reportes aprobados, el autor ve los suyos y solo los operadores pueden moderar y cambiar estados.
- Triggers en la base de datos: límite de 10 reportes al día por usuario, máximo 4 fotos por reporte, moderación y fecha fijadas por el servidor.
- Reglas de validación en la base (largos de texto y coordenadas dentro de Zulia) y bucket de fotos restringido por tipo y tamaño.
- Texto de usuarios escapado en la interfaz; sin claves secretas en el código (solo la clave pública de Supabase).

## Ejecutar en local

1. Instala dependencias: `npm install`
2. Crea un proyecto en [Supabase](https://supabase.com) y ejecuta `supabase/schema.sql` en el SQL Editor.
3. Copia la URL y la *publishable key* del proyecto en `src/environment/environment.ts`.
4. Inicia: `ng serve` y abre `http://localhost:4200`.
5. Para tener un administrador: regístrate y ejecuta
   `update perfiles set rol = 'admin' where id = (select id from auth.users where email = 'tu@correo.com');`

## Créditos

Proyecto realizado por estudiante Alexandro Carbonell. Esta versión fue ampliada por **Alexandro** con moderación de reportes y avisos al usuario, mejoras de seguridad en la base de datos, identidad visual propia y pulido de la interfaz.
