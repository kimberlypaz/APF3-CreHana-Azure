### 1.Proyecto

Este repositorio contiene prototipos académicos de procesamiento automatizado de videos en la nube. La implementación con Microsoft Azure está en la raíz y utiliza Azure Blob Storage, Azure Queue Storage y Azure Functions para ejecutar el procesamiento mediante FFmpeg. También se incluye una implementación independiente en AWS, documentada en [aws/crehana-cloud](aws/crehana-cloud/README.md).

### 2. Arquitectura de la solución

El flujo de procesamiento es el siguiente:

1. El video original se almacena en el contenedor `videos-originales`.
2. Se agrega un mensaje a la cola `cola-transcodificacion`.
3. Azure Functions recibe el mensaje mediante un disparador Queue Trigger.
4. La función descarga el video original y ejecuta FFmpeg.
5. Se generan dos versiones del video (360p y 720p) y una miniatura.
6. Los archivos resultantes se almacenan en Blob Storage.

### Formato del mensaje de cola

La cola `cola-transcodificacion` espera un mensaje JSON con la clave `blob_name`. Su valor debe coincidir con el nombre de un blob en `videos-originales`:

```json
{"blob_name": "clase.mp4"}
```

Al terminar, la función guarda `video-360p.mp4` y `video-720p.mp4` en `videos-procesados`, y `video-thumbnail.jpg` en `miniaturas`. Esos nombres son fijos y se suben con reemplazo habilitado.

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
├── aws/crehana-cloud/       # Implementación FastAPI, worker y Terraform para AWS
├── function_app.py          # Azure Function con Queue Trigger
├── host.json
├── requirements.txt
├── .gitignore
├── README.md
└── Informe_APF3_CreHana_Azure_FINAL_ENTREGA.docx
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

El informe técnico de la implementación Azure está disponible en [formato Word](Informe_APF3_CreHana_Azure_FINAL_ENTREGA.docx). La arquitectura y las instrucciones de la implementación AWS están en [aws/crehana-cloud/README.md](aws/crehana-cloud/README.md).
