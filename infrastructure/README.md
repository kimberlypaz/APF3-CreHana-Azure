
# Infraestructura Azure - Crehana en la nube

## Descripción

Esta carpeta contiene la definición de infraestructura mediante Azure Bicep para el proyecto académico APF3.

La plantilla referencia los recursos existentes de Azure y permite administrar los contenedores Blob y las colas utilizadas por la solución.

## Recursos existentes

- Azure Storage Account
- Azure Function App
- Azure Functions Flex Consumption
- Azure Managed Identity
- Application Insights

## Configuración de Azure Functions

- Runtime: Python 3.12
- Sistema operativo: Linux
- Plan: Flex Consumption (FC1)
- Memoria por instancia: 2048 MB
- Máximo de instancias: 3

## Almacenamiento

Contenedores:
- videos-originales
- videos-procesados
- miniaturas
- app-package-func-apf3-transcodificacion-1b37fe8
- azure-webjobs-hosts
- azure-webjobs-secrets

Colas:
- cola-transcodificacion
- cola-transcodificacion-poison

## Validación

Desde la raíz del repositorio:

```powershell
az bicep build --file ./infrastructure/main.bicep
```

## Despliegue

Antes de realizar un despliegue, revisar el resultado de What-If:

```powershell
az deployment group what-if `
  --resource-group rg-apf3-students `
  --template-file ./infrastructure/main.bicep `
  --parameters @./infrastructure/parameters.json
```

No ejecutar un despliegue sobre producción sin revisar previamente los cambios propuestos.

## Seguridad

- No almacenar contraseñas ni cadenas de conexión en el repositorio.
- Utilizar identidad administrada para el acceso a Storage.
- Mantener las configuraciones sensibles en Azure App Settings.
