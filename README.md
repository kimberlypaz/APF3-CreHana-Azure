
# Crehana en la nube: procesamiento de video con Azure

## 1. Proyecto

Este repositorio contiene un prototipo académico de procesamiento automatizado de videos en la nube.

La implementación principal utiliza Microsoft Azure Blob Storage, Azure Queue Storage y Azure Functions para ejecutar el procesamiento multimedia mediante FFmpeg.

También incluye una implementación independiente en AWS, documentada en `aws/crehana-cloud/README.md`.

## 2. Arquitectura de la solución

El flujo de procesamiento es el siguiente:

1. El video original se almacena en el contenedor `videos-originales`.
2. Se agrega un mensaje JSON a la cola `cola-transcodificacion`.
3. Azure Functions recibe el mensaje mediante un disparador Queue Trigger.
4. La función descarga el video original desde Blob Storage.
5. FFmpeg genera dos versiones del video: 360p y 720p, además de una miniatura.
6. Los archivos resultantes se almacenan en los contenedores correspondientes de Azure Blob Storage.

### Formato del mensaje de cola

La cola `cola-transcodificacion` espera un mensaje JSON con la clave `blob_name`. Su valor debe coincidir con el nombre de un blob existente en `videos-originales`.

```json
{
  "blob_name": "clase.mp4"
}
```

### Archivos generados

Los nombres de salida se construyen utilizando el nombre del video original, sin su extensión.

Por ejemplo, para el archivo `clase.mp4`, se generan:

| Archivo | Contenedor |
|---|---|
| `clase-360p.mp4` | `videos-procesados` |
| `clase-720p.mp4` | `videos-procesados` |
| `clase-thumbnail.jpg` | `miniaturas` |

La carga de resultados utiliza `overwrite=True`, por lo que volver a procesar un video con el mismo nombre reemplaza sus archivos de salida anteriores.

## 3. Servicios y tecnologías utilizadas

- Microsoft Azure Functions.
- Azure Blob Storage.
- Azure Queue Storage.
- Azure Managed Identity.
- Application Insights.
- Python 3.12.
- FFmpeg mediante `imageio-ffmpeg`.

## 4. Estructura del proyecto

```text
APF3-CreHana-Azure/
├── aws/
│   └── crehana-cloud/       # Implementación independiente para AWS
├── function_app.py          # Azure Function con Queue Trigger
├── host.json                # Configuración del host y reintentos
├── requirements.txt         # Dependencias de Python
├── .gitignore
├── README.md
└── Informe_APF3_CreHana_Azure_FINAL_ENTREGA.docx
```

## 5. Dependencias

Las dependencias principales se encuentran en `requirements.txt`:

- azure-functions
- azure-storage-blob
- imageio-ffmpeg
- azure-identity

## 6. Configuración y ejecución

Para ejecutar la solución se requiere:

- Python 3.12.
- Azure Functions Core Tools.
- Una cuenta de Azure Storage.
- Las dependencias indicadas en `requirements.txt`.

Instalación de dependencias:

```bash
pip install -r requirements.txt
```

La función admite autenticación mediante cadena de conexión para el entorno local y mediante identidad administrada en Azure.

En el despliegue de Azure se utiliza una identidad administrada con los permisos necesarios sobre los recursos de almacenamiento.

Las credenciales y configuraciones locales deben mantenerse fuera del repositorio. El archivo `local.settings.json` no debe publicarse.

## 7. Manejo de errores y reintentos

La configuración de `host.json` establece los siguientes parámetros para Azure Queue Storage:

- `maxDequeueCount`: 5 intentos.
- `visibilityTimeout`: 30 segundos.

Cuando el procesamiento falla, la función registra el error y vuelve a lanzar la excepción para permitir que Azure Functions aplique su mecanismo de reintentos.

Los mensajes que superan el máximo de intentos se trasladan a la cola de mensajes fallidos:

`cola-transcodificacion-poison`

Esta cola permite identificar y revisar los mensajes cuyo procesamiento no pudo completarse.

## 8. Resultados obtenidos

En las pruebas funcionales realizadas se verificó:

- Recepción y consumo de mensajes de Azure Queue Storage.
- Descarga del video original desde Blob Storage.
- Procesamiento mediante FFmpeg.
- Generación de las versiones 360p y 720p.
- Generación de miniaturas.
- Almacenamiento de los archivos resultantes en sus respectivos contenedores.
- Ejecución exitosa de la función y registro de resultados.

También se configuraron herramientas de monitoreo mediante Application Insights y un dashboard de Azure para observar métricas de ejecución y recursos.

Se configuró una alerta para detectar solicitudes fallidas y notificar mediante un grupo de acciones.

## 9. Alcance y limitaciones

El proyecto corresponde a un prototipo académico de procesamiento multimedia en la nube.

No incluye una interfaz web para usuarios finales. Tampoco se han realizado pruebas formales de carga y concurrencia que permitan establecer límites de rendimiento bajo diferentes niveles de demanda.

## 10. Documentación

El informe técnico de la implementación en Azure se encuentra disponible en:

`Informe_APF3_CreHana_Azure_FINAL_ENTREGA.docx`

La implementación independiente en AWS y sus instrucciones se encuentran en:

`aws/crehana-cloud/README.md`
