# ☁️ Azure **Stream Analytics Cosmos DB Output** Terraform Module

> One Azure Cosmos DB SQL API output on a Stream Analytics job — where the job's query writes its results —
> targeting `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32)](#)
[![Caveat](https://img.shields.io/badge/caveat-key%20required%20even%20under%20Msi-B45309)](#)

---

## 🧩 Overview

- 🗃️ Declares where a Stream Analytics job writes its results — Cosmos DB account, SQL database, container,
  and the two field names that control document identity and partitioning.
- 🔴 **The account key is REQUIRED even under managed identity.** `authentication_mode` offers `"Msi"` and
  the provider sends the key regardless, so **no configuration of this module keeps a secret out of state**.
- 🔴 Records that **changing `authentication_mode` on an existing output never converges** — the provider's
  update omits the field while its read reads it back, so the same diff is proposed on every plan forever.
- 🧮 **Computes** the drift condition rather than describing it: the provider rebuilds
  `cosmosdb_sql_database_id` from the **job's** subscription and resource group, so an account outside that
  scope diffs permanently — and `database_id_will_drift_permanently` says whether yours does.
- 🧪 Enforces the `{partition}` / `partition_key` pairing the provider **documents and does not check**.
- 🧭 Records that its Synapse sibling takes the job by **name plus resource group** where this one takes an
  **ID**, and offers no authentication mode at all.
- 🏷️ Carries no `tags` and no `location`; the universal tail is `timeouts` only.

> 💡 **Why it matters:** two of this resource's three sharpest traps produce **no error at all** — a mode
> change that silently never applies, and a database ID that silently never matches. Neither is visible in
> the provider's documentation, and one of them depends on the caller's own topology, which is why this
> module computes it instead of writing a warning.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it helps other people find it.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  RG["terraform-azurerm-resource-group"]
  JOB["terraform-azurerm-stream-analytics-job"]
  COSMOS["terraform-azurerm-cosmosdb-account"]
  KV["terraform-azurerm-key-vault"]
  RA["terraform-azurerm-role-assignments"]
  THIS["terraform-azurerm-stream-analytics-output-cosmosdb"]
  SYN["terraform-azurerm-stream-analytics-output-synapse"]
  DATAPLANE["a Cosmos DB DATA-PLANE role assignment on the account"]
  DRIFT["a database ID rebuilt from the job own subscription and resource group"]

  RG -->|"name and location"| JOB
  JOB -->|"id, a single Resource ID"| THIS
  COSMOS -->|"sql_database_ids for the chosen key"| THIS
  KV -.->|"the account key, which is REQUIRED in both modes"| THIS
  THIS -.->|"under Msi the job identity needs this"| DATAPLANE
  RA -.->|"control-plane RBAC does NOT provide it"| DATAPLANE
  THIS -.->|"if the account is outside the job scope this diff never resolves"| DRIFT
  JOB -->|"name plus resource_group_name"| SYN
  SYN -.->|"same family, takes the job by NAME and offers no authentication mode"| THIS

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class JOB target
  class RG,COSMOS,KV,RA,SYN,DATAPLANE,DRIFT sib
```

The dotted edges carry the design advice. **Key Vault** is not optional here — the key cannot be omitted in
either mode; the **data-plane role assignment** is what makes `Msi` actually write, and no control-plane role
assignment provides it; and the **drift node** is the condition this module computes for you.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  IDENT["name and stream_analytics_job_id, the only force-new pair"]
  DEST["cosmosdb_sql_database_id and container_name"]
  FIELDS["document_id and partition_key, both FIELD NAMES in the query output"]
  AUTH["authentication_mode Msi by default, account key REQUIRED either way"]
  THIS["azurerm_stream_analytics_output_cosmosdb.this"]
  OID["id"]
  ODRIFT["database_id_will_drift_permanently"]
  OSEC["a_secret_is_in_state_regardless_of_authentication_mode"]
  OCONV["changing_authentication_mode_in_place_never_converges"]

  IDENT --> THIS
  DEST --> THIS
  FIELDS --> THIS
  AUTH --> THIS
  THIS --> OID
  THIS --> ODRIFT
  THIS --> OSEC
  THIS --> OCONV

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class OID target
  class IDENT,DEST,FIELDS,AUTH,ODRIFT,OSEC,OCONV sib
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_stream_analytics_output_cosmosdb` | 1 (`this`) | one output on one job |

```
/subscriptions/SUB/resourceGroups/RG/providers/Microsoft.StreamAnalytics/streamingJobs/JOB/outputs/NAME
```

> ℹ️ That ID identifies the **output record on the job**, not the Cosmos DB database, which has its own
> Resource ID under `Microsoft.DocumentDB`.

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures the provider, its authentication, and the mandatory `features {}` block |
| Resources created | 1 |

**Schema notes that bite**

- 🔴 **`cosmosdb_account_key` is Required even when `authentication_mode` is `"Msi"`.** The provider marks it
  Required and sends it on every create whatever the mode is. Under `Msi` it is stored in state and never
  used to authenticate — still a live, account-wide credential.
- 🔴 **Changing `authentication_mode` in place never converges.** The update builds its payload field by
  field and omits the mode; the read does read it back. The service keeps the create's mode, the read
  returns that mode into state, and the configured value is proposed again on the next plan and every plan
  after it. Only replacing the output changes it.
- 🔴 **The read rebuilds `cosmosdb_sql_database_id` from the JOB's subscription and resource group.** The
  service stores only the account NAME and the database name; everything else in the ID is discarded on
  write and synthesised on read. An account in a different resource group or subscription therefore produces
  a value in state that can never match the configured one.
- 🔴 **The update sends the database name and not the account.** Re-pointing at a database on a *different*
  Cosmos DB account updates the name only and leaves the output attached to the original account.
- 🔴 **`partition_key` is required when `container_name` contains `{partition}`** — the provider documents
  that pairing in its own argument reference and applies no check for it.
- ⚠️ **Only `name` and `stream_analytics_job_id` are force-new**, and the Resource ID is built from exactly
  those two — so no edit can make the provider compute an ID that differs from the one in state.
- ⚠️ **Azure never returns the account key on a read**, so a rotation on the account produces no drift.
- ✅ **All four `timeouts` fields are honoured**, unlike both reference inputs in this family.
- ✅ **The importer verifies the datasource type**, not just the ID shape.

---

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/streamingJobs/outputs/write`**, **`.../read`** and **`.../delete`** on the
  target job. A custom role scoped to the job is enough; **Contributor** is broader than necessary.
- **Nothing on the Cosmos DB account is required by the caller** to create this record.
- 🔴 **For the JOB's identity under `Msi`: a Cosmos DB DATA-PLANE role assignment on the account.** That is a
  different assignment from the control-plane RBAC every other module in this suite deals with, it is not
  created by any `azurerm` role-assignment resource, and without it the job authenticates and writes nothing.

> 🔒 **Plan access IS credential access on this resource**, unavoidably. The key is required, so it is in
> state for every configuration — and a Cosmos DB key is **account-wide**, not scoped to this database or
> container, with no Azure role narrowing it. Settle that before granting plan rights.

---

## Azure Prerequisites

- An existing **Stream Analytics job**.
- An existing **Cosmos DB account, SQL database and container**, with a firewall that admits the job.
- For `Msi` (this module's default): the job's **managed identity** enabled, **and** a Cosmos DB data-plane
  role assignment for it on the account.
- A **transformation query on the job that writes INTO this output by name**.
- The caller configures `provider "azurerm" { features {} }`, authentication, and the subscription.

---

## 📁 Module Structure

```
terraform-azurerm-stream-analytics-output-cosmosdb/
├── providers.tf     # required_version, pinned azurerm ~> 4.0, no provider block
├── variables.tf     # 9 typed inputs, 20 validations, the universal timeouts tail
├── main.tf          # the keystone `this`, dynamic timeouts
├── outputs.tf       # 38 outputs: id first, then destination, then posture flags
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value
}
```

> 🔴 There is **no credential-free form of this call.** `authentication_mode` defaults to `"Msi"` here, which
> changes what the service authenticates with — it does **not** remove the key, which the provider requires
> either way. `a_secret_is_in_state_regardless_of_authentication_mode` is `true`.

> ⚠️ Keep the Cosmos DB account in the **same subscription and resource group as the job** unless you have
> read example 4 — otherwise `cosmosdb_sql_database_id` diffs on every plan, forever.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `stream_analytics_job_id` | `string` | `terraform-azurerm-stream-analytics-job` → `id` |
| `cosmosdb_sql_database_id` | `string` | `terraform-azurerm-cosmosdb-account` → `sql_database_ids["<key>"]` |
| `cosmosdb_account_key` | `string` (sensitive) | a Key Vault secret — **required, not omittable** |

**Emits**

| Output | Description |
|---|---|
| `id` | Resource ID of the output record (first) |
| `name` | The identifier the query writes INTO |
| `stream_analytics_job_id` | The parent job's Resource ID, for RBAC scoping |
| `database_id_will_drift_permanently` | **Computed** from the two configured scopes |
| `a_secret_is_in_state_regardless_of_authentication_mode` | Constant `true` |
| `changing_authentication_mode_in_place_never_converges` | Constant `true` |

---

## 📚 Example Library

<details><summary><strong>1 · The smallest real call</strong></summary>

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value
}
```

> 💡 `authentication_mode` defaults to `"Msi"` here and to `"ConnectionString"` in the provider. The module
> default means the service uses the job's identity.

> ⚠️ `every_event_inserts_a_new_document` is `true` in this call: with no `document_id`, two events carrying
> the same logical identity become two documents rather than one update. That produces duplicates, not an
> error. See example 2.

</details>

<details><summary><strong>2 · Upserting instead of duplicating</strong></summary>

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  document_id = "deviceId"
}

output "upserts" {
  value = module.documents_out.every_event_inserts_a_new_document
  # false
}
```

> 💡 **`document_id` is a FIELD NAME, not an ID value.** It names the column in the query's output whose
> value becomes each document's primary key, which is what lets two events for the same device update one
> document instead of creating two.

> ⚠️ Nothing checks that the query actually produces a field of that name. A typo here means every event
> lands with an empty key, which the service treats as its own kind of collision.

</details>

<details><summary><strong>3 · Spreading output across containers by partition</strong></summary>

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  container_name = "events-{partition}"
  partition_key  = "siteName"
}
```

> ⚠️ **The `{partition}` token REQUIRES `partition_key`.** The provider documents that pairing in its own
> argument reference and applies no check for it, so the incomplete form would apply cleanly and fail when
> the job runs. This module rejects it at `validate` instead — which forbids nothing the provider would have
> accepted.

> 💡 `spreads_output_across_containers_by_partition` reports which shape you are on.

> 🔒 `partition_key` names a field in the **query's output**, not the container's own partition key path.
> Nothing compares the two, and a disagreement is a run-time failure.

</details>

<details><summary><strong>4 · 🔴 The account that drifts forever</strong></summary>

```hcl
# The job is in rg-streaming. The Cosmos DB account is in rg-data.
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id # .../resourceGroups/rg-streaming/...

  # Spelled out rather than referenced, so the differing resource group is visible.
  cosmosdb_sql_database_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-data/providers/Microsoft.DocumentDB/databaseAccounts/cosmos-telemetry/sqlDatabases/telemetry"
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value
}

output "will_it_drift" {
  value = module.documents_out.database_id_will_drift_permanently
  # true
}
```

> 🔴 **This applies successfully and then diffs on every plan, forever.** The service stores only the account
> NAME and the database name. On read the provider rebuilds a full Resource ID around them using the **Stream
> Analytics job's** subscription and resource group, because those are the only ones it has — so state
> records `.../resourceGroups/rg-streaming/...` while the configuration says `rg-data`. Applying does not
> resolve it.

> 💡 This is why the flag is **computed rather than constant**: whether it bites depends entirely on your own
> topology, and the module can work that out from the two IDs you passed. Compare
> `cosmosdb_account_resource_group_name` with `stream_analytics_job_resource_group_name` to see it directly.

> ⚠️ The comparison is **exact**, so a difference in casing alone also reports `true` — and that is the same
> drift for the same reason, because Terraform's own comparison is exact too.

</details>

<details><summary><strong>5 · 🔴 The mode change that never lands</strong></summary>

```hcl
# An output that already exists, created with authentication_mode = "ConnectionString".
# Editing it to "Msi" is accepted, applied -- and changes nothing.
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  authentication_mode = "Msi" # was "ConnectionString"
}
```

> 🔴 `changing_authentication_mode_in_place_never_converges` is `true`. The provider's update builds its
> payload field by field and **omits the authentication mode**, while its read **does** read the mode back.
> So the edit is sent as nothing, the service keeps the mode the create set, the read returns that mode into
> state, and the same diff appears on the next plan and every plan after it.

> 💡 **The fix is a replacement, not another apply.** `terraform apply -replace=module.documents_out.azurerm_stream_analytics_output_cosmosdb.this`
> runs a create, and a create does send the field.

> ⚠️ This is reported rather than refused because it is a property of the resource's **history**, not of the
> configuration — no validation can see which mode the create used.

</details>

<details><summary><strong>6 · The key that is stored and never used</strong></summary>

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  authentication_mode = "Msi"
}

output "posture" {
  value = {
    unused_key = module.documents_out.supplies_a_key_it_does_not_use          # true
    in_state   = module.documents_out.a_secret_is_in_state_regardless_of_authentication_mode # true
  }
}
```

> 🔴 **The provider marks the key Required and sends it whatever the mode is.** There is no key-free shape to
> offer, so this suite's secure-by-default rule has no empty call to make safe here — and the module says so
> rather than implying otherwise.

> 🔒 The stored key is still a **live, account-wide credential**. Rotate it on the same schedule as one that
> is in use, and remember that `sensitive = true` redacts the plan and does **not** encrypt state.

</details>

<details><summary><strong>7 · What Msi still needs that no role assignment gives it</strong></summary>

```hcl
module "job" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job.git?ref=v1.0.0"

  name                 = "job-telemetry"
  resource_group_name  = module.rg.name
  location             = module.rg.location
  transformation_query = "SELECT * INTO [out-documents] FROM [in-telemetry]"
}

module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                     = "out-documents"
  stream_analytics_job_id  = module.job.id
  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value
  authentication_mode      = "Msi"
}
```

> 🔴 `requires_a_data_plane_role_assignment_under_msi` is `true`. The job's identity needs a **Cosmos DB
> data-plane role assignment on the account** — a different assignment from the control-plane RBAC every
> other module in this suite deals with. **`terraform-azurerm-role-assignments` cannot make this work**, and
> nothing here can see whether it was done.

> ⚠️ Without it the job authenticates and then writes nothing. There is no apply-time error, because the
> apply only records a declaration on the job.

</details>

<details><summary><strong>8 · The IDs this module refuses, and why each one is a real mistake</strong></summary>

```hcl
# REJECTED: the ACCOUNT id, one level too shallow.
cosmosdb_sql_database_id = module.cosmos.id

# REJECTED: a CONTAINER id, one level too deep.
cosmosdb_sql_database_id = module.cosmos.sql_container_ids["events"]

# REJECTED: a child record's id passed as the job -- another output's id, which
# extends the job's own path by two segments.
stream_analytics_job_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-streaming/providers/Microsoft.StreamAnalytics/streamingJobs/job-telemetry/outputs/out-other"

# ACCEPTED -- the correct pair.
cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
stream_analytics_job_id  = module.job.id
```

> 💡 Both ID patterns are **anchored at both ends**. That matters because a parent and a child extend the
> same path, so an unanchored check accepts a well-formed Resource ID at entirely the wrong level — and each
> of the three rejections above is a real ID that a looser check would have let through.

> ⚠️ Each gets its own message naming the specific mistake, rather than one generic "wrong format".

</details>

<details><summary><strong>9 · Several outputs on one job</strong></summary>

```hcl
locals {
  sinks = {
    events   = { container = "events", key_field = "deviceId" }
    alerts   = { container = "alerts", key_field = "alertId" }
  }
}

module "sinks" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"
  for_each = local.sinks

  name                    = "out-${each.key}"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = each.value.container
  document_id              = each.value.key_field
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value
}
```

> 💡 `for_each` over a keyed map rather than `count`, so removing `alerts` never re-indexes `events`.

> 🔒 Both share one account key, so the composition's blast radius is the whole Cosmos DB account rather than
> one container — `the_account_key_is_account_wide_and_no_azure_role_narrows_it` is `true`.

</details>

<details><summary><strong>10 · Re-pointing at a different account</strong></summary>

```hcl
# Changing ONLY the database id, from an account named cosmos-a to one named cosmos-b.
cosmosdb_sql_database_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-streaming/providers/Microsoft.DocumentDB/databaseAccounts/cosmos-b/sqlDatabases/telemetry"
```

> 🔴 `the_update_sends_the_database_name_and_not_the_account` is `true`. The provider's update payload
> carries the database NAME and omits the account, so this edit changes the database name and leaves the
> output attached to **cosmos-a**.

> 💡 **Replace the output rather than editing it when the account changes.** `cosmosdb_sql_database_id` is
> not force-new, so Terraform will not do that for you — use `-replace`, or destroy and recreate the module
> instance.

</details>

<details><summary><strong>11 · Importing an existing output</strong></summary>

```hcl
import {
  to = module.documents_out.azurerm_stream_analytics_output_cosmosdb.this
  id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-streaming/providers/Microsoft.StreamAnalytics/streamingJobs/job-telemetry/outputs/out-documents"
}
```

> ✅ `importing_an_output_of_the_wrong_type_is_refused` is `true`. The importer reads the record and rejects
> it unless the datasource really is a Cosmos DB output, so pointing this at a blob or Service Bus output
> fails with a type error.

> ⚠️ Not every resource in this family checks — the IoT Hub and event hub V1 stream inputs do not, and a
> wrong import there succeeds silently and never converges.

> 💡 The account key cannot be imported — Azure never returns it — so it must be supplied in configuration
> immediately after. Expect the `authentication_mode` you configure to be compared against the one the
> original create used; see example 5 if they differ.

</details>

<details><summary><strong>12 · Confirming a key rotation actually landed</strong></summary>

```hcl
output "which_key_is_deployed" {
  value = module.documents_out.account_key_fingerprint
  # "9f86d081..." -- changes when, and only when, the configured key changes
}
```

> 🔴 `a_key_rotated_outside_terraform_is_invisible` is `true`. Azure never returns the key, so rotating it on
> the account produces **no drift and no plan** — the job simply stops writing.

> 💡 The fingerprint is the only way to see, from a plan, which key this output is configured with. It is not
> a secret, but it *verifies* one — it confirms a guessed value — so treat it as low-sensitivity metadata
> rather than something to publish.

</details>

<details><summary><strong>13 · Timeouts, and what they do not cover</strong></summary>

```hcl
module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                     = "out-documents"
  stream_analytics_job_id  = module.job.id
  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  timeouts = {
    create = "10m"
    read   = "2m"
    update = "10m"
    delete = "5m"
  }
}
```

> ✅ `all_four_timeouts_are_honoured_here` is `true` — each operation declares its own deadline. Worth stating
> because two resources in this family do not: both reference inputs route read and delete through the
> create/update helper, leaving those settings inert.

> ⚠️ **A key not declared in the object type is silently discarded** by Terraform's type conversion rather
> than reported, so a misspelled key produces no error and no timeout.

> 💡 None of these operations connects to Cosmos DB or writes a document, so none is long in practice.

</details>

<details><summary><strong>14 · 🏗️ End-to-end composition</strong></summary>

```hcl
module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-streaming"
  location = "eastus"
}

module "cosmos" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-cosmosdb-account.git?ref=v1.0.0"

  name                = "cosmos-telemetry"
  resource_group_name = module.rg.name
  location            = module.rg.location

  sql_databases = {
    telemetry = {}
  }

  sql_containers = {
    events = {
      database_key        = "telemetry"
      partition_key_paths = ["/siteName"]
    }
  }
}

module "vault" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-key-vault.git?ref=v1.0.0"

  name                = "kv-streaming-01"
  resource_group_name = module.rg.name
  location            = module.rg.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
}

data "azurerm_key_vault_secret" "cosmos_key" {
  name         = "cosmos-account-key"
  key_vault_id = module.vault.id
}

module "job" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-job.git?ref=v1.0.0"

  name                = "job-telemetry"
  resource_group_name = module.rg.name
  location            = module.rg.location

  transformation_query = <<-QUERY
    SELECT
      deviceId,
      siteName,
      temperature,
      System.Timestamp AS eventTime
    INTO [out-documents]
    FROM [in-telemetry]
  QUERY
}

module "documents_out" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stream-analytics-output-cosmosdb.git?ref=v1.0.0"

  name                    = "out-documents"
  stream_analytics_job_id = module.job.id

  cosmosdb_sql_database_id = module.cosmos.sql_database_ids["telemetry"]
  container_name           = "events"
  cosmosdb_account_key     = data.azurerm_key_vault_secret.cosmos_key.value

  document_id   = "deviceId"
  partition_key = "siteName"

  authentication_mode = "Msi"
}

output "cosmos_sink_posture" {
  value = {
    output_id   = module.documents_out.id
    will_drift  = module.documents_out.database_id_will_drift_permanently # false: same rg
    unused_key  = module.documents_out.supplies_a_key_it_does_not_use     # true under Msi
    grant_scope = module.documents_out.stream_analytics_job_id
  }
}
```

> 🔴 **The query is the load-bearing part and it is not managed here.** `INTO [out-documents]` matches this
> module's `name` output by string. Rename the output and the query still applies, still runs, and delivers
> nothing.

> 💡 Everything shares `module.rg`, so `database_id_will_drift_permanently` is `false`. Move the Cosmos DB
> account to its own resource group and it becomes `true` — see example 4 before you do.

> 🔒 This composition **cannot** be made secret-free. The honest controls are an encrypted backend, a
> deliberate decision about who holds plan rights, and a rotation schedule for an account-wide key.

</details>

---

## 📥 Inputs

**Identity** — `name`, `stream_analytics_job_id` (both required, both force-new).
**Destination** — `cosmosdb_sql_database_id`, `container_name` (required).
**Document shape** — `document_id`, `partition_key` (optional; both are FIELD NAMES).
**Credential** — `cosmosdb_account_key` (**required**, sensitive), `authentication_mode` (defaults to `Msi`).
**Tail** — `timeouts`.

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "authentication_mode" {
  type    = string # ConnectionString | Msi
  default = "Msi"  # the PROVIDER defaults to ConnectionString
}

variable "cosmosdb_account_key" {
  type      = string # REQUIRED -- there is no key-free configuration
  sensitive = true
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Resource ID of the output record | first |
| `name` | The identifier the query writes INTO | |
| `stream_analytics_job_id` | Parent job Resource ID | RBAC scope |
| `stream_analytics_job_subscription_id` | The job's subscription, parsed | drift input |
| `stream_analytics_job_resource_group_name` | The job's resource group, parsed | drift input |
| `cosmosdb_sql_database_id` | The database, as configured | |
| `cosmosdb_account_name` / `cosmosdb_database_name` | All the service actually stores | |
| `cosmosdb_account_resource_group_name` | Resource group in the configured ID | drift input |
| `container_name` | Target container, or the pattern | |
| `document_id` / `partition_key` | Field names in the query's output | |
| `authentication_mode` | Msi or ConnectionString | |
| `uses_managed_identity` | True for Msi | |
| `account_key_fingerprint` | SHA-256 of the key | never the key |
| `a_secret_is_in_state_regardless_of_authentication_mode` | Constant `true` | |
| `supplies_a_key_it_does_not_use` | True under Msi | |
| `changing_authentication_mode_in_place_never_converges` | Constant `true` | |
| `the_database_id_is_rebuilt_from_the_jobs_own_scope_on_every_read` | Constant `true` | |
| `database_id_will_drift_permanently` | **Computed** from the two scopes | |
| `the_update_sends_the_database_name_and_not_the_account` | Constant `true` | |
| `requires_a_data_plane_role_assignment_under_msi` | True under Msi | |
| `plan_access_is_credential_access` | Constant `true` | |
| `the_account_key_is_account_wide_and_no_azure_role_narrows_it` | Constant `true` | |
| `sensitive_redacts_the_plan_and_does_not_encrypt_state` | Constant `true` | |
| `a_key_rotated_outside_terraform_is_invisible` | Constant `true` | |
| `every_event_inserts_a_new_document` | True when no document_id | |
| `spreads_output_across_containers_by_partition` | True for a `{partition}` pattern | |
| `the_partition_pairing_is_enforced_here_and_not_by_the_provider` | Constant `true` | |
| `nothing_here_creates_the_database_or_the_container` | Constant `true` | |
| `importing_an_output_of_the_wrong_type_is_refused` | Constant `true` | |
| `create_refuses_an_existing_output` | Constant `true` | |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant `true` | |
| `all_four_timeouts_are_honoured_here` | Constant `true` | |
| `force_new_fields` | The two identity arguments | |
| `the_id_is_built_only_from_force_new_fields` | Constant `true` | |
| `fields_azure_returns_on_read` | Where drift is visible | |
| `this_resource_supports_no_azure_resource_tags` | Constant `true` | |

No output carries the account key.

---

## 🧠 Architecture Notes

**The credential cannot be avoided, and the mode choice does not change that.** `cosmosdb_account_key` is
Required, and the provider sends it on every create whatever `authentication_mode` says. The module still
defaults the mode to `"Msi"` — against the provider's `"ConnectionString"` — because that changes what the
service authenticates *with*, and using an identity is better than using a key. But it does not remove the
key from state, and saying that it did would be a protective claim that does not exist. Under `Msi` the
stored key is emitted as `supplies_a_key_it_does_not_use`, because a credential nobody realises is live is
the one nobody rotates.

**Two of this resource's traps produce no error at all, and neither is in the provider's documentation.**
The first is the authentication mode: its update omits the field while its read reads it back, so an edit is
sent as nothing, state is refreshed from the service, and the same diff returns on every plan. The second is
the database ID: the service stores only the account and database *names*, and the read rebuilds a full
Resource ID around them from the **job's** subscription and resource group. Neither shows up as a failure;
both show up as a plan that will not go quiet.

**The drift condition is computed rather than described, and that was a deliberate choice.** Whether it bites
depends entirely on the caller's own topology — an account sharing the job's resource group never sees it.
A constant `true` would have been misleading and a warning in prose would have been ignorable, so the module
parses the two IDs it was given and answers the question directly. The comparison is exact rather than
case-insensitive because Terraform's own comparison is exact: a casing difference produces the same permanent
diff for the same reason, and reporting it as clean would be wrong.

**The `{partition}` pairing is enforced because it is about the configuration and the provider documents it.**
Mirroring it offline forbids nothing the provider would have accepted and turns a run-time misconfiguration
into a parse-time error. The check is *placed* on `partition_key` rather than on `container_name` because a
validation condition must reference its own variable and this is the side that is present-or-absent — which
is why its message names an argument the caller may not have been editing.

**The two ID patterns are anchored at both ends, and each near miss gets its own message.** A Cosmos DB
account ID, a container ID and a sibling output's ID are all well-formed Resource IDs that an unanchored
check would accept at the wrong level. Catching the specific likely mistake and naming it beats one generic
format error.

**Only two arguments are force-new, and the Resource ID is built from exactly those two.** That is a clean
result rather than a warning: no edit can make the provider compute an ID that differs from the one in
state, so this resource cannot strand its own record the way an ID-forming updatable argument would. What is
*not* force-new matters more here — `cosmosdb_sql_database_id` is updatable, which is precisely why the
account-omitting update is worth knowing about.

---

## 🧱 Design Principles

| Concern | This module's position | Why |
|---|---|---|
| Authentication | defaults to `"Msi"`, against the provider's `"ConnectionString"` | the empty call uses an identity rather than a key |
| Credential | 🔴 **the secure-by-default rule cannot fully apply** — the key is Required either way | stated explicitly and emitted, never glossed |
| Secret emission | the key is **never** emitted; only a SHA-256 fingerprint | re-emitting would copy it into every consuming state |
| Blast radius | documented: a Cosmos DB key is account-wide and no Azure role narrows it | there is no narrower key to choose |
| Enforcement | enforce the documented `{partition}` pairing; report the convergence and drift failures | one is about configuration, the others about history and topology |
| Derivation | compute the drift condition from the two IDs | it depends on the caller's topology, and the module can see it |
| ID validation | anchor both patterns at both ends, with a named message per near miss | parent and child extend the same path |

> 🔒 Where a provider makes a credential optional and offers an identity, this suite defaults to the
> identity. Where it makes the credential **required regardless**, as here, the rule has less to work with —
> so the module takes the identity default it can and is explicit about what that does not buy.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — never a branch. This module is plan-only from a workstation; a human
applies from CI.

---

## 🧪 Testing

`terraform validate` and `terraform fmt -check` are the offline proof gate. All 20 `validation {}` blocks
fire at plan, including the `{partition}` pairing the provider documents and does not enforce. Each was
exercised with a negative fixture that fires it and a fully-populated positive fixture that does not, driven
from `.tfvars` files through `terraform console` — which, unlike `terraform validate` on a *calling*
configuration, does evaluate root-module variable validations. A parse guard runs first, because a fixture
that fails to parse reports exactly like a check that did not fire.

Four negatives target the ID anchoring specifically — an account ID, a container ID, a wrong-provider ID and
a child record's ID — every one of which is a well-formed Resource ID that an unanchored check would accept.
Three positives prove the module does not over-reach: a `partition_key` supplied *without* the `{partition}`
token (the rule is one-directional), and an account in a different resource group and subscription, which is
legal and must not be refused even though it drifts.

The derived output expressions were lifted verbatim into a standalone harness and driven through
`terraform console` across four topologies — same scope, different resource group, different subscription,
and differing only by casing — asserting the parsed account and database names, both scope comparisons, the
`{partition}` detection and a round trip of the job-ID reconstruction. All assertions held.

What only a real `plan`/`apply` exercises: whether the job, account, database and container exist, and
whether the firewall admits the job.

What **nothing** exercises, at any stage: whether the query produces a field matching `document_id`, whether
the container's partition key path agrees with `partition_key`, whether the data-plane role assignment was
made, and whether the account key is still valid. All four are why those facts are emitted as outputs.

---

## 💬 Example Output

```
id                                    = "/subscriptions/.../streamingJobs/job-telemetry/outputs/out-documents"
name                                  = "out-documents"
stream_analytics_job_id               = "/subscriptions/.../streamingJobs/job-telemetry"
cosmosdb_account_name                 = "cosmos-telemetry"
cosmosdb_database_name                = "telemetry"
container_name                        = "events"
document_id                           = "deviceId"
partition_key                         = "siteName"
authentication_mode                   = "Msi"
uses_managed_identity                 = true
supplies_a_key_it_does_not_use        = true
database_id_will_drift_permanently    = false
account_key_fingerprint               = "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"
force_new_fields                      = ["name", "stream_analytics_job_id"]
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `cosmosdb_sql_database_id` diffs on every plan and applying never settles it | The Cosmos DB account is not in the job's subscription and resource group, so the read rebuilds a different ID | `database_id_will_drift_permanently` reports it; move the account, or accept the diff knowingly |
| The same diff, and the scopes look identical | The comparison is exact, so the **casing** differs | Match the casing of the resource group as the job's ID spells it |
| `authentication_mode` diffs on every plan | The update omits the field, so the edit was never sent | Replace the output with `-replace`; another apply will not do it |
| The job authenticates under `Msi` and writes nothing | The identity has no Cosmos DB **data-plane** role assignment | No `azurerm` role-assignment resource creates one; grant it on the account |
| `container_name contains the {partition} token, which REQUIRES partition_key` | The documented pairing is incomplete | Supply `partition_key`, or drop the token |
| Duplicate documents instead of updates | No `document_id`, so there is no key to match on | `every_event_inserts_a_new_document` reports it |
| The output still writes to the old account after changing the database ID | The update sends the database name and not the account | Replace the output; the field is not force-new so Terraform will not |
| The job stopped writing and nothing changed in Terraform | The account key was rotated; Azure never returns it | Update the Key Vault secret and apply; confirm `account_key_fingerprint` changed |
| `cosmosdb_sql_database_id ... one level too shallow` | An account ID was passed | Pass `sql_database_ids["<key>"]`, not `id` |
| `cosmosdb_account_key looks like a full connection string` | The whole `AccountEndpoint=...;AccountKey=...` pair was pasted | Pass only the portion after `AccountKey=` |

---

## 🔗 Related Docs

- [`azurerm_stream_analytics_output_cosmosdb`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_output_cosmosdb)
- [`azurerm_stream_analytics_job`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_job)
- [Azure Cosmos DB output from Azure Stream Analytics](https://learn.microsoft.com/azure/stream-analytics/azure-cosmos-db-output)
- [Managed identities for Azure Stream Analytics](https://learn.microsoft.com/azure/stream-analytics/stream-analytics-managed-identities-overview)
- Sibling modules: `terraform-azurerm-stream-analytics-job`,
  `terraform-azurerm-stream-analytics-output-synapse`, `terraform-azurerm-cosmosdb-account`,
  `terraform-azurerm-key-vault`, `terraform-azurerm-resource-group`
- This module's `SCOPE.md`

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
