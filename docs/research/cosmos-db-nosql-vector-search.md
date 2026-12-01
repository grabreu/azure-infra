# Azure Cosmos DB for NoSQL: vector, full-text, and hybrid search

Researched 2026-12-01 against Microsoft Learn, the Bicep/ARM reference, and the Azure Cosmos DB and Azure Quickstart Templates sources. Workload: about 1,000 documents with 1536-dimension vectors, Brazil South, low traffic.

## Summary

- Cheapest option for this load: free tier (provisioned, 1,000 RU/s and 25 GB at no charge), if the subscription has no other free-tier account. Fallback: serverless. Free tier and serverless cannot be combined.
- Vector, full-text, and hybrid (RRF) search are documented as available with no preview label on the pages read. Multi-language full-text is preview.
- 1536 dimensions rules out the `flat` index (max 505). Use `quantizedFlat` or `diskANN`.
- Prices could not be confirmed (see [Not confirmed](#not-confirmed)).

## Capacity mode comparison

| Mode | Cost shape | Fit for this load | Source |
| --- | --- | --- | --- |
| Free tier (provisioned) | First 1,000 RU/s and 25 GB free per account; overage billed at regular price; one free-tier account per subscription; opt in at creation only | Best: workload fits in the free allowance | [free-tier](https://learn.microsoft.com/en-us/azure/cosmos-db/free-tier), [concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits) |
| Serverless | Billed per RU consumed plus storage; no minimum; single region only; max 5,000 RU/s per container (per partition); no guaranteed throughput or latency | Good if the free-tier slot is taken | [serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless), [serverless-performance](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless-performance) |
| Provisioned manual | Billed per hour for provisioned RU/s; minimum 400 RU/s per container | Paid unless covered by free tier | [concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits) |
| Provisioned autoscale | Minimum max RU/s is 1,000 (scales 100 to 1,000); billed on the highest RU/s per hour, floor 10% of max | More expensive floor than manual 400 for idle traffic | [concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits) |

Notes:

- Free tier is "currently not available for serverless accounts" ([free-tier](https://learn.microsoft.com/en-us/azure/cosmos-db/free-tier)).
- Free tier is set at account creation and cannot be added later ([free-tier](https://learn.microsoft.com/en-us/azure/cosmos-db/free-tier)). If the account is deleted, a new account can take the free tier.
- Free tier stays free only while total RU/s and storage in the account stay within 1,000 RU/s and 25 GB. Example: one container at 400 RU/s ([free-tier](https://learn.microsoft.com/en-us/azure/cosmos-db/free-tier)).
- The Microsoft docs give illustrative serverless vs provisioned arithmetic (`$0.25` per 1M RU, `$0.008` per 100 RU/s per hour) but label it "for demonstration purposes only" ([throughput-serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/throughput-serverless)). Treat these as examples, not Brazil South prices.
- Serverless is recommended for "intermittent and unpredictable traffic" and low average-to-peak ratio ([serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless)).
- Region-level availability of free tier in Brazil South was not confirmed; the page says free tier is available "for all API accounts with provisioned throughput" and does not list regions.

## Search feature support and status

| Feature | Status per docs | Notes | Source |
| --- | --- | --- | --- |
| Vector search | No preview label on the current page; enabled by default | "You don't need to register the feature or enable an account capability." | [vector-search](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/vector-search) |
| Full-text search (BM25, `FullTextContains*`, `FullTextScore`) | GA (announced May 2025) | Current docs page carries no preview label | [full-text-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/full-text-search), [Cosmos DB blog](https://devblogs.microsoft.com/cosmosdb/new-generally-available-and-preview-search-capabilities-in-azure-cosmos-db-for-nosql/) |
| Hybrid search (`ORDER BY RANK RRF(...)`, optional weights) | GA per the same blog post; current docs page has no preview label | Requires vector policy and index plus full-text policy and index | [hybrid-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/hybrid-search), [Cosmos DB blog](https://devblogs.microsoft.com/cosmosdb/new-generally-available-and-preview-search-capabilities-in-azure-cosmos-db-for-nosql/) |
| Multi-language full-text (includes `pt-BR`, `pt-PT`) | Preview ("early preview", may not be in all regions) | Needs enrollment in the "New features for full-text search" feature in the portal. English-only (`en-US`) is the non-preview path | [full-text-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/full-text-search) |
| Fuzzy search (`distance` up to 2) | Documented on the current page without a preview label; the May 2025 blog listed it as preview | Status ambiguous | [full-text-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/full-text-search), [Cosmos DB blog](https://devblogs.microsoft.com/cosmosdb/new-generally-available-and-preview-search-capabilities-in-azure-cosmos-db-for-nosql/) |
| `quantizedFlat`, `diskANN` | Documented without a preview label on the current page | The May 2025 blog said `quantizedFlat` was "coming soon"; the current page documents it | [vector-search](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/vector-search), [Cosmos DB blog](https://devblogs.microsoft.com/cosmosdb/new-generally-available-and-preview-search-capabilities-in-azure-cosmos-db-for-nosql/) |

### Vector limits

Source for this section: [vector-search](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/vector-search) and [index-policy](https://learn.microsoft.com/en-us/azure/cosmos-db/index-policy).

| Index type | Max dimensions | Behavior |
| --- | --- | --- |
| `flat` | 505 | Brute force, 100% recall. Too small for 1536 |
| `quantizedFlat` | 4096 | Brute force on quantized vectors; recommended when 50,000 or fewer vectors are in scope |
| `diskANN` | 4096 | Approximate; best above 50,000 vectors |

- Supported vector `dataType`: `float32`, `float16`, `int8`, `uint8`. Distance functions: `cosine` (default), `dotproduct`, `euclidean`. Default dimensions: 1536.
- `quantizedFlat` and `diskANN` need at least 1,000 indexed vectors; below that "a full scan is executed instead" and RU charges might be higher. This load (about 1,000 documents) is at the threshold.
- "Vector indexing and search aren't supported on accounts with Shared Throughput": use container-level (dedicated) throughput, not database-level shared throughput.
- Vector policy and vector index settings are immutable after creation; changing them means creating a new container. The vector index cannot be disabled once enabled.
- Wildcards and vector paths nested inside arrays are not supported.
- Always use `TOP N` in vector queries.
- No restriction by index type for serverless or free tier is stated on the pages read. The only account-level restriction documented is shared throughput.

### Other limits relevant here

- Serverless: single region only; 5,000 RU/s per physical partition; 20 GB per logical partition ([concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits), [serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless)).
- Item size: 2 MB ([concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits)).
- Free tier: one per subscription; 1,000 RU/s; 25 GB ([concepts-limits](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits)).

## Account capability names

| Name | Purpose | Status | Source |
| --- | --- | --- | --- |
| `EnableServerless` | Creates a serverless account | Still the mechanism used by the official serverless quickstart template (API `2022-05-15`). Not needed for free tier or provisioned | [cosmosdb-sql-serverless template](https://github.com/Azure/azure-quickstart-templates/tree/master/quickstarts/microsoft.documentdb/cosmosdb-sql-serverless/main.bicep) |
| `EnableNoSQLVectorSearch` | Enabled vector search during preview | Not required: current docs say no capability is needed | [vector-search](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/vector-search) |
| `EnableNoSQLFullTextSearch` | Full-text and hybrid enablement | Name not confirmed (see [Not confirmed](#not-confirmed)). Full-text is GA with no enablement step mentioned in the GA blog or the full-text page | [Cosmos DB blog](https://devblogs.microsoft.com/cosmosdb/new-generally-available-and-preview-search-capabilities-in-azure-cosmos-db-for-nosql/) |

- The Bicep reference describes `capabilities[].name` only as free text ("For example, `EnableCassandra`... also `EnableTable` and `EnableGremlin`") and does not enumerate values ([databaseAccounts 2026-03-15](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/2026-03-15/databaseaccounts)).
- Recommendation: omit both search capabilities. Add `EnableServerless` only if serverless is chosen.

## Bicep

### API version

`2026-03-15` is the newest non-preview version listed; `2026-09-01-preview` is newer but preview ([databaseAccounts](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/databaseaccounts)). The container reference for `2026-03-15` contains `vectorEmbeddingPolicy`, `fullTextPolicy`, `indexingPolicy.vectorIndexes`, and `indexingPolicy.fullTextIndexes` ([containers 2026-03-15](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/2026-03-15/databaseaccounts/sqldatabases/containers)). The `quantizerType` option shown in the vector-search JSON examples is not in the Bicep schema for this version, so it is omitted.

### Example

Account, database, container, and data-plane role assignment. This file compiled with `az bicep build` (exit 0, no diagnostics); it has not been deployed.

```bicep
param accountName string
param location string = 'brazilsouth'
param databaseName string = 'appdb'
param containerName string = 'documents'

@description('Object ID of the app managed identity')
param principalId string

resource account 'Microsoft.DocumentDB/databaseAccounts@2026-03-15' = {
  name: accountName
  location: location
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    enableFreeTier: true // one per subscription; omit for serverless
    disableLocalAuth: true // Entra ID only, no account keys
    // capabilities: [ { name: 'EnableServerless' } ] // serverless only; cannot combine with enableFreeTier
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

resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2026-03-15' = {
  parent: account
  name: databaseName
  properties: {
    resource: {
      id: databaseName
    }
  }
}

resource container 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2026-03-15' = {
  parent: database
  name: containerName
  properties: {
    resource: {
      id: containerName
      partitionKey: {
        paths: [
          '/pk'
        ]
        kind: 'Hash'
        version: 2
      }
      vectorEmbeddingPolicy: {
        vectorEmbeddings: [
          {
            path: '/embedding'
            dataType: 'float32'
            dimensions: 1536
            distanceFunction: 'cosine'
          }
        ]
      }
      fullTextPolicy: {
        defaultLanguage: 'en-US'
        fullTextPaths: [
          {
            path: '/content'
            language: 'en-US'
          }
        ]
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        automatic: true
        includedPaths: [
          {
            path: '/*'
          }
        ]
        excludedPaths: [
          {
            path: '/"_etag"/?'
          }
          {
            path: '/embedding/*' // vector path excluded from the default range index
          }
        ]
        vectorIndexes: [
          {
            path: '/embedding'
            type: 'quantizedFlat'
          }
        ]
        fullTextIndexes: [
          {
            path: '/content'
          }
        ]
      }
    }
    options: {
      throughput: 400 // remove for serverless (throughput must not be passed)
    }
  }
}

resource dataContributor 'Microsoft.DocumentDB/databaseAccounts/sqlRoleDefinitions@2026-03-15' existing = {
  parent: account
  name: '00000000-0000-0000-0000-000000000002' // Cosmos DB Built-in Data Contributor
}

resource appAccess 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2026-03-15' = {
  parent: account
  name: guid(account.id, dataContributor.id, principalId)
  properties: {
    principalId: principalId
    roleDefinitionId: dataContributor.id
    scope: account.id
  }
}
```

Property sources: [account](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/2026-03-15/databaseaccounts), [container](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/2026-03-15/databaseaccounts/sqldatabases/containers), [sqlRoleAssignments](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/databaseaccounts/sqlroleassignments). The built-in role ID pattern and the `guid(...)` assignment name follow the Learn example ([how-to-connect-role-based-access-control](https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-connect-role-based-access-control)).

Notes on the example:

- The `/embedding/*` exclusion mirrors the docs' sample indexing policies ([vector-search](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/vector-search), [hybrid-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/hybrid-search)).
- `quantizedFlat` is a choice, not a requirement: docs recommend it at 50,000 or fewer vectors and it needs 1,000 vectors to quantize. `diskANN` is the alternative.
- Built-in role `00000000-0000-0000-0000-000000000002` grants `readMetadata`, `containers/*`, and `containers/items/*` ([reference-data-plane-security](https://learn.microsoft.com/en-us/azure/cosmos-db/reference-data-plane-security)). The role definition `id` is resolved with `existing`, so its full resource ID is used in `roleDefinitionId`.
- `scope: account.id` grants account-wide access; docs also allow database scope (`/dbs/<db>`) and container scope (`/dbs/<db>/colls/<container>`) ([how-to-connect-role-based-access-control](https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-connect-role-based-access-control)).

### `disableLocalAuth` considerations

- `disableLocalAuth: true` means "only MSI and AAD can be used exclusively for authentication" ([databaseAccounts](https://learn.microsoft.com/en-us/azure/templates/microsoft.documentdb/databaseaccounts)); account keys stop working.
- Data-plane RBAC is separate from Azure RBAC. Creating role assignments requires control-plane permissions `sqlRoleAssignments/write` (and read) ([how-to-connect-role-based-access-control](https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-connect-role-based-access-control)). The deploying identity therefore needs a control-plane role that includes these actions.
- The built-in data roles cannot manage throughput or create databases/containers through the data plane; the data actions listed are item, query, change feed, stored procedure, and conflict operations ([reference-data-plane-security](https://learn.microsoft.com/en-us/azure/cosmos-db/reference-data-plane-security)). Database and container creation stays in Bicep, which fits this repo's split.
- SDK queries need both `executeQuery` and `readChangeFeed`; the Data Contributor role includes them via `containers/*` ([reference-data-plane-security](https://learn.microsoft.com/en-us/azure/cosmos-db/reference-data-plane-security)).
- Consistent with the Entra-only decision for SQL Server in `docs/adr/0004-sql-server-entra-only.md`. Tools that rely on account keys (for example, the portal Data Explorer key-based access) will not work; whether the portal Data Explorer works with Entra ID was not checked.

## Shared vs per-project placement

Not researched against the ADRs beyond reading the file list. Per `CLAUDE.md`, a Cosmos DB account used by several projects would belong here; a single-app account and its container would live in the app repo's `infra/`. Decision pending.

## Not confirmed

- Any price (serverless per-RU, provisioned per RU/s, storage, Brazil South). The Azure pricing page returned only "$-" placeholders when fetched ([pricing](https://azure.microsoft.com/en-us/pricing/details/cosmos-db/autoscale-provisioned/)). The only figures found are the "demonstration purposes only" examples in [throughput-serverless](https://learn.microsoft.com/en-us/azure/cosmos-db/throughput-serverless).
- The capability string `EnableNoSQLFullTextSearch`: no primary source containing that exact identifier was found. The [index-policy](https://learn.microsoft.com/en-us/azure/cosmos-db/index-policy) page still says you "must enable the Full Text & Hybrid Search for NoSQL API feature to specify a full-text index", which conflicts with the GA blog and the full-text page, neither of which mention an enablement step. If a deployment rejects `fullTextPolicy`, check the account's Features pane or add the capability then.
- `EnableNoSQLVectorSearch`: its existence as a legacy preview capability was seen only in search-result snippets for an older doc version; not verified directly. Current docs say it is not needed.
- Whether free tier works in Brazil South, and whether another free-tier account already exists in the target subscription (not checked).
- Whether `2026-03-15` is the API version used by other resources in this repo (not checked).
- Whether the vector-search page's lack of a "preview" label means GA for every index type in Brazil South; no region availability matrix for search features was found.
- RU cost of a vector or hybrid query on 1,000 documents; no figure published in the sources read. Vector queries below 1,000 vectors use a full scan, which may cost more RUs.
- Real-world behavior of `fullTextPolicy` with `pt-BR` text: only `en-US` is non-preview; stopword removal exists only for English even in preview ([full-text-search](https://learn.microsoft.com/en-us/azure/cosmos-db/gen-ai/full-text-search)).
- The `EnableServerless` Bicep sample uses API `2022-05-15`; no current-version sample was found, and the 2026-03-15 reference does not list it explicitly.
