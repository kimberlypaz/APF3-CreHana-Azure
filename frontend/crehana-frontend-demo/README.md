# Crehana Cloud – Frontend de demostración

Frontend estático para el flujo existente de Azure:
1. Sube un MP4 a `videos-originales` mediante una URL SAS de Blob Storage.
2. Envía `{ "blob_name": "nombre.mp4" }` a `cola-transcodificacion` mediante una URL SAS de Queue Storage.
3. Azure Functions procesa el video; la verificación de resultados se hace en Storage y Application Insights.

## Uso rápido
- Abre `index.html` en un navegador moderno.
- Abre Configuración de conexión Azure.
- Pega la URL SAS del contenedor `videos-originales` con permiso de escritura y la URL SAS de la cola `cola-transcodificacion` con permiso de añadir mensajes.
- Selecciona un MP4 y pulsa “Subir y solicitar procesamiento”.

## Importante: CORS y seguridad
Para que el navegador pueda llamar a Azure Storage, configura CORS en Blob service y Queue service para el origen desde el que alojes esta página. Permite métodos `PUT, POST, OPTIONS`, encabezados `x-ms-blob-type, x-ms-version, content-type` y encabezados expuestos `ETag, x-ms-request-id`. Ajusta el origen al dominio real; no uses `*` en producción.

Las URLs SAS son credenciales temporales. No las guardes en el código, no las publiques en GitHub y revócalas/expíralas después de la demostración. No incluyas claves de cuenta.

Esta interfaz no muestra estados ficticios: confirma el envío y te indica verificar el procesamiento real en Azure Functions, Blob Storage y Application Insights.

## Nota de CORS
En la cuenta de almacenamiento, configura CORS para Blob service y Queue service:
- Allowed origins: `http://localhost:8000` (si sirves la carpeta con un servidor local).
- Allowed methods: `PUT, POST, OPTIONS`.
- Allowed headers: `*`.
- Exposed headers: `ETag, x-ms-request-id`.
- Max age: `3600` segundos.

Abre la página desde `http://localhost:8000` y no directamente como `file://`.
