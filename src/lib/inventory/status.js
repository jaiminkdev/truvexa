export function getInventoryStockStatus(quantity, lowStockThreshold = 0) {
  const availableQuantity = Number(quantity || 0);
  const threshold = Number(lowStockThreshold || 0);

  if (availableQuantity <= 0) return "Out of Stock";
  if (threshold > 0 && availableQuantity <= threshold) return "Low Stock";
  return "In Stock";
}

export function isInventoryInStock(quantity) {
  return Number(quantity || 0) > 0;
}

export function isInventoryLowStock(quantity, lowStockThreshold) {
  return getInventoryStockStatus(quantity, lowStockThreshold) === "Low Stock";
}

export function formatInventoryMovementType(movement, referenceLimit = 16) {
  if (movement?.movement_type !== "manual_adjustment") {
    return String(movement?.movement_type || "").replaceAll("_", " ");
  }

  const reference = String(movement?.reference || "").trim();
  if (!reference) return "Manual";

  const visibleReference = reference.length > referenceLimit
    ? `${reference.slice(0, referenceLimit - 3).trimEnd()}...`
    : reference;

  return { label: `Manual (${visibleReference})`, fullLabel: `Manual (${reference})` };
}

export function getInventoryStockSummary(balances = []) {
  const activeProductBalances = balances.filter(row => row.products?.status === "active");
  const totalStockUnits = activeProductBalances.reduce(
    (total, row) => total + Number(row.quantity || 0),
    0
  );

  return {
    totalStockUnits,
    inStockProducts: activeProductBalances.filter(row => isInventoryInStock(row.quantity)).length,
    outOfStockProducts: activeProductBalances.filter(row => Number(row.quantity || 0) <= 0).length,
    lowStockProducts: activeProductBalances.filter(
      row => isInventoryLowStock(row.quantity, row.products?.low_stock_threshold)
    ).length
  };
}

export function getInventoryLowStockProducts(balances = []) {
  return balances
    .filter(row =>
      row.products?.status === "active"
      && isInventoryLowStock(row.quantity, row.products.low_stock_threshold)
    )
    .map(row => ({
      productId: row.product_id,
      name: row.products.name,
      sku: row.products.sku,
      quantity: Number(row.quantity),
      threshold: Number(row.products.low_stock_threshold)
    }))
    .sort((left, right) => left.quantity - right.quantity || left.name.localeCompare(right.name));
}
