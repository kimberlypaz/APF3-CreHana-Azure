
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
        datos = json.loads(msg.get_body().decode("utf-8"))
        nombre_video = datos["blob_name"]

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

        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()

        with tempfile.TemporaryDirectory() as temporal:
            carpeta = Path(temporal)

            original = carpeta / nombre_video
            video360 = carpeta / "video-360p.mp4"
            video720 = carpeta / "video-720p.mp4"
            miniatura = carpeta / "video-thumbnail.jpg"

            # Descargar video original
            blob = servicio.get_blob_client(
                container="videos-originales",
                blob=nombre_video
            )

            with open(original, "wb") as archivo:
                archivo.write(blob.download_blob().readall())

            logging.info("Video original descargado")

            # Generar 360p
            subprocess.run([
                ffmpeg, "-y", "-i", str(original),
                "-vf", "scale=-2:360",
                "-c:v", "libx264", "-preset", "ultrafast",
                "-crf", "23", "-c:a", "aac", str(video360)
            ], check=True)

            # Generar 720p
            subprocess.run([
                ffmpeg, "-y", "-i", str(original),
                "-vf", "scale=-2:720",
                "-c:v", "libx264", "-preset", "ultrafast",
                "-crf", "23", "-c:a", "aac", str(video720)
            ], check=True)

            # Generar miniatura
            subprocess.run([
                ffmpeg, "-y", "-ss", "00:00:05",
                "-i", str(original),
                "-frames:v", "1", "-update", "1",
                str(miniatura)
            ], check=True)

            # Subir resultados a Blob Storage
            archivos = [
                (video360, "videos-procesados", "video/mp4"),
                (video720, "videos-procesados", "video/mp4"),
                (miniatura, "miniaturas", "image/jpeg")
            ]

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

            logging.info("PROCESAMIENTO COMPLETADO CORRECTAMENTE")

    except Exception:
        logging.exception("Error durante la transcodificación")
        raise
