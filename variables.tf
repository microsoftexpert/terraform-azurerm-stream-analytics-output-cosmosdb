###############################################################################
# azurerm_stream_analytics_output_cosmosdb
#
#   Writes a Stream Analytics job's results into an Azure Cosmos DB SQL API
#   container.
#
#   SIX FACTS THAT DECIDE HOW THIS MODULE IS WRITTEN. Each was confirmed
#   against the pinned 4.x provider schema and this resource's source.
#
#   1. THE ACCOUNT KEY IS REQUIRED EVEN UNDER MANAGED IDENTITY.
#      `cosmosdb_account_key` is Required and Sensitive, while
#      `authentication_mode` offers "Msi". The provider sends the key on every
#      create regardless of the mode, so A SECRET IS IN STATE FOR EVERY
#      CONFIGURATION and no module can offer a key-free shape. This module
#      still defaults the mode to "Msi" -- against the provider's
#      "ConnectionString" -- because that is what the service authenticates
#      with; under "Msi" the stored key is simply never used.
#
#   2. CHANGING `authentication_mode` IN PLACE NEVER CONVERGES. The update
#      function builds its payload field by field and OMITS the authentication
#      mode, while the read DOES read it back. The service therefore keeps
#      whatever mode the create set, the read returns that mode into state, and
#      the configured value is proposed again on every subsequent plan. Only
#      replacing the output actually changes it.
#
#   3. THE READ REBUILDS `cosmosdb_sql_database_id` FROM THE JOB'S OWN
#      SUBSCRIPTION AND RESOURCE GROUP. The service stores only the account
#      NAME and the database name; the provider synthesises the rest of the
#      Resource ID from the Stream Analytics job's identifiers. A Cosmos DB
#      account in a different resource group or subscription from the job --
#      which is entirely legal -- therefore produces a value in state that
#      never matches the configured one.
#
#   4. THE UPDATE ALSO OMITS THE ACCOUNT. Only the database NAME is sent, so
#      re-pointing this output at a database on a DIFFERENT Cosmos DB account
#      changes the database name and leaves the account where it was.
#
#   5. `partition_key` IS REQUIRED WHEN `container_name` CONTAINS THE
#      `{partition}` TOKEN. The provider DOCUMENTS that requirement and
#      enforces nothing, so this module mirrors it at plan time.
#
#   6. THIS RESOURCE SUPPORTS NO AZURE RESOURCE TAGS and no `location`.
#      Confirmed field by field against the pinned schema. Tag the Stream
#      Analytics job instead. The universal tail is `timeouts` only.
###############################################################################

variable "name" {
  description = <<-EOT
    Name of the output, unique within the Stream Analytics job. REQUIRED and FORCE-NEW.

    This is the name the job's transformation query writes INTO, so renaming it here breaks the query clause
    that referenced the old name. The query lives on the job resource and is not managed here, so nothing in
    Terraform connects the two -- a rename plans and applies cleanly and the job stops delivering results.

    The provider checks only that the value is not empty. It becomes the last segment of the Resource ID.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or whitespace -- this mirrors the provider's own check, which is the only one it applies to this field."
  }

  validation {
    condition     = var.name == trimspace(var.name)
    error_message = "name has leading or trailing whitespace. The provider does not trim it, and the value becomes both the Resource ID's last segment and the identifier the job's query must write INTO."
  }

  validation {
    condition     = !can(regex("/", var.name))
    error_message = "name contains a forward slash, which cannot appear in a single Resource ID segment. The provider applies no check of its own here, so this module rejects only the shape that is certainly wrong."
  }
}

variable "stream_analytics_job_id" {
  description = <<-EOT
    Resource ID of the existing Stream Analytics job this output belongs to. REQUIRED and FORCE-NEW.

    THIS RESOURCE TAKES THE JOB'S ID, NOT ITS NAME. Several of its siblings take a name plus a separate
    `resource_group_name` instead -- the Synapse output next door is one of them -- so the two forms coexist
    inside one family and a configuration moved between them has to be reshaped rather than re-pointed.

    The provider validates the shape with a Streaming Job ID parser. The subscription and resource group in
    this ID are also what the provider later uses to rebuild `cosmosdb_sql_database_id` on every read, which
    is why an account in a different resource group drifts permanently -- see that argument.

    Nothing here verifies that the job exists.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.stream_analytics_job_id)) > 0
    error_message = "stream_analytics_job_id must not be empty or whitespace."
  }

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]StreamAnalytics/streamingJobs/[^/]+$", var.stream_analytics_job_id))
    error_message = "stream_analytics_job_id must be a Streaming Job Resource ID, anchored at both ends: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.StreamAnalytics/streamingJobs/<job>. Pass the stream-analytics-job module's `id` output. The anchoring matters because a child record's ID extends this same path, so an unanchored check would accept an output or an input ID at entirely the wrong scope."
  }

  validation {
    condition     = !can(regex("/streamingJobs/[^/]+/(outputs|inputs|functions|transformations)/", var.stream_analytics_job_id))
    error_message = "stream_analytics_job_id is the ID of a CHILD RECORD on a job, not of the job itself. Pass the job's own `id` -- for example module.job.id, not the id of another output."
  }
}

variable "cosmosdb_sql_database_id" {
  description = <<-EOT
    Resource ID of the target Cosmos DB SQL API database. REQUIRED.

    NOT FORCE-NEW, and that matters more than it looks. The provider parses this ID and sends only two pieces
    of it to the service: the ACCOUNT NAME and the DATABASE NAME. Everything else -- the subscription, the
    resource group, the provider namespace -- is discarded.

    THE READ THEN REBUILDS THE WHOLE ID FROM THE STREAM ANALYTICS JOB'S OWN SUBSCRIPTION AND RESOURCE GROUP,
    because those are the only ones it has. If the Cosmos DB account lives in a different resource group or a
    different subscription from the job -- which is entirely legal, and common -- the ID written to state
    names a resource that may not exist, and it will never match the value configured here. The result is a
    diff on this field on every plan, forever, that applying does not resolve.

    THE UPDATE SENDS THE DATABASE NAME AND NOT THE ACCOUNT. Re-pointing an existing output at a database on a
    DIFFERENT account therefore changes the database name only, leaving the output attached to the original
    account under the new database's name.

    Nothing here creates the database or the container, and nothing checks that either exists.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.cosmosdb_sql_database_id)) > 0
    error_message = "cosmosdb_sql_database_id must not be empty or whitespace."
  }

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]DocumentDB/databaseAccounts/[^/]+/sqlDatabases/[^/]+$", var.cosmosdb_sql_database_id))
    error_message = "cosmosdb_sql_database_id must be a Cosmos DB SQL DATABASE Resource ID, anchored at both ends: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.DocumentDB/databaseAccounts/<account>/sqlDatabases/<database>. Pass the cosmosdb-account module's `sql_database_ids[\"<key>\"]`. Anchoring rejects both the account ID above it and the container ID below it, each of which is a well-formed Resource ID that a looser check would accept at the wrong level."
  }

  validation {
    condition     = !can(regex("/sqlDatabases/[^/]+/containers/", var.cosmosdb_sql_database_id))
    error_message = "cosmosdb_sql_database_id is a CONTAINER Resource ID, one level too deep. This field takes the DATABASE ID and the container is named separately in `container_name` -- pass sql_database_ids rather than sql_container_ids."
  }

  validation {
    condition     = !can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]DocumentDB/databaseAccounts/[^/]+$", var.cosmosdb_sql_database_id))
    error_message = "cosmosdb_sql_database_id is an ACCOUNT Resource ID, one level too shallow. This field takes the SQL DATABASE ID -- pass the cosmosdb-account module's `sql_database_ids[\"<key>\"]`, not its `id`."
  }
}

variable "cosmosdb_account_key" {
  description = <<-EOT
    Access key for the Cosmos DB account. REQUIRED and sensitive.

    REQUIRED EVEN WHEN `authentication_mode` IS "Msi". The provider marks it Required and sends it on every
    create regardless of the mode, so THERE IS NO CONFIGURATION OF THIS MODULE THAT KEEPS A SECRET OUT OF
    STATE. This suite's secure-by-default rule has nothing to work with on this field: there is no empty call
    to make safe, so the module says so plainly and emits the posture rather than implying a choice exists.

    Under "Msi" the stored key is never used to authenticate. It is still in state, still readable by anyone
    who can read the state, and still worth rotating on the same schedule as any other live credential.

    `sensitive = true` REDACTS PLAN OUTPUT AND DOES NOT ENCRYPT STATE. Provision this out of band, read it
    from a Key Vault secret at plan time, and keep the state in an encrypted, access-controlled backend that
    is never a local file in a repository.

    A COSMOS DB ACCOUNT KEY IS ACCOUNT-WIDE. It is not scoped to this database or this container, and no
    Azure role narrows it -- a read-write key can drop every container on the account. Prefer the read-write
    key only because the job must write; there is no narrower key to choose.

    AZURE NEVER RETURNS IT ON A READ, so a key rotated on the account produces no drift, no plan and no error
    -- the job simply stops writing.
  EOT
  type        = string
  sensitive   = true

  validation {
    condition     = length(trimspace(var.cosmosdb_account_key)) > 0
    error_message = "cosmosdb_account_key must not be empty or whitespace -- this mirrors the provider's own check, which is the only one it applies to this field."
  }

  validation {
    condition     = var.cosmosdb_account_key == trimspace(var.cosmosdb_account_key)
    error_message = "cosmosdb_account_key has leading or trailing whitespace, which is almost always a paste artifact. The provider does not trim it and Azure will not accept it, so the job would fail to authenticate with no apply-time error at all."
  }

  validation {
    condition     = !can(regex("AccountEndpoint=|AccountKey=", var.cosmosdb_account_key))
    error_message = "cosmosdb_account_key looks like a full connection string. This field takes the KEY alone -- the portion after `AccountKey=` -- not the `AccountEndpoint=...;AccountKey=...` pair. The provider applies no check of its own here, so this module rejects only the shape that is certainly wrong."
  }
}

variable "container_name" {
  description = <<-EOT
    Name of the target container within that database. REQUIRED.

    IT MAY BE A PATTERN RATHER THAN A LITERAL NAME. A `{partition}` token in this value spreads output across
    several containers, one per partition value -- and when it is present the service requires
    `partition_key` to be set as well. The provider documents that pairing and enforces nothing; this module
    mirrors it, and the check is placed on `partition_key` because a validation condition has to reference
    its own variable.

    NOTHING HERE CREATES THE CONTAINER, and nothing checks that it exists or that its own partition key path
    agrees with the field named in `partition_key`. A mismatch is a run-time failure, not an apply-time one.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.container_name)) > 0
    error_message = "container_name must not be empty or whitespace -- this mirrors the provider's own check."
  }

  validation {
    condition     = var.container_name == trimspace(var.container_name)
    error_message = "container_name has leading or trailing whitespace. The provider does not trim it, and the value is sent to the service exactly as written."
  }
}

variable "document_id" {
  description = <<-EOT
    Name of the field in the job's output events that holds the document ID. OPTIONAL, and null by default.

    THIS IS A FIELD NAME, NOT AN ID VALUE. It names the column in the query's output whose value becomes each
    document's primary key, which is what makes an insert-or-update possible: two events carrying the same
    value in this field update one document rather than creating two.

    OMIT IT AND EVERY EVENT INSERTS A NEW DOCUMENT. That is the default and it is often what a caller wants;
    it is worth stating because the failure mode is duplicate documents rather than an error.

    The provider checks only that the value is not empty when set.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.document_id == null ? true : length(trimspace(var.document_id)) > 0
    error_message = "document_id must not be empty or whitespace -- this mirrors the provider's own check. To configure no document ID field at all, OMIT the argument (or pass null) rather than passing an empty string."
  }
}

variable "partition_key" {
  description = <<-EOT
    Name of the field in the job's output events used to partition output across containers. OPTIONAL, and
    null by default.

    REQUIRED WHENEVER `container_name` CONTAINS THE `{partition}` TOKEN. The provider documents that pairing
    in its own argument reference and applies no check for it, so this module enforces it at `terraform
    validate` -- which forbids nothing the provider would have accepted, and turns a run-time misconfiguration
    into a parse-time error.

    THE CHECK IS PLACED HERE RATHER THAN ON `container_name` because a validation condition must reference
    its own variable, and this is the side that is present-or-absent. That is why the message names an
    argument the caller may not have been editing.

    THIS IS A FIELD NAME IN THE QUERY'S OUTPUT, not the container's own partition key path. Nothing here
    compares the two, and a disagreement between them is a run-time failure.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.partition_key == null ? true : length(trimspace(var.partition_key)) > 0
    error_message = "partition_key must not be empty or whitespace -- this mirrors the provider's own check. To configure no partition key at all, OMIT the argument (or pass null) rather than passing an empty string."
  }

  validation {
    condition     = !can(regex("[{]partition[}]", var.container_name)) || var.partition_key != null
    error_message = "container_name contains the {partition} token, which REQUIRES partition_key to be set. The provider documents this pairing in its argument reference and enforces nothing, so the combination would otherwise apply cleanly and fail when the job runs."
  }
}

variable "authentication_mode" {
  description = <<-EOT
    How the job authenticates to the Cosmos DB account. OPTIONAL, defaulting to "Msi".

    THE MODULE'S DEFAULT IS NOT THE PROVIDER'S. The provider defaults this to "ConnectionString". This module
    defaults to "Msi" so that the empty call authenticates with the job's managed identity -- but note that
    THE ACCOUNT KEY IS REQUIRED EITHER WAY, so this choice changes what the service authenticates with and
    does not remove the secret from state.

    "Msi" uses the JOB's managed identity, which the job resource must have enabled, and which must hold a
    Cosmos DB data-plane role assignment on the account. That is a separate assignment from Azure RBAC's
    control plane, and nothing in this module can see whether it was made.

    CHANGING THIS VALUE ON AN EXISTING OUTPUT NEVER CONVERGES. The provider's update function builds its
    payload field by field and omits the authentication mode entirely, while its read does read the mode back
    from the service. So the service keeps the mode the create set, the read returns that mode into state,
    and the value configured here is proposed again on the next plan and every plan after it. Applying does
    not resolve it. Replacing the output does, because a create sends the field.

    The provider accepts exactly two values here, case-sensitively.
  EOT
  type        = string
  default     = "Msi"

  validation {
    condition     = contains(["ConnectionString", "Msi"], var.authentication_mode)
    error_message = "authentication_mode must be exactly \"ConnectionString\" or \"Msi\", case-sensitively -- this mirrors the provider's own list. Note this module defaults to \"Msi\" rather than the provider's \"ConnectionString\"."
  }

  validation {
    condition     = contains(["ConnectionString", "Msi"], var.authentication_mode) || !contains(["connectionstring", "msi"], lower(trimspace(var.authentication_mode)))
    error_message = "authentication_mode differs from a legal value only by case or surrounding whitespace. The provider compares these case-sensitively, so \"msi\" is rejected where \"Msi\" is accepted."
  }
}

###############################################################################
# Universal tail
#   azurerm_stream_analytics_output_cosmosdb exposes NO `tags` argument in the
#   pinned 4.x schema -- confirmed field by field against it -- so the tail is
#   `timeouts` only. Tag the Stream Analytics job instead. There is no
#   `location`: the output is a child record of the job.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts as Go duration strings such as "30m" or "1h30m". Leave null for the
    provider defaults, which on this resource are create 30m, read 5m, update 30m and delete 30m.

    ALL FOUR ARE HONOURED HERE, because this resource declares each operation as its own function with its
    own deadline. That is worth stating because two resources in this family do not: both reference inputs
    route their read and delete through the create/update helper, leaving those two settings inert.

    A key not declared in this object type is silently DISCARDED by Terraform's type conversion rather than
    reported, so a misspelled key produces no error and no timeout. Check the spelling.

    NONE OF THESE OPERATIONS CONNECTS TO COSMOS DB or writes a document, so none is long in practice -- the
    defaults are headroom rather than an expectation.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
