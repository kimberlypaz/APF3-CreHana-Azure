
import azure.functions as func
import logging
import json
import os
import subprocess
import tempfile

from pathlib import Path
from azure.storage.blob import BlobServiceClient, ContentSettings
from azure.identity import DefaultAzureCredential
import imageio_ffmpeg


app = func.FunctionApp()


@app.queue_trigger(
    arg_name="msg",
    queue_name="cola-transcodificacion",
    connection="AzureWebJobsStorage"
)
def transcodificar(msg: func.QueueMessage):

    logging.info("Mensaje recibido de Azure Queue Storage")

    try:
        # Leer mensaje de la cola
        datos = json.loads(msg.get_body().decode("utf-8"))
        nombre_video = datos["blob_name"]

        logging.info(f"Video solicitado: {nombre_video}")

        # Autenticación local o mediante identidad administrada
        connection = os.environ.get("AzureWebJobsStorage")

        if connection:
            servicio = BlobServiceClient.from_connection_string(
                connection
            )
        else:
            credential = DefaultAzureCredential(
                managed_identity_client_id=os.environ.get(
                    "AzureWebJobsStorage__clientId"
                )
            )

            servicio = BlobServiceClient(
                account_url=os.environ[
                    "AzureWebJobsStorage__blobServiceUri"
                ],
                credential=credential
            )

        # Obtener ejecutable FFmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()

        with tempfile.TemporaryDirectory() as temporal:

            carpeta = Path(temporal)

            # Crear nombres únicos según el video original
            prefijo = Path(nombre_video).stem
            nombre_local = Path(nombre_video).name

            original = carpeta / nombre_local
            video360 = carpeta / f"{prefijo}-360p.mp4"
            video720 = carpeta / f"{prefijo}-720p.mp4"
            miniatura = carpeta / f"{prefijo}-thumbnail.jpg"

            # Descargar video original desde Blob Storage
            blob = servicio.get_blob_client(
                container="videos-originales",
                blob=nombre_video
            )

            with open(original, "wb") as archivo:
                archivo.write(blob.download_blob().readall())

            logging.info("Video original descargado correctamente")

            # Generar versión 360p
            subprocess.run([
                ffmpeg, "-y",
                "-i", str(original),
                "-vf", "scale=-2:360",
                "-c:v", "libx264",
                "-preset", "ultrafast",
                "-crf", "23",
                "-c:a", "aac",
                str(video360)
            ], check=True)

            logging.info("Versión 360p generada")

            # Generar versión 720p
            subprocess.run([
                ffmpeg, "-y",
                "-i", str(original),
                "-vf", "scale=-2:720",
                "-c:v", "libx264",
                "-preset", "ultrafast",
                "-crf", "23",
                "-c:a", "aac",
                str(video720)
            ], check=True)

            logging.info("Versión 720p generada")

            # Generar miniatura
            subprocess.run([
                ffmpeg, "-y",
                "-ss", "00:00:05",
                "-i", str(original),
                "-frames:v", "1",
                "-update", "1",
                str(miniatura)
            ], check=True)

            logging.info("Miniatura generada")

            # Archivos que se subirán a Azure Blob Storage
            archivos = [
                (video360, "videos-procesados", "video/mp4"),
                (video720, "videos-procesados", "video/mp4"),
                (miniatura, "miniaturas", "image/jpeg")
            ]

            # Subir resultados a Blob Storage
            for archivo, contenedor, tipo in archivos:

                destino = servicio.get_blob_client(
                    container=contenedor,
                    blob=archivo.name
                )

                with open(archivo, "rb") as contenido:
                    destino.upload_blob(
                        contenido,
                        overwrite=True,
                        content_settings=ContentSettings(
                            content_type=tipo
                        )
                    )

                logging.info(
                    f"Archivo subido: {archivo.name} "
                    f"en el contenedor {contenedor}"
                )

            logging.info(
                f"PROCESAMIENTO COMPLETADO: {nombre_video}"
            )

    except Exception:
        logging.exception(
            "Error durante la transcodificación del video"
        )
        raise
