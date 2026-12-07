import os
import subprocess
import time
import boto3
from pathlib import Path
from app.db import connect, init_db

UPLOAD_DIR = Path(os.getenv("UPLOAD_DIR", "./data/uploads"))
POLL_SECONDS = int(os.getenv("POLL_SECONDS", "3"))
S3_BUCKET = os.getenv("S3_BUCKET", "")
AWS_REGION = os.getenv("AWS_REGION", "us-east-2")

def process_one():
    with connect() as conn:
        row = conn.execute("""UPDATE videos SET status='processing',updated_at=now()
            WHERE id=(SELECT id FROM videos WHERE status='queued' ORDER BY created_at FOR UPDATE SKIP LOCKED LIMIT 1)
            RETURNING id,filename,path""").fetchone()
    if not row: return False
    video_id, filename, source = row
    output = str(UPLOAD_DIR / f"{video_id}-720p.mp4")
    try:
        proc = subprocess.run(["ffmpeg", "-y", "-i", source, "-vf", "scale=-2:720", "-c:v", "libx264", "-preset", "veryfast", "-crf", "26", "-c:a", "aac", "-b:a", "128k", output], capture_output=True, text=True, timeout=600)
        if proc.returncode: raise RuntimeError(proc.stderr[-1200:])
        if S3_BUCKET:
            boto3.client("s3", region_name=AWS_REGION).upload_file(output, S3_BUCKET, f"procesados/{video_id}-720p.mp4")
            output = f"s3://{S3_BUCKET}/procesados/{video_id}-720p.mp4"
        status, error, final_path = "processed", None, output
    except FileNotFoundError:
        status, error, final_path = "failed", "FFmpeg no está instalado; instálalo para habilitar la transcodificación.", None
    except Exception as exc:
        status, error, final_path = "failed", str(exc)[-1200:], None
    with connect() as conn:
        conn.execute("UPDATE videos SET status=%s,output_path=%s,error=%s,updated_at=now() WHERE id=%s", (status, final_path, error, video_id))
    print(f"{video_id}: {status} ({filename})", flush=True)
    return True

def main():
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True); init_db()
    while True:
        try:
            if not process_one(): time.sleep(POLL_SECONDS)
        except Exception as exc:
            print(f"worker retry: {exc}", flush=True); time.sleep(POLL_SECONDS)

if __name__ == "__main__": main()
