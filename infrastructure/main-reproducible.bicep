
targetScope = 'resourceGroup'

// ============================================================
// APF3 - CREHANA EN LA NUBE
// Infraestructura reproducible en Azure
// Flex Consumption + Python 3.12
// ============================================================

// --------------------
// 1. PARAMETROS
// --------------------

@description('Region de Azure')
param location string = 'northcentralus'

@description('Prefijo para identificar los recursos')
@minLength(3)
@maxLength(8)
param prefix string = 'apf3lab'

@description('Runtime de Azure Functions')
@allowed([
  'python'
])
param functionRuntime string = 'python'

@description('Version de Python')
param functionRuntimeVersion string = '3.12'

@description('Memoria por instancia en MB')
@allowed([
  2048
  4096
])
param instanceMemoryMB int = 2048

@description('Maximo de instancias Flex Consumption')
param maximumInstanceCount int = 3

// --------------------
// 2. IDENTIFICADORES
// --------------------

var suffix = uniqueString(subscription().id, resourceGroup().id, prefix)

var storageName = take(toLower('${prefix}${suffix}'), 24)
var functionName = take(toLower('func-${prefix}-${suffix}'), 60)
var identityName = take(toLower('uai-${prefix}-${suffix}'), 60)
var planName = take(toLower('plan-${prefix}-${suffix}'), 40)
var appInsightsName = take(toLower('appi-${prefix}-${suffix}'), 60)
var workspaceName = take(toLower('log-${prefix}-${suffix}'), 60)

var deploymentContainerName = 'app-package'

var blobContainerNames = [
  'videos-originales'
  'videos-procesados'
  'miniaturas'
  'azure-webjobs-hosts'
  'azure-webjobs-secrets'
  deploymentContainerName
]

var queueNames = [
  'cola-transcodificacion'
  'cola-transcodificacion-poison'
]

// Roles integrados de Azure
var blobDataOwnerRoleId = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var queueDataContributorRoleId = '974c5e8b-45b9-4653-ba55-5f855dd0fb88'
var tableDataContributorRoleId = '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'
var monitoringMetricsPublisherRoleId = '3913510d-42f4-4e42-8a64-420c390055eb'

// ============================================================
// 3. STORAGE ACCOUNT
// ============================================================

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: 'Enabled'
  }
}

// Servicio Blob
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// Servicio Queue
resource queueService 'Microsoft.Storage/storageAccounts/queueServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

// Servicio Table
resource tableService 'Microsoft.Storage/storageAccounts/tableServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

// Contenedores Blob
resource blobContainers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [
  for containerName in blobContainerNames: {
    parent: blobService
    name: containerName
    properties: {
      publicAccess: 'None'
      defaultEncryptionScope: '$account-encryption-key'
      denyEncryptionScopeOverride: false
    }
  }
]

// Colas de procesamiento
resource storageQueues 'Microsoft.Storage/storageAccounts/queueServices/queues@2023-05-01' = [
  for queueName in queueNames: {
    parent: queueService
    name: queueName
  }
]

// ============================================================
// 4. IDENTIDAD ADMINISTRADA
// ============================================================

resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
}

// ============================================================
// 5. LOG ANALYTICS
// ============================================================

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  properties: {
    retentionInDays: 30
    sku: {
      name: 'PerGB2018'
    }
  }
}

// ============================================================
// 6. APPLICATION INSIGHTS
// ============================================================

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: workspace.id
    DisableLocalAuth: true
  }
}

// ============================================================
// 7. FLEX CONSUMPTION PLAN
// ============================================================

resource flexPlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: planName
  location: location
  kind: 'functionapp'
  sku: {
    name: 'FC1'
    tier: 'FlexConsumption'
  }
  properties: {
    reserved: true
  }
}

// ============================================================
// 8. ASIGNACIONES RBAC
// ============================================================

// Blob Data Owner
resource blobRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, managedIdentity.id, blobDataOwnerRoleId)
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataOwnerRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// Queue Data Contributor
resource queueRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, managedIdentity.id, queueDataContributorRoleId)
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', queueDataContributorRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// Table Data Contributor
resource tableRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, managedIdentity.id, tableDataContributorRoleId)
  scope: storage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', tableDataContributorRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// Monitoring Metrics Publisher
resource monitoringRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(appInsights.id, managedIdentity.id, monitoringMetricsPublisherRoleId)
  scope: appInsights
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', monitoringMetricsPublisherRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================
// 9. FUNCTION APP - FLEX CONSUMPTION
// ============================================================

resource functionApp 'Microsoft.Web/sites@2024-04-01' = {
  name: functionName
  location: location
  kind: 'functionapp,linux'
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${managedIdentity.id}': {}
    }
  }
  properties: {
    serverFarmId: flexPlan.id
    httpsOnly: true
    siteConfig: {
      minTlsVersion: '1.2'
      appSettings: [
        {
          name: 'AzureWebJobsStorage__blobServiceUri'
          value: 'https://${storage.name}.blob.${environment().suffixes.storage}'
        }
        {
          name: 'AzureWebJobsStorage__queueServiceUri'
          value: 'https://${storage.name}.queue.${environment().suffixes.storage}'
        }
        {
          name: 'AzureWebJobsStorage__tableServiceUri'
          value: 'https://${storage.name}.table.${environment().suffixes.storage}'
        }
        {
          name: 'AzureWebJobsStorage__credential'
          value: 'managedidentity'
        }
        {
          name: 'AzureWebJobsStorage__clientId'
          value: managedIdentity.properties.clientId
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }
        {
          name: 'APPLICATIONINSIGHTS_AUTHENTICATION_STRING'
          value: 'Authorization=AAD'
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'AzureWebJobsFeatureFlags'
          value: 'EnableWorkerIndexing'
        }
      ]
    }
    functionAppConfig: {
      deployment: {
        storage: {
          type: 'blobContainer'
          value: 'https://${storage.name}.blob.${environment().suffixes.storage}/${deploymentContainerName}'
          authentication: {
            type: 'UserAssignedIdentity'
            userAssignedIdentityResourceId: managedIdentity.id
          }
        }
      }
      runtime: {
        name: functionRuntime
        version: functionRuntimeVersion
      }
      scaleAndConcurrency: {
        alwaysReady: []
        instanceMemoryMB: instanceMemoryMB
        maximumInstanceCount: maximumInstanceCount
        triggers: {}
      }
    }
  }
  dependsOn: [
    blobContainers
    blobRoleAssignment
    queueRoleAssignment
    tableRoleAssignment
    monitoringRoleAssignment
  ]
}

// ============================================================
// 10. OUTPUTS
// ============================================================

output storageAccountName string = storage.name
output storageAccountId string = storage.id

output functionAppName string = functionApp.name
output functionAppId string = functionApp.id

output flexPlanName string = flexPlan.name
output managedIdentityName string = managedIdentity.name
output managedIdentityPrincipalId string = managedIdentity.properties.principalId

output applicationInsightsName string = appInsights.name
output workspaceName string = workspace.name

output createdBlobContainers array = blobContainerNames
output createdQueues array = queueNames
