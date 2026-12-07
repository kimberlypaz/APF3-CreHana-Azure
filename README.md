# APF3 – Crehana en la nube

## Procesamiento de video con Azure Blob Storage y Azure Functions

### 1. Descripción del proyecto

Este proyecto implementa un prototipo de procesamiento automatizado de videos utilizando servicios cloud de Microsoft Azure. La solución emplea Azure Blob Storage para almacenar archivos multimedia, Azure Queue Storage para gestionar trabajos pendientes y Azure Functions para ejecutar el procesamiento mediante FFmpeg.

### 2. Arquitectura de la solución

El flujo de procesamiento es el siguiente:

1. El video original se almacena en el contenedor `videos-originales`.
2. Se agrega un mensaje a la cola `cola-transcodificacion`.
3. Azure Functions recibe el mensaje mediante un disparador Queue Trigger.
4. La función descarga el video original y ejecuta FFmpeg.
5. Se generan dos versiones del video (360p y 720p) y una miniatura.
6. Los archivos resultantes se almacenan en Blob Storage.

### 3. Servicios y tecnologías utilizadas

- Microsoft Azure Functions
- Azure Blob Storage
- Azure Queue Storage
- Azure Managed Identity
- Python 3.12
- FFmpeg mediante imageio-ffmpeg

### 4. Estructura del proyecto

```text
APF3-CreHana-Azure/
├── function_app.py
├── host.json
├── requirements.txt
├── .gitignore
├── README.md
└── Informe_APF3_CreHana_Azure_COMPLETADO.docx
```

### 5. Dependencias

Las dependencias principales se encuentran en `requirements.txt`:

- azure-functions
- azure-storage-blob
- imageio-ffmpeg
- azure-identity

### 6. Configuración y ejecución

Para ejecutar la solución se requiere Python 3.12, Azure Functions Core Tools, las dependencias del proyecto y una cuenta de Azure Storage configurada.

Las credenciales y configuraciones locales deben mantenerse fuera del repositorio. Para la ejecución en Azure se utiliza una identidad administrada con los permisos correspondientes sobre los recursos de almacenamiento.

### 7. Resultados obtenidos

En las pruebas funcionales documentadas se verificó:

- Consumo del mensaje de la cola.
- Procesamiento del video original.
- Generación de las versiones 360p y 720p.
- Generación de una miniatura.
- Almacenamiento de los archivos resultantes en Blob Storage.

### 8. Alcance

El proyecto corresponde a un prototipo académico de procesamiento multimedia en la nube. No incluye una interfaz web para usuarios finales ni pruebas de carga o concurrencia.

### 9. Documentación

El informe técnico del proyecto se encuentra disponible en el repositorio en formato Word.
