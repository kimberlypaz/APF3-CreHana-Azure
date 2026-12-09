
targetScope = 'resourceGroup'

// ============================================================
// APF3 - CREHANA EN LA NUBE
// Infraestructura Azure existente
// Región: North Central US
// ============================================================

// --------------------
// Parámetros
// --------------------

@description('Nombre de la cuenta de almacenamiento')
param storageAccountName string = 'apf3storage2026'

@description('Nombre de la Function App')
param functionAppName string = 'func-apf3-transcodificacion'

@description('Nombre del plan Flex Consumption')
param planName string = 'ASP-rgapf3students-91bd'

@description('Nombre de la identidad administrada')
param identityName string = 'func-apf3-transcodificacion-uami'

@description('Nombre del componente Application Insights')
param appInsightsName string = 'func-apf3-transcodificacion'




// --------------------
// Recursos existentes
// --------------------

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageAccountName
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}

resource queueService 'Microsoft.Storage/storageAccounts/queueServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: identityName
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: appInsightsName
}

resource flexPlan 'Microsoft.Web/serverfarms@2024-04-01' existing = {
  name: planName
}

resource functionApp 'Microsoft.Web/sites@2024-04-01' existing = {
  name: functionAppName
}

// --------------------
// Contenedores Blob
// --------------------

var blobContainers = [
  'videos-originales'
  'videos-procesados'
  'miniaturas'
  'app-package-func-apf3-transcodificacion-1b37fe8'
  'azure-webjobs-hosts'
  'azure-webjobs-secrets'
]

resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [
  for containerName in blobContainers: {
    parent: blobService
    name: containerName
   properties: {
  publicAccess: 'None'
  defaultEncryptionScope: '$account-encryption-key'
  denyEncryptionScopeOverride: false
}
  }
]

// --------------------
// Colas de Storage
// --------------------

var storageQueues = [
  'cola-transcodificacion'
  'cola-transcodificacion-poison'
]

resource queues 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01' = [
  for queueName in storageQueues: {
    parent: queueService
    name: queueName
  }
]

// --------------------
// Salidas de validación
// --------------------

output storageAccountId string = storage.id

output functionAppId string = functionApp.id

output flexPlanId string = flexPlan.id

output managedIdentityId string = identity.id

output managedIdentityPrincipalId string = identity.properties.principalId

output managedIdentityClientId string = identity.properties.clientId

output applicationInsightsId string = appInsights.id

output blobContainerNames array = blobContainers

output queueNames array = storageQueues
