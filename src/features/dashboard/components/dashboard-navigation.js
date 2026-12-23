"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  BarChart3,
  Boxes,
  FileText,
  LayoutDashboard,
  Package,
  Receipt,
  RefreshCw,
  Settings,
  ShoppingCart,
  Truck,
  Users,
  Wallet
} from "lucide-react";

const navigation = [
  { label: "Dashboard", href: "/dashboard", permission: "dashboard.view", Icon: LayoutDashboard },
  { label: "Products", href: "/products", permission: "products.view", Icon: Package },
  { label: "Inventory", href: "/inventory", permission: "inventory.view", Icon: Boxes },
  { label: "Customers", href: "/customers", permission: "customers.view", Icon: Users },
  { label: "Suppliers", href: "/suppliers", permission: "suppliers.view", Icon: Truck },
  { label: "Purchases", href: "/purchases", permission: "purchases.view", Icon: ShoppingCart },
  { label: "Sales & Orders", href: "/sales", permission: "sales.view", Icon: Receipt },
  { label: "Payments", href: "/payments", permission: "payments.view", Icon: Wallet },
  { label: "Invoices", href: "/invoices", permission: "invoices.view", Icon: FileText },
  { label: "Returns", href: "/returns", permission: "sales.view", Icon: RefreshCw },
  { label: "Dispatch", href: "/dispatch", permission: "dispatch.view", Icon: Truck },
  { label: "Reports", href: "/reports", permission: "reports.view", Icon: BarChart3 },
  { label: "Settings", href: "/settings", permission: "settings.view", Icon: Settings }
];

export function DashboardNavigation({ mobile = false, allowedPermissions = [] }) {
  const pathname = usePathname();

  return (
    <nav
      aria-label={mobile ? "Mobile workspace navigation" : "Workspace navigation"}
      className={mobile ? "mobile-nav lg:hidden" : "flex-1 space-y-1 overflow-y-auto px-3 pb-4"}
    >
      {navigation.filter(({ permission }) => !permission || allowedPermissions.includes(permission)).map(({ label, href, Icon }) => {
        const active = pathname === href || (href !== "/dashboard" && pathname.startsWith(`${href}/`));

        return (
          <Link
            key={href}
            href={href}
            aria-current={active ? "page" : undefined}
            className="nav-link"
          >
            <Icon aria-hidden="true" size={18} strokeWidth={1.8} />
            <span>{label}</span>
          </Link>
        );
      })}
    </nav>
  );
}
