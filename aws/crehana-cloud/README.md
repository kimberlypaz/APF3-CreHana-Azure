# Crehana Cloud · Procesamiento de clases en video

Sistema académico para cargar videos, registrar trabajos en PostgreSQL, procesarlos con FFmpeg y guardar los originales y derivados en Amazon S3.

## Estado desplegado

- API FastAPI: alta, listado y consulta de trabajos, health check y métricas básicas.
- Worker independiente: toma trabajos pendientes y transcodifica a 720p con FFmpeg.
- Docker: API, worker y PostgreSQL en contenedores comunicados por red privada; volumen de PostgreSQL persistente en EBS.
- AWS en `us-east-2`: VPC propia, dos subredes públicas, dos privadas en distintas AZ, rutas IGW/NAT, S3 Gateway Endpoint, EC2 privada sin IP pública, ALB público y bucket S3 bloqueado al acceso público, cifrado y con versionado.
- Evidencias: carpeta `evidence/` con inventario, rutas, grupos de seguridad, prueba de salud, persistencia, bloqueo público y cifrado.

## Demo

- URL: http://crehana-media-demo-211552469.us-east-2.elb.amazonaws.com
- API interactiva: añade `/docs` a la URL.
- `GET /health`
- `POST /videos` — multipart `file`, formatos mp4/mov/mkv/webm.
- `GET /videos` — trabajos recientes.
- `GET /videos/{id}` — estado del trabajo.
- `GET /metrics` — trabajos por estado.

Trabajo de demostración procesado: `0adedd3a-9fe1-4f39-916d-41b3f6b69751`. Se verificó que el original y el MP4 convertido llegaron a S3 y que el registro sobrevivió al reinicio de EC2.

## Ejecutar en local

Requiere Docker Desktop.

```powershell
Copy-Item .env.example .env
docker compose up --build -d
Invoke-RestMethod http://localhost:8080/health
```

Detener sin borrar la base local: `docker compose down`. Borrar también sus volúmenes: `docker compose down -v`.

## Infraestructura como código

La definición está en `infra/terraform/`. El estado local de Terraform contiene una contraseña demo; no publiques `terraform.tfstate`, `terraform.tfvars` ni `.env`. El perfil CLI utilizado fue `crehana-proyecto`; la región es `us-east-2`.

## Costos y limpieza

NAT Gateway y ALB facturan por hora; también pueden facturar EC2, EBS, direcciones IPv4, solicitudes/almacenamiento S3 y transferencia. El crédito del proyecto es limitado. Al terminar de presentar, ejecuta:

```powershell
cd infra/terraform
terraform destroy
```

El bucket tiene eliminación forzada: destruirlo también borra el artefacto e imágenes de demo almacenados. Conserva primero cualquier evidencia que quieras guardar.
