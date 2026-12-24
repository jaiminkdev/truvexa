export function getInventoryStockStatus(quantity) {
  return Number(quantity || 0) === 0 ? "Out of Stock" : "In Stock";
}

export function isInventoryInStock(quantity) {
  return getInventoryStockStatus(quantity) === "In Stock";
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
    outOfStockProducts: activeProductBalances.filter(row => Number(row.quantity || 0) === 0).length
  };
}
