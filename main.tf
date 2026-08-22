###############################################################################
# One Cosmos DB SQL API output on an existing Stream Analytics job.
#
#   The keystone is named `this` per this module suite's standalone-module
#   convention. There are no child records: an output is a leaf on the job.
#
#   Every optional field is passed through as-is. The provider treats a null
#   `document_id` or `partition_key` as "not set", which is the behaviour the
#   variables document, so no null guard is needed here.
###############################################################################

resource "azurerm_stream_analytics_output_cosmosdb" "this" {
  name                     = var.name
  stream_analytics_job_id  = var.stream_analytics_job_id
  cosmosdb_sql_database_id = var.cosmosdb_sql_database_id
  cosmosdb_account_key     = var.cosmosdb_account_key
  container_name           = var.container_name

  document_id   = var.document_id
  partition_key = var.partition_key

  authentication_mode = var.authentication_mode

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
