export function getRoleDisplayName(role) {
  if (role?.key === "owner") return "Master Admin";
  return role?.name || "Member";
}
