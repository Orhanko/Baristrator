class InventoryBatchApplyResult {
  final Set<String> succeededItemIds;
  final Map<String, String> failures;

  const InventoryBatchApplyResult({
    required this.succeededItemIds,
    required this.failures,
  });

  bool get hasFailures => failures.isNotEmpty;
}

