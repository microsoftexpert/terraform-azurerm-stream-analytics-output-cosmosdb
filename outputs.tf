###############################################################################
# Outputs
#
#   The Resource ID first, then the name, then the destination, then the facts
#   a reader cannot see in the plan.
#
#   THE ACCOUNT KEY IS NEVER EMITTED. It is already in this module's state;
#   re-emitting it would copy it into every consuming configuration's state as
#   well, for no benefit. A SHA-256 fingerprint is emitted instead, which
#   confirms WHICH key is deployed without disclosing it.
###############################################################################

locals {
  # Both IDs are validated against anchored patterns, so these indices are safe.
  #   /subscriptions/<2>/resourceGroups/<4>/providers/<5>/<6>/<7>/<8>/<9>
  job_parts = split("/", var.stream_analytics_job_id)
  db_parts  = split("/", var.cosmosdb_sql_database_id)

  job_subscription_id     = local.job_parts[2]
  job_resource_group_name = local.job_parts[4]

  db_subscription_id     = local.db_parts[2]
  db_resource_group_name = local.db_parts[4]

  cosmosdb_account_name  = local.db_parts[8]
  cosmosdb_database_name = local.db_parts[10]

  # The read rebuilds the database ID using the JOB's subscription and resource
  # group, so state can only ever match configuration when both agree.
  database_id_agrees_with_job_scope = (
    local.db_subscription_id == local.job_subscription_id &&
    local.db_resource_group_name == local.job_resource_group_name
  )
}

output "id" {
  description = "Resource ID of the Cosmos DB output record on the Stream Analytics job. Note this identifies the OUTPUT on the job, not the Cosmos DB database, which has its own Resource ID under Microsoft.DocumentDB."
  value       = azurerm_stream_analytics_output_cosmosdb.this.id
}

output "name" {
  description = "Name of the output. THIS IS THE IDENTIFIER THE JOB'S TRANSFORMATION QUERY WRITES INTO -- the query matches it by string and is not managed here, so a rename applies cleanly and silently stops the query delivering results."
  value       = azurerm_stream_analytics_output_cosmosdb.this.name
}

output "stream_analytics_job_id" {
  description = "Resource ID of the parent Stream Analytics job. Use this as the scope when granting the least-privilege permissions needed to manage this output."
  value       = azurerm_stream_analytics_output_cosmosdb.this.stream_analytics_job_id
}

output "stream_analytics_job_subscription_id" {
  description = "Subscription the parent job lives in, parsed from its Resource ID. Emitted because the provider reuses this value when it rebuilds the database ID on every read."
  value       = local.job_subscription_id
}

output "stream_analytics_job_resource_group_name" {
  description = "Resource group the parent job lives in, parsed from its Resource ID. Emitted for the same reason as the subscription above -- the provider reuses it when rebuilding the database ID."
  value       = local.job_resource_group_name
}

output "cosmosdb_sql_database_id" {
  description = "Resource ID of the target Cosmos DB SQL database, as configured. Compare it with the read-back value if a plan keeps proposing a change to this field."
  value       = azurerm_stream_analytics_output_cosmosdb.this.cosmosdb_sql_database_id
}

output "cosmosdb_account_name" {
  description = "Name of the Cosmos DB account, parsed from the database ID. This name is ALL the service actually stores of that ID -- everything else in it is discarded on write and re-synthesised on read."
  value       = local.cosmosdb_account_name
}

output "cosmosdb_database_name" {
  description = "Name of the SQL database, parsed from the database ID. Together with the account name it is the whole of what the service records."
  value       = local.cosmosdb_database_name
}

output "cosmosdb_account_resource_group_name" {
  description = "Resource group named in the CONFIGURED database ID. Compare it with stream_analytics_job_resource_group_name: the provider rebuilds the ID from the JOB's resource group, so a difference here is a permanent diff."
  value       = local.db_resource_group_name
}

output "container_name" {
  description = "Target container, or the container-name PATTERN if it carries a {partition} token."
  value       = azurerm_stream_analytics_output_cosmosdb.this.container_name
}

output "document_id" {
  description = "Field in the job's output events used as each document's primary key, or null. This is a FIELD NAME, not an ID value."
  value       = azurerm_stream_analytics_output_cosmosdb.this.document_id
}

output "partition_key" {
  description = "Field in the job's output events used to partition output across containers, or null."
  value       = azurerm_stream_analytics_output_cosmosdb.this.partition_key
}

output "authentication_mode" {
  description = "How the job authenticates to Cosmos DB, as configured here. The module defaults this to \"Msi\"; the PROVIDER defaults it to \"ConnectionString\"."
  value       = azurerm_stream_analytics_output_cosmosdb.this.authentication_mode
}

output "uses_managed_identity" {
  description = "True when the job authenticates with its own managed identity rather than the account key. Note the key is stored either way -- see a_secret_is_in_state_regardless_of_authentication_mode."
  value       = azurerm_stream_analytics_output_cosmosdb.this.authentication_mode == "Msi"
}

output "account_key_fingerprint" {
  description = "SHA-256 of the configured account key. Emitted so a reviewer can confirm WHICH key is deployed, and see that a rotation actually landed, without the key itself entering any consuming configuration's state. It is not a secret, but it VERIFIES one -- it confirms a guessed value -- so treat it as low-sensitivity metadata rather than something to publish."
  value       = nonsensitive(sha256(var.cosmosdb_account_key))
}

###############################################################################
# Posture: facts that are consequential, invisible in state, and inferable
# from nothing else in the plan.
###############################################################################

output "a_secret_is_in_state_regardless_of_authentication_mode" {
  description = "Constant true. The provider marks cosmosdb_account_key REQUIRED and sends it on every create whatever the authentication mode is, so no configuration of this module keeps a secret out of state. This suite's secure-by-default rule has no empty call to make safe here, and the module states that rather than implying a key-free shape exists."
  value       = true
}

output "supplies_a_key_it_does_not_use" {
  description = "True when authentication_mode is \"Msi\": the account key is required, stored in state and never used to authenticate. It remains a live credential and should be rotated like one."
  value       = azurerm_stream_analytics_output_cosmosdb.this.authentication_mode == "Msi"
}

output "changing_authentication_mode_in_place_never_converges" {
  description = "Constant true. The provider's update builds its payload field by field and omits the authentication mode, while its read DOES read the mode back from the service. So an edit to this field is sent as nothing, the service keeps the mode the create set, the read returns that mode into state, and the same diff is proposed on the next plan and every plan after it. Applying does not resolve it; replacing the output does, because a create sends the field."
  value       = true
}

output "the_database_id_is_rebuilt_from_the_jobs_own_scope_on_every_read" {
  description = "Constant true. The service stores only the Cosmos DB ACCOUNT NAME and the DATABASE NAME. On read the provider synthesises a full Resource ID around them using the STREAM ANALYTICS JOB's subscription and resource group, because those are the only ones it has."
  value       = true
}

output "database_id_will_drift_permanently" {
  description = "True when the configured Cosmos DB account is NOT in the same subscription and resource group as the Stream Analytics job. Because the read rebuilds the database ID from the job's own scope, state will record an ID that names a different resource group than the one configured here, the two will never match, and cosmosdb_sql_database_id will show a diff on every plan that applying does not resolve. The comparison is exact, so a difference in CASING alone also triggers it -- which is the same drift for the same reason."
  value       = !local.database_id_agrees_with_job_scope
}

output "the_update_sends_the_database_name_and_not_the_account" {
  description = "Constant true. Re-pointing an existing output at a database on a DIFFERENT Cosmos DB account updates the database name only and leaves the output attached to the original account. Replace the output rather than editing it when the account changes."
  value       = true
}

output "requires_a_data_plane_role_assignment_under_msi" {
  description = "True when authentication_mode is \"Msi\". The job's identity needs a Cosmos DB DATA-PLANE role assignment on the account, which is a different assignment from Azure RBAC's control plane and is not created by any azurerm role-assignment module. Nothing here can see whether it was made, and without it the job authenticates and then writes nothing."
  value       = azurerm_stream_analytics_output_cosmosdb.this.authentication_mode == "Msi"
}

output "plan_access_is_credential_access" {
  description = "Constant true. The account key is required for every configuration, so whoever can read this state can read an account-wide Cosmos DB key. Settle who holds plan rights before granting them."
  value       = true
}

output "the_account_key_is_account_wide_and_no_azure_role_narrows_it" {
  description = "Constant true. A Cosmos DB access key authorises the whole account, not this database or this container, and no Azure RBAC role reduces its reach -- a read-write key can drop every container on the account. There is no narrower key to choose, so the control is who can read the state."
  value       = true
}

output "sensitive_redacts_the_plan_and_does_not_encrypt_state" {
  description = "Constant true, and stated because implying otherwise is worse than not marking the value at all. The account key sits in the state file in clear. The control that matters is an encrypted, access-controlled backend that is never a local file in a repository."
  value       = true
}

output "a_key_rotated_outside_terraform_is_invisible" {
  description = "Constant true. Azure never returns the account key on a read, so rotating it on the account produces no drift, no plan and no error. The first symptom is the job silently failing to write."
  value       = true
}

output "every_event_inserts_a_new_document" {
  description = "True when no document_id is configured. Without a document ID field there is no key to match on, so two events carrying the same logical identity become two documents rather than one update. This produces duplicates, not an error."
  value       = azurerm_stream_analytics_output_cosmosdb.this.document_id == null
}

output "spreads_output_across_containers_by_partition" {
  description = "True when container_name carries a {partition} token, meaning output is written across several containers, one per partition value, rather than into a single named container."
  value       = can(regex("[{]partition[}]", var.container_name))
}

output "the_partition_pairing_is_enforced_here_and_not_by_the_provider" {
  description = "Constant true. The provider DOCUMENTS that partition_key is required when container_name contains {partition} and applies no check for it, so the combination would otherwise apply cleanly and fail when the job runs. This module rejects it at plan, which forbids nothing the provider would have accepted."
  value       = true
}

output "nothing_here_creates_the_database_or_the_container" {
  description = "Constant true. This module declares a destination on a job. It does not create the Cosmos DB account, database or container, does not check that any of them exists, and does not compare the container's own partition key path with the field named in partition_key."
  value       = true
}

output "importing_an_output_of_the_wrong_type_is_refused" {
  description = "Constant true. The importer reads the record and rejects it unless the datasource really is a Cosmos DB output, so pointing this at a blob or Service Bus output fails with a type error. Worth stating because not every resource in this family checks: the IoT Hub and event hub V1 stream inputs accept any output ID of the right shape and then never converge."
  value       = true
}

output "create_refuses_an_existing_output" {
  description = "Constant true by default. The create reads the record first and returns a requires-import error if one already exists, rather than overwriting it."
  value       = true
}

output "the_import_guard_can_be_disabled_by_a_provider_feature" {
  description = "Constant true. That guard is wrapped in a provider feature flag the CALLER configures in its own features block, and a module cannot see or override it. With the flag set, a create silently overwrites an existing output instead of refusing -- so the absence of an import error is not evidence that no output was there."
  value       = true
}

output "all_four_timeouts_are_honoured_here" {
  description = "Constant true. Each operation declares its own deadline. Worth stating because two resources in this family do not: both reference inputs route their read and delete through the create/update helper, leaving those settings inert."
  value       = true
}

output "force_new_fields" {
  description = "Arguments whose change REPLACES this output rather than updating it. Both are declared explicitly on the resource -- none is inherited from a shared schema helper, so a search of the resource file finds the complete set. Note what is NOT here: cosmosdb_sql_database_id is updatable, which is why the account-omitting update above matters."
  value       = ["name", "stream_analytics_job_id"]
}

output "the_id_is_built_only_from_force_new_fields" {
  description = "Constant true, and a clean result rather than a warning. This record's Resource ID is derived from the job ID and the output name, and both are force-new -- so no edit can make the provider compute an ID that differs from the one in state. Where that is not true of a resource, an edit writes a second record and the plan never converges."
  value       = true
}

output "fields_azure_returns_on_read" {
  description = "Fields the provider reads back from the service, and therefore the only ones where drift is detectable at all. The account key is absent because Azure never returns it. The database ID is absent as a stored value because the service keeps only the account and database NAMES -- what is read back is a reconstruction."
  value       = ["container_name", "document_id", "partition_key", "authentication_mode", "cosmosdb account name", "cosmosdb database name"]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Constant true. The pinned schema exposes no tags argument on this resource, confirmed field by field. Apply tagging policy to the Stream Analytics job instead."
  value       = true
}
