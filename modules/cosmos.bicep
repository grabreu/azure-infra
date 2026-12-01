@description('Location for all resources.')
param location string

@description('Tags applied to every resource.')
param tags object

resource account 'Microsoft.DocumentDB/databaseAccounts@2026-03-15' = {
  name: 'cosmos-grabreu-prod-brs'
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    enableFreeTier: true // one per subscription; set at creation only
    disableLocalAuth: true // Entra ID only, no account keys
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: false
      }
    ]
  }
}

output cosmosAccountId string = account.id
output cosmosAccountName string = account.name
output cosmosEndpoint string = account.properties.documentEndpoint
