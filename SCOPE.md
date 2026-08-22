# SCOPE — terraform-azurerm-stream-analytics-output-cosmosdb

## Design intent

Creates one **Azure Cosmos DB SQL API output** on a Stream Analytics job as the keystone
`azurerm_stream_analytics_output_cosmosdb` named `this` — where the job's query writes its results. The
module exists to state three things a caller cannot see in a plan. **The account key is required even under
managed identity**, so no configuration keeps a secret out of state. **Changing `authentication_mode` on an
existing output never converges**, because the provider's update omits the field while its read reads it
back. And **the read rebuilds `cosmosdb_sql_database_id` from the Stream Analytics job's own subscription and
resource group**, so an account that does not share the job's scope produces a permanent diff — a condition
this module computes and emits rather than leaving to be discovered.

## In scope

- `azurerm_stream_analytics_output_cosmosdb` — keystone `this` (single).

## Out of scope / consumed by id

- The **Stream Analytics job**, consumed by Resource ID, owned by `terraform-azurerm-stream-analytics-job`.
- 🔴 The job's **transformation query**, which is what writes `INTO` this output by name. It lives on the job
  resource, is a string as far as Terraform is concerned, and is not read here — so a rename here breaks it
  silently.
- The **Cosmos DB account, SQL database and container**, owned by `terraform-azurerm-cosmosdb-account`, whose
  `sql_database_ids` map supplies this module's `cosmosdb_sql_database_id`. Nothing here creates any of them.
- 🔴 The **container's own partition key path**, and whether it agrees with the field named in
  `partition_key`. Nothing compares the two; a disagreement is a run-time failure.
- 🔴 The **Cosmos DB data-plane role assignment** the job's identity needs under `Msi`. That is a
  *data-plane* assignment on the account, distinct from Azure RBAC's control plane, and it is not created by
  `terraform-azurerm-role-assignments`. Nothing here can see whether it was made.
- The **account key**, which should be read from `terraform-azurerm-key-vault` at plan time — though unlike a
  mode choice it cannot be avoided.
- The **Synapse output**, owned by `terraform-azurerm-stream-analytics-output-synapse` — the sibling authored
  alongside this one, which takes the job by NAME rather than by ID and offers no authentication mode at all.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `stream_analytics_job_id` | `string` | `terraform-azurerm-stream-analytics-job` output `id` |
| `cosmosdb_sql_database_id` | `string` | `terraform-azurerm-cosmosdb-account` output `sql_database_ids["<key>"]` |
| `cosmosdb_account_key` | `string` (sensitive) | a Key Vault secret — **required, not omittable** |

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Microsoft.StreamAnalytics/streamingJobs/outputs/write`**, **`.../read`** and **`.../delete`** on the
  target job. A custom role scoped to the job is enough; **Contributor** is broader than necessary.
- **Nothing on the Cosmos DB account is required by the caller** to create this record. The output is a
  declaration on the job.
- 🔴 **For the JOB's identity under `Msi`: a Cosmos DB DATA-PLANE role assignment on the account.** That is a
  separate assignment from the control-plane RBAC every other module in this suite deals with, it is not
  created by any `azurerm` role-assignment resource, and without it the job authenticates and writes nothing.
- ⚠️ **Reading the account key from Key Vault requires the caller to be able to read that secret.** That is a
  Key Vault permission, not an Azure RBAC role on Cosmos DB, and it is what makes plan access credential
  access here.

> 🔒 **Plan access IS credential access on this resource**, unavoidably. The account key is required, so it is
> in state for every configuration — and a Cosmos DB key is **account-wide**, not scoped to this database or
> this container, with no Azure role narrowing it. Settle that before granting plan rights.

## Azure Prerequisites

- An existing **Stream Analytics job**.
- An existing **Cosmos DB account, SQL database and container**, with a firewall that admits the job.
- For `Msi` (this module's default): the job's **managed identity** enabled, **and** a Cosmos DB data-plane
  role assignment for it on the account.
- A **transformation query on the job that writes INTO this output by name**.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID of the output record | review |
| `name` | Name the query writes INTO | **the transformation query** |
| `stream_analytics_job_id` | The parent job's Resource ID | RBAC scoping |
| `stream_analytics_job_subscription_id` | The job's subscription, parsed | **drift review** |
| `stream_analytics_job_resource_group_name` | The job's resource group, parsed | **drift review** |
| `cosmosdb_sql_database_id` | The database, as configured | review |
| `cosmosdb_account_name` / `cosmosdb_database_name` | All the service actually stores | **drift review** |
| `cosmosdb_account_resource_group_name` | Resource group in the CONFIGURED ID | **drift review** |
| `container_name` | Target container or pattern | review |
| `document_id` / `partition_key` | Field names in the query's output | design review |
| `authentication_mode` | Msi or ConnectionString | **security review** |
| `uses_managed_identity` | True for Msi | **security review** |
| `account_key_fingerprint` | SHA-256 of the key | **rotation review** |
| `a_secret_is_in_state_regardless_of_authentication_mode` | Constant true | **security review** |
| `supplies_a_key_it_does_not_use` | True under Msi | **security review** |
| `changing_authentication_mode_in_place_never_converges` | Constant true | **operational review** |
| `the_database_id_is_rebuilt_from_the_jobs_own_scope_on_every_read` | Constant true | design rationale |
| `database_id_will_drift_permanently` | **Computed** from the two scopes | **operational review** |
| `the_update_sends_the_database_name_and_not_the_account` | Constant true | **change planning** |
| `requires_a_data_plane_role_assignment_under_msi` | True under Msi | **security review** |
| `plan_access_is_credential_access` | Constant true | **access review** |
| `the_account_key_is_account_wide_and_no_azure_role_narrows_it` | Constant true | **security review** |
| `sensitive_redacts_the_plan_and_does_not_encrypt_state` | Constant true | **security review** |
| `a_key_rotated_outside_terraform_is_invisible` | Constant true | **drift review** |
| `every_event_inserts_a_new_document` | True when no document_id | **design review** |
| `spreads_output_across_containers_by_partition` | True for a `{partition}` pattern | design review |
| `the_partition_pairing_is_enforced_here_and_not_by_the_provider` | Constant true | design rationale |
| `nothing_here_creates_the_database_or_the_container` | Constant true | operational review |
| `importing_an_output_of_the_wrong_type_is_refused` | Constant true | import review |
| `create_refuses_an_existing_output` | Constant true | import review |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant true | design rationale |
| `all_four_timeouts_are_honoured_here` | Constant true | design rationale |
| `force_new_fields` | The two identity arguments | change planning |
| `the_id_is_built_only_from_force_new_fields` | Constant true | change planning |
| `fields_azure_returns_on_read` | Where drift is detectable at all | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant true | tagging policy |

> The account key is **never** emitted — only a SHA-256 fingerprint, wrapped in `nonsensitive()` around the
> whole expression because sensitivity in Terraform is contagious even to a digest.

## Provider gotchas

- 🔴 **`cosmosdb_account_key` is Required even when `authentication_mode` is `"Msi"`.** The provider sends it
  on every create regardless of the mode, so a secret is in state for every configuration and under `Msi` it
  is stored and never used.
- 🔴 **Changing `authentication_mode` on an existing output never converges.** The update builds its payload
  field by field and omits the mode; the read does read it back. The service keeps the create's mode, the
  read returns it into state, and the same diff is proposed forever. Replacing the output changes it.
- 🔴 **The read rebuilds `cosmosdb_sql_database_id` from the JOB's subscription and resource group.** The
  service stores only the account NAME and the database name. An account outside the job's scope therefore
  produces a state value that can never match configuration.
- 🔴 **The update sends the database name and not the account.** Re-pointing at a database on a different
  account changes the name only and leaves the output attached to the original account.
- 🔴 **`partition_key` is required when `container_name` contains `{partition}`** — documented by the
  provider, enforced by nothing in it. This module enforces it at plan.
- ⚠️ **Only `name` and `stream_analytics_job_id` are force-new**, and the Resource ID is built from exactly
  those two — so no edit can strand the state ID.
- ⚠️ **Azure never returns the account key on a read**, so a rotation on the account produces no drift.
- ✅ **All four `timeouts` fields are honoured** — unlike both reference inputs in this family.
- ✅ **The importer verifies the datasource type**, not just the ID shape.
- **The import guard is real but feature-flag-wrapped.**
- The provider will not initialize without a caller-side `features {}` block.

## Design decisions

- Per this module suite's standalone-module convention, the single keystone resource is named `this` and the
  Resource ID is emitted first.
- 🔴 **`authentication_mode` defaults to `"Msi"`, which is NOT the provider's default of
  `"ConnectionString"`.** Following this suite's secure-by-default rule, the empty call authenticates with
  the job's identity. **The module is explicit that this does not remove the secret**, because the key is
  Required either way — claiming a key-free posture here would be a protective claim that does not exist.
- 🔴 **The drift condition is COMPUTED, not merely described.** `database_id_will_drift_permanently` compares
  the subscription and resource group parsed from the two configured IDs. A constant would have been weaker:
  the failure depends entirely on the caller's own topology, and a module that can compute the answer should.
  The comparison is exact rather than case-insensitive, because Terraform's own comparison is exact and a
  casing difference produces the same permanent diff for the same reason.
- **The `{partition}` pairing is ENFORCED because it is about the configuration** and the provider documents
  it. Mirroring it offline forbids nothing the provider would have accepted. It is **placed** on
  `partition_key`, the side that is present-or-absent, because a validation condition must reference its own
  variable — which is why its message names an argument the caller may not have been editing.
- **The authentication-mode convergence failure is REPORTED, not refused.** It is a property of an existing
  resource's history rather than of the configuration, so no validation can see it.
- **The database ID is validated against an anchored pattern rejecting both the account ID above it and the
  container ID below it**, each of which is a well-formed Resource ID a looser check would accept at the
  wrong level. Both get their own message naming the specific mistake.
- 🔴 **The account key is never emitted**, and the fingerprint is wrapped in `nonsensitive()` around the whole
  expression rather than its branches, because sensitivity in Terraform is contagious even to booleans and
  digests.
- All argument, default, force-new, timeout and validation facts are confirmed against the live provider
  schema and the provider source at the pinned 4.x line — including reading the create, read, update *and*
  delete functions, which is how the omitted authentication mode and the rebuilt database ID were found.
