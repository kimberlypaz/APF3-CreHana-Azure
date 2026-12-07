import os
import uuid
import boto3
from pathlib import Path
from fastapi import FastAPI, File, HTTPException, UploadFile
from app.db import connect, init_db, row_to_dict

app = FastAPI(title="Crehana Media API", version="1.0.0", description="Carga y seguimiento de procesamiento de clases en video")
UPLOAD_DIR = Path(os.getenv("UPLOAD_DIR", "./data/uploads"))
MAX_BYTES = int(os.getenv("MAX_UPLOAD_MB", "100")) * 1024 * 1024
ALLOWED = {".mp4", ".mov", ".mkv", ".webm"}
S3_BUCKET = os.getenv("S3_BUCKET", "")
AWS_REGION = os.getenv("AWS_REGION", "us-east-2")
S3_ENDPOINT = os.getenv("S3_ENDPOINT", "")

def s3_client():
    options = {"region_name": AWS_REGION}
    if S3_ENDPOINT: options["endpoint_url"] = S3_ENDPOINT
    return boto3.client("s3", **options)

@app.on_event("startup")
def startup():
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    init_db()

@app.get("/health")
def health():
    try:
        with connect() as conn: conn.execute("SELECT 1")
        return {"status": "ok", "database": "connected"}
    except Exception as exc:
        raise HTTPException(503, detail=f"database unavailable: {type(exc).__name__}")

@app.post("/videos", status_code=202)
async def upload_video(file: UploadFile = File(...)):
    suffix = Path(file.filename or "").suffix.lower()
    if suffix not in ALLOWED: raise HTTPException(415, "Formato no permitido; use mp4, mov, mkv o webm")
    video_id = str(uuid.uuid4())
    path = UPLOAD_DIR / f"{video_id}{suffix}"
    size = 0
    try:
        with path.open("wb") as target:
            while chunk := await file.read(1024 * 1024):
                size += len(chunk)
                if size > MAX_BYTES: raise HTTPException(413, "El archivo supera el límite configurado")
                target.write(chunk)
        with connect() as conn:
            conn.execute("INSERT INTO videos(id, filename, path, status) VALUES (%s,%s,%s,'queued')", (video_id, file.filename, str(path)))
        if S3_BUCKET:
            s3_client().upload_file(str(path), S3_BUCKET, f"originales/{video_id}{suffix}")
    except Exception:
        path.unlink(missing_ok=True)
        raise
    return {"id": video_id, "filename": file.filename, "status": "queued", "bytes": size}

@app.get("/videos")
def list_videos():
    with connect() as conn: rows = conn.execute("SELECT id,filename,status,output_path,error,created_at,updated_at FROM videos ORDER BY created_at DESC LIMIT 100").fetchall()
    return [row_to_dict(row) for row in rows]

@app.get("/videos/{video_id}")
def get_video(video_id: str):
    with connect() as conn: row = conn.execute("SELECT id,filename,status,output_path,error,created_at,updated_at FROM videos WHERE id=%s", (video_id,)).fetchone()
    if not row: raise HTTPException(404, "Video no encontrado")
    return row_to_dict(row)

@app.get("/metrics")
def metrics():
    with connect() as conn: rows = conn.execute("SELECT status,count(*) FROM videos GROUP BY status").fetchall()
    return {"videos_by_status": {status: count for status, count in rows}}
