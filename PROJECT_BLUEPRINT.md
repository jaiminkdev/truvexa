Truvexa — Project Blueprint
Document purpose: Master product requirements, technical architecture, business rules, implementation roadmap, and development instructions for Truvexa.
Development reference: This document is the primary source of truth for all development work. Do not change approved decisions or introduce unapproved functionality.
1. Project Overview
1.1 Product Vision
Truvexa is a professional, modern, easy-to-use Business Management SaaS platform designed primarily for distributors, wholesalers, and trading companies.
Its purpose is to centralize everyday business operations:
Products and inventory
Customers and suppliers
Purchases and goods receiving
Sales and orders
Invoices and payments
Returns and dispatch
Reports
Company settings
Employees and permissions
The application must be simple, fast, professional, and suitable for everyday business operations.
1.2 Business Objectives
Provide a centralized business management system.
Give every company a private workspace.
Ensure secure multi-company data isolation.
Simplify product, inventory, purchase, and sales management.
Manage invoices, payments, and outstanding balances.
Track returns and dispatch operations.
Provide useful business reports.
Support employee management and permissions.
Establish a scalable foundation for future functionality.
1.3 Target Businesses
Distributors
Wholesale businesses
Trading companies
Businesses managing products, purchases, inventory, and sales.
Truvexa must be designed around these business workflows, not as a generic CRM or accounting application.
1.4 Confirmed Business Configuration
Setting	Decision
Initial market	India
Default currency	INR
Tax context	Indian GST
Application model	Multi-tenant SaaS
Initial company membership	One active company per user
Initial roles	Owner, Manager, Salesman
Sales approval	Not required initially
Stock deduction	At dispatch
Target audience	Distributors and trading companies
These are established product decisions, not assumptions.
2. Core Product Principles
All development must follow these principles.
2.1 Simplicity and Professionalism
Clean layouts and clear navigation.
Consistent forms, tables, and components.
Meaningful status indicators.
Clear validation and error messages.
Minimal unnecessary interactions.
2.2 Multi-Tenant Architecture
Every company must have its own private workspace.
Company A must never access Company B's business records without explicitly authorized membership.
Tenant isolation must be enforced through PostgreSQL and RLS, not frontend filtering alone.
2.3 Permission-Based Access
Initial roles:
Owner
Manager
Salesman
Permissions must be enforced server-side and at the database level.
2.4 Connected Business Operations
Modules must share consistent business records.
Examples:
Purchase receipt → Inventory increase.
Sales order → Customer relationship.
Dispatch → Inventory decrease.
Invoice → Sales transaction.
Payment → Invoice or financial document.
Return → Original sale and associated stock/financial effects.
Avoid isolated modules that do not connect to actual business workflows.
2.5 Data Accuracy
Never trust browser-submitted financial totals.
Never calculate authoritative stock balances in client-side JavaScript.
Prevent duplicate stock movements and payment processing.
Preserve transaction history.
Use atomic database transactions for operations affecting multiple records.
Keep important business logic server-side.
3. Approved Technology Stack
Area	Technology
Frontend	Next.js
Routing	Next.js App Router
UI	React
Language	JavaScript
Styling	Tailwind CSS
Components	shadcn/ui direction
Icons	Lucide
Backend	Supabase
Database	PostgreSQL
Authentication	Supabase Auth
Database security	PostgreSQL RLS
Server operations	Next.js server-side functions and Supabase
Hosting	Vercel
Version control	Git
3.1 Technology Rules
Continue using JavaScript.
Do not migrate to TypeScript without explicit approval.
Continue using Next.js App Router.
Preserve the existing Supabase SSR authentication approach.
Use Tailwind CSS and the shadcn/ui component direction.
Use Lucide icons consistently.
Do not replace Supabase.
Do not introduce microservices initially.
3.2 Architecture Pattern
Use a modular monolithic architecture:
One Next.js application.
One Supabase/PostgreSQL database.
Separate functional modules.
Shared authentication and authorization.
Shared database security.
Clear separation between UI, business logic, and data access.
Avoid unnecessary architectural complexity.
3.3 Application Layers
Layer	Responsibilities
Presentation	Pages, layouts, forms, tables, dialogs, navigation, responsive UI
Application	Business workflows, validation, permissions, server operations, transaction orchestration
Database	Tables, relationships, constraints, RLS, functions, transactions
Authentication	Registration, login, logout, recovery, sessions, protected routes
Deployment	Environment configuration, Supabase, Vercel, production monitoring
4. Approved Application Modules
The following modules constitute the approved Truvexa product scope.
4.1 Dashboard
Purpose: Provide a company-specific overview of business activity.
Planned functionality:
Business summary.
Product and inventory information.
Purchase and sales information.
Payment and dispatch information.
Relevant operational indicators.
Rule: All dashboard values must come from actual database records. Never use fake statistics.
Pending: Exact cards, charts, date filters, and KPI definitions.
4.2 Products
Purpose: Manage the company product catalogue.
Planned functionality:
Add, edit, and view products.
Product listing and details.
Product name, SKU, barcode, category, price, and images.
Search and filtering.
Company-specific product records.
Pending: Variants, units of measurement, batches, serial numbers, multiple price lists, bundles, and exact mandatory fields.
Do not introduce these without approval.
4.3 Inventory
Purpose: Manage stock quantities and inventory movements.
Planned functionality:
Current stock visibility.
Product-wise stock information.
Stock movement history.
Manual stock adjustments.
Low-stock indicators.
Inventory reporting.
Fundamental Stock Rules
Event	Stock effect
Purchase created	No increase
Purchase ordered	No increase
Purchase goods received	Increase
Sales order created	No decrease
Sales order confirmed	No physical stock decrease
Goods dispatched	Decrease
Approved customer return	Increase only when approved for restocking
Manual adjustment	Based on authorized adjustment
Every movement must:
Have a traceable source.
Belong to the correct company.
Reference the relevant product.
Prevent duplicate processing.
Pending: Warehouses, branches, reservations, and low-stock threshold rules.
4.4 Customers
Planned functionality:
Add, edit, and view customers.
Customer listing and details.
Search and filtering.
Customer selection in sales workflows.
Links to invoices and payments.
Pending: Exact fields, customer groups, credit limits, and customer-specific pricing.
4.5 Suppliers
Planned functionality:
Add, edit, and view suppliers.
Supplier listing and details.
Search and filtering.
Supplier selection in purchase workflows.
Pending: Exact fields, credit terms, and reporting requirements.
4.6 Purchases
Purpose: Manage supplier purchases and goods receiving.
Purchase Lifecycle
Draft → Ordered → Partially Received → Received
Planned functionality:
Create purchase.
Select supplier.
Add products and quantities.
Record purchase information.
Track purchase status.
Receive goods, including partial quantities.
View purchase history.
Purchase Rules
Creating a purchase must not increase stock.
Ordering a purchase must not increase stock.
Receiving goods must increase stock.
Partial receiving must be supported.
Received quantities must be traceable.
Duplicate receipt processing must not increase stock twice.
Pending: Purchase approval, purchase returns, landed costs, and supplier invoice matching.
4.7 Sales and Orders
Purpose: Manage customer orders and sales operations.
Planned functionality:
Create sales orders.
Select customers.
Add products and quantities.
Calculate totals.
Track sales status.
View order details.
Connect orders to invoices and dispatch.
Sales Lifecycle
Draft → Confirmed → Processing → Dispatched → Delivered
Additional states: Cancelled, Returned.
Sales Rules
No sales approval workflow initially.
Draft orders must not deduct stock.
Confirmed orders must not deduct physical stock.
Physical stock decreases at dispatch.
Dispatch quantities must be traceable.
Duplicate dispatch processing must not deduct stock twice.
Pending: Reservation behavior, cancellation rules, order expiry, and backorders.
4.8 Invoices
Purpose: Generate and manage customer invoices.
Confirmed scope:
Invoice creation and generation.
Invoice PDF.
Company-specific invoice numbering.
Indian GST as the initial tax context.
Invoice history.
Planned functionality:
Create invoices from relevant sales transactions.
Customer and product information.
Quantities and prices.
Tax calculations and totals.
Invoice number and PDF.
Invoice Rules
Invoice numbers must be unique within the company's numbering configuration.
Number generation must be concurrency-safe.
Financial calculations must be validated server-side.
Issued invoice information must be preserved.
Invoice records must belong to the correct company.
Pending:
Exact GST calculations.
Intra-state/inter-state treatment.
HSN/SAC requirements.
Invoice numbering format and reset period.
E-invoicing and e-way bills.
Credit notes and debit notes.
Never invent statutory or tax rules. Confirm them before implementing production calculations.
4.9 Payments
Purpose: Record and manage payments associated with business transactions.
Planned functionality:
Record payments.
Link payments to invoices or relevant documents.
Support partial payments.
Manage payment allocations.
Calculate outstanding balances.
View payment history.
Payment Rules
Outstanding balances must be derived from valid payment allocations and document amounts.
Do not use manually editable payment status values as the financial source of truth.
Pending: Payment methods, overpayments, reversals, refunds, bank reconciliation, and payment gateway integration.
4.10 Returns
Purpose: Manage customer returns and their stock/financial impact.
Planned functionality:
Create return records.
Link returns to original sales/invoices where applicable.
Record returned products and quantities.
Track return status.
Update stock when approved for restocking.
Connect returns to refund or exchange workflows.
Pending: Return eligibility, inspection, damaged stock, restocking, refunds, exchanges, and GST credit-note treatment.
Do not invent return or financial rules.
4.11 Dispatch
Purpose: Manage outgoing goods and delivery operations.
Planned functionality:
Create dispatch records.
Link dispatches to sales orders.
Record dispatched products and quantities.
Support partial dispatch.
Track delivery status.
Maintain dispatch history.
Critical Dispatch Rule
Physical stock must decrease when goods are dispatched.
The dispatch record and stock movement must be created through an atomic database operation.
Repeated requests or retries must never deduct the same quantity twice.
Pending: Courier integration, shipping rates, tracking APIs, proof of delivery, and packing slips.
4.12 Reports
Purpose: Provide useful information based on actual business records.
Planned report areas:
Business reports.
Inventory.
Purchases.
Sales.
Payments.
Dispatch.
All reports must respect company isolation and permissions, use accurate source data, and reconcile with underlying transactions.
Pending: Exact report catalogue, export formats, and scheduled reporting.
4.13 Settings
Purpose: Manage company configuration and administration.
Confirmed areas:
Company profile.
Tax settings.
Invoice numbering.
Employees.
Planned functionality:
Company information.
Currency and tax configuration.
Invoice numbering settings.
Employee management.
Role and permission management.
Settings must contain functional and relevant options, not remain a generic placeholder.
Pending: Branding, branches, warehouses, fiscal year, and notification preferences.
5. Database Architecture
5.1 Database Foundation
Supabase PostgreSQL is the primary database and source of truth.
Important business operations must not depend solely on frontend calculations.
5.2 Database Design Rules
Every company-owned record must include company_id.
Use foreign keys and appropriate constraints.
Enforce tenant isolation through RLS.
Use decimal-safe numeric types for financial values.
Use appropriate numeric types for quantities.
Use consistent timestamps.
Preserve transaction history.
Use atomic transactions for multi-record operations.
Prevent duplicate stock and payment processing.
Use company-aware unique constraints.
Enforce company ownership in database relationships.
5.3 Stage 1 Foundation Tables
The generated Stage 1 migrations establish:
Table	Purpose
profiles	Application user profiles
companies	Company/workspace records
roles	Company role definitions
permissions	Permission catalogue
role_permissions	Role-to-permission mapping
company_members	Company membership and assigned role
company_settings	Company settings
invitations	Employee invitation foundation
The repository migrations are the authority for exact columns, constraints, and policies.
5.4 Foundation Relationships
Conceptual structure:
text
auth.users
    |
    v
profiles
    |
    v
company_members
    |
    v
companies
    |
    +---- roles
    |       |
    |       v
    |   role_permissions
    |       |
    |       v
    |   permissions
    |
    +---- company_settings
    |
    +---- invitations
5.5 Planned Business Tables
These are future logical entities, not confirmed implemented tables.
Module	Planned entities
Products	products, product_categories
Inventory	stock_movements, stock_adjustments, optional inventory balances
Customers	customers
Suppliers	suppliers
Purchases	purchase_orders, purchase_order_items, purchase_receipts, purchase_receipt_items
Sales	sales_orders, sales_order_items
Invoices	invoices, invoice_items or immutable invoice snapshots
Payments	payments, payment_allocations
Returns	returns, return_items
Dispatch	dispatches, dispatch_items
Settings	Company configuration and invoice numbering records
Final table names, columns, and relationships must be agreed during implementation.
5.6 Tenant-Safe Relationships
A record belonging to Company A must never reference another company's product, customer, supplier, or business record.
Use composite foreign keys or equivalent database enforcement.
Example:
text
sales_orders
    company_id
    customer_id
The database must enforce that the referenced customer belongs to the same company.
Frontend dropdown filtering alone is insufficient.
5.7 Atomic Transaction Requirements
The following operations must be atomic:
Purchase receipt
Validate purchase and quantities.
Create receipt records.
Create stock movements.
Update received quantities and purchase status.
Commit transaction.
Dispatch
Validate order and dispatch quantities.
Create dispatch records.
Create stock deduction movements.
Update dispatched quantities and status.
Commit transaction.
If any critical operation fails, roll back the entire transaction.
Payments: Payment recording and allocation changes must remain consistent.
Invoice numbering: Concurrent invoice creation must never produce duplicate numbers.
6. Authentication and Company Onboarding
6.1 Authentication Provider
Supabase Auth is the approved authentication system.
6.2 Authentication Scope
Stage 1 includes:
Registration.
Login.
Forgot password.
Password reset.
Authentication callback.
Session handling.
Protected dashboard access.
Logout.
These flows must be tested against the actual Supabase project.
6.3 Registration Flow
text
User opens Truvexa
        |
        v
Registration
        |
        v
Enter details
        |
        v
Supabase authentication
        |
        v
Email confirmation (if enabled)
        |
        v
Authenticated user
        |
        v
Company onboarding
6.4 Company Onboarding
Users without an active company membership must complete company setup.
Expected process:
Enter company details.
Validate submitted information server-side.
Create company.
Create initial roles and permission mappings.
Create Owner membership.
Create company settings.
Redirect to protected dashboard.
Company creation must be atomic.
The Stage 1 starter uses the create_company_workspace database RPC.
6.5 Initial Membership Rule
One active company membership per user.
The membership-table architecture may support future expansion, but multiple active memberships are not part of the initial user-facing requirement.
7. Roles and Permissions
7.1 Initial Roles
Owner
Company administrator with full company access.
Responsibilities:
Manage company settings.
Manage employees.
Manage roles and permissions.
Access authorized business modules.
Control company configuration.
The company creator receives the Owner role.
Manager
Broad operational access.
The generated Stage 1 permission seed excludes:
permissions.manage
employees.manage
Do not change these permissions without explicit approval.
Salesman
Restricted sales-focused access.
The generated starter includes access to areas such as:
Dashboard
Products
Inventory
Customers
Sales
Invoices
Dispatch
Exact permitted actions are defined by the Stage 1 migration permission seed.
Do not assume access to every operation within these modules.
7.2 RBAC Architecture
text
company_members
       |
       v
roles
       |
       v
role_permissions
       |
       v
permissions
Every protected operation must verify:
Authenticated user.
Company membership.
Required permission.
7.3 Permission Enforcement
Enforce permissions through:
Frontend navigation visibility.
Page access.
Server-side action authorization.
Database RLS policies.
Database function validation where required.
Hiding a button is not security. Direct API requests and URL changes must not bypass permissions.
7.4 Future Permissions
Potential permission families:
Suppliers.
Purchases.
Payments.
Returns.
Reports.
Do not automatically grant new permissions to every role.
8. Multi-Tenant Security and RLS
This is one of the most critical parts of Truvexa.
8.1 Core Requirement
Every company must have a private workspace.
Company A must never access Company B's:
Products.
Inventory.
Customers.
Suppliers.
Purchases.
Sales.
Invoices.
Payments.
Returns.
Dispatch.
8.2 RLS Requirements
Every company-owned table must:
Have RLS enabled.
Have explicit policies.
Check active company membership.
Check permissions where appropriate.
Validate inserted and updated company_id.
Prevent unauthorized reads and writes.
Prevent cross-company record access.
8.3 Database Security Rules
Frontend filtering is not sufficient.
For example:
javascript
.eq("company_id", companyId)
The database must independently enforce tenant restrictions through RLS.
8.4 Security-Definer Functions
For functions using SECURITY DEFINER:
Set a safe fixed search_path.
Validate auth.uid().
Validate company membership.
Validate input identifiers.
Grant execution only to intended database roles.
Avoid exposing functions operating on arbitrary company IDs.
8.5 Secret Management
Never expose:
Supabase service-role keys.
Supabase secret keys.
Database passwords.
Private authentication tokens.
The browser may use the Supabase publishable key or legacy anon key with RLS protecting data.
Keep .env.local private and excluded from Git.
9. Six-Stage Implementation Roadmap
Implementation must follow this exact sequence.
Do not skip stages or develop all modules simultaneously.
Stage 1 — Foundation, Authentication, Company Setup and Permissions
<details>
<summary>Stage 1 scope and status</summary>
Status: Current stage.
Objective: Establish the technical and security foundation of Truvexa.
Scope
Next.js project foundation.
Supabase integration.
Authentication.
Company onboarding.
Database foundation.
Roles and permissions.
Protected dashboard.
Multi-tenant security.
9.1 Generated Functionality
The Stage 1 starter project has been generated with:
Project foundation
Next.js App Router.
React and JavaScript.
Tailwind CSS.
Supabase client dependencies.
Supabase SSR integration.
Zod validation.
Lucide icons.
ESLint configuration.
Environment variable template.
README and checklist.
Authentication
Registration page.
Login page.
Forgot-password page.
Reset-password page.
Authentication callback.
Browser and server Supabase clients.
Session-refresh middleware.
Protected dashboard layout.
Logout functionality.
Company onboarding
Company setup form.
Server-side validation.
Company creation RPC integration.
Company settings creation.
Initial Owner membership.
Database migrations
text
supabase/
└── migrations/
    ├── 202612140001_foundation.sql
    └── 202612140002_security.sql
These establish:
Profiles and companies.
Roles and permissions.
Role-permission mappings.
Company memberships.
Company settings.
Invitations.
RLS policies.
Permission helper functions.
Company membership checks.
Company creation RPC.
Owner membership protection.
Initial permission seeds.
Dashboard
Protected dashboard.
Sidebar-based structure.
Top header.
Module navigation placeholders.
Logout.
Company membership lookup.
Future module routes are placeholders, not completed business modules. Do not populate them with fake functionality or fabricated records.
9.2 Pending Tasks
The starter project has been generated but has not yet been verified against the live Supabase project.
Project setup
Confirm project extraction and root directory.
Confirm package.json, src/, and supabase/ exist.
Run npm install.
Resolve installation errors.
Verify .env.local.
Keep .env.example unchanged.
Confirm .env.local is excluded from Git.
Supabase integration
Confirm project URL.
Confirm publishable key or legacy anon key.
Apply foundation migration.
Apply security migration.
Review SQL errors.
Verify tables and relationships.
Verify RLS and policies.
Verify database functions.
Verify role permission seed data.
Authentication
Test registration.
Test email confirmation.
Test login and logout.
Test forgot password and reset password.
Test authentication callback.
Test protected routes.
Company onboarding
Create test user.
Complete company onboarding.
Verify company creation.
Verify Owner membership.
Verify role creation.
Verify company settings.
Verify atomic behavior.
Authorization
Test Owner permissions.
Test Manager restrictions.
Test Salesman restrictions.
Test restricted pages and actions.
Test unauthorized API requests.
Multi-tenant security
Create two separate test companies.
Use separate users.
Test cross-company reads and writes.
Test manually changed record IDs.
Verify RLS denies unauthorized access.
Quality checks
Run ESLint.
Run production build.
Test locally.
Check browser console.
Test desktop and mobile layouts.
Review navigation and permissions.
Verify no secrets are exposed.
9.3 Acceptance Criteria
Stage 1 is complete only when:
Application installs and runs successfully.
Supabase connection works.
Database migrations apply successfully.
Registration, login, and password recovery work.
Company onboarding works.
Company creator becomes Owner.
Protected routes work.
Roles and permissions work.
RLS prevents cross-company access.
Lint and production build pass.
Desktop and mobile layouts are usable.
No credentials are exposed.
Do not begin Stage 2 until Stage 1 is accepted.
</details>
Stage 2 — Dashboard, Products and Inventory
Objective: Build the product catalogue and inventory foundation.
Implementation sequence
Dashboard
Company-specific dashboard.
Actual database data.
Basic business overview.
Permission-aware access.
Product categories
Category listing.
Add and edit categories.
Company-specific categories.
Products
Listing, creation, editing, and details.
SKU, barcode, price, and images.
Search and filtering.
Inventory
Current stock.
Stock movements and adjustments.
Stock history.
Product-wise stock visibility.
Low-stock information.
Inventory validation
Validate quantities and company ownership.
Prevent unauthorized adjustments.
Maintain movement history.
Ensure reliable stock calculations.
Acceptance criteria
Products, categories, and stock are company-scoped.
Stock movements are traceable.
Adjustments require appropriate permissions.
Unauthorized users cannot modify inventory.
No client-side-only stock updates.
Inventory reconciles with movement records.
Stage 3 — Customers, Suppliers and Purchases
Objective: Implement customer and supplier management followed by purchase operations.
Implementation sequence
Customers: Listing, creation, editing, details, search, and filtering.
Suppliers: Listing, creation, editing, details, search, and filtering.
Purchases: Listing, creation, supplier selection, product selection, quantities, details, and status.
Goods receiving: Full and partial receiving, received quantities, remaining quantities, and completion status.
Inventory integration: Increase stock on receipt, create traceable movements, and prevent duplicate processing.
Acceptance criteria
Customers, suppliers, and purchases are company-scoped.
Draft purchases do not increase stock.
Ordered purchases do not increase stock.
Received quantities increase stock.
Partial receiving works.
Remaining quantities are accurate.
Duplicate receipt processing is prevented.
Stage 4 — Sales, Orders, Invoices and Billing
Objective: Implement sales order processing and invoice generation.
Implementation sequence
Sales orders
Listing and creation.
Customer and product selection.
Quantities and order totals.
Order details.
Sales lifecycle
Draft → Confirmed → Processing → Dispatched → Delivered
Additional states: Cancelled, Returned.
Invoice generation
Generate invoice from sales transaction.
Customer and product details.
Quantities, prices, tax components, and totals.
Company-specific invoice number.
GST
Implement Indian GST only after exact calculation and invoice rules are confirmed.
Invoice PDF
Generate and view PDFs.
Preserve issued invoice information.
Maintain invoice history.
Acceptance criteria
Sales orders are company-scoped.
Draft and confirmed orders do not deduct physical stock.
No sales approval step is introduced initially.
Invoice numbers are unique.
Financial calculations are server-side.
Issued invoice values are preserved.
GST rules are explicitly specified and tested.
Important: Stock deduction remains tied to dispatch, never order creation or confirmation.
Stage 5 — Payments, Returns and Dispatch
Objective: Complete payment collection, customer returns, and dispatch operations.
Implementation sequence
Payments
Payment listing and recording.
Link payments to invoices/documents.
Partial payments and allocations.
Outstanding balance calculations.
Payment history.
Dispatch
Create dispatch.
Link to sales order.
Record products and quantities.
Support partial dispatch.
Track delivery status.
Inventory integration
Deduct stock at dispatch.
Create movements linked to dispatch.
Prevent duplicate deductions.
Update order dispatch quantities.
Returns
Create returns.
Link to original sales/invoice.
Record products and quantities.
Track return status.
Return stock and financial integration
Update stock for approved restockable goods.
Handle damaged/non-restockable goods.
Connect refunds and exchanges.
Preserve original transaction history.
Acceptance criteria
Partial payments work.
Allocations are accurate.
Outstanding balances reconcile.
Partial dispatch works.
Stock decreases only for dispatched quantities.
Duplicate dispatch processing is prevented.
Return stock movements are traceable.
Refund/exchange behavior follows approved rules.
Operations are permission-checked and company-scoped.
Stage 6 — Reports, Audit, Testing and Production Deployment
Objective: Complete reporting, harden the application, and prepare for production.
Implementation sequence
Reports: Implement the approved catalogue covering products, inventory, purchases, sales, payments, and dispatch.
Audit and security: Review sensitive operations, permissions, RLS, company isolation, transactions, and error handling.
Performance: Review queries, indexes, data fetching, large lists, and dashboard performance.
Quality assurance: Full application, role, RLS, mobile, validation, transaction, and build testing.
Production configuration: Configure Supabase, environment variables, authentication URLs, Vercel, domain, and reviewed migrations.
Deployment: Deploy, verify authentication and company isolation, test critical workflows, and document rollback/recovery.
Acceptance criteria
Reports reconcile with actual records.
Permissions and RLS are reviewed and tested.
Cross-company isolation is verified.
Production build succeeds.
Production deployment works.
Critical workflows pass smoke tests.
Backup and recovery expectations are documented.
10. UI/UX Design Guidelines
All dashboard improvements and future screens must follow this design direction.
10.1 Overall Design
Truvexa must use a clean, modern, professional light interface.
Design characteristics:
Professional.
Minimal.
Modern.
Trustworthy.
Easy to navigate.
Suitable for everyday business operations.
Avoid unnecessary decoration and complicated layouts.
10.2 Approved Color Direction
UI element	Direction
Main background	White or very soft blue
Sidebar	White or subtle blue-tinted surface
Cards	White
Main text	Dark navy
Secondary text	Muted blue/steel-blue
Primary actions	Professional blue
Active navigation	Clear blue treatment
Borders	Subtle blue-tinted borders
Inputs	Clean white surfaces
Sign-out	Clearly visible and readable
Additional rules:
Avoid grey as a dominant background.
Avoid traditional grey-heavy admin dashboards.
Avoid saturated bright blue as the dominant color.
Use stronger blue selectively for interactive highlights and primary actions.
Exact color tokens are an implementation decision; the palette direction is confirmed.
10.3 Dashboard Layout
Desktop layout:
Sidebar navigation.
Top header.
Main content area.
Page title and useful description.
Main action area.
Content tables/cards.
Maintain consistency across modules.
10.4 Sidebar Navigation
Must include:
Clear module names.
Appropriate icons.
Consistent spacing.
Consistent active states.
Easy identification of the current module.
Specific UI/UX audit requirements
Add icons to navigation items.
Improve active navigation styling.
Keep active states consistent.
Improve sign-out text/icon contrast.
Use a cleaner, lighter palette.
Avoid grey-heavy styling.
Sidebar collapse: Do not implement yet. Reconsider only if genuinely useful.
10.5 Sign-Out and Active Navigation
Sign-out must be clearly visible, readable, and functional.
All navigation active states must use consistent:
Text color.
Icon color.
Background treatment.
Border/indicator, if used.
Hover behavior.
Do not use different active-state designs across modules.
10.6 Settings
Settings must not remain a generic placeholder.
Initial confirmed sections:
Company profile.
Tax settings.
Invoice numbering.
Employees.
Only add further settings when approved.
10.7 Tables and Forms
Tables must support:
Clear headings.
Consistent spacing.
Readable typography.
Appropriate actions.
Empty, loading, and error states.
Responsive behavior.
Forms must include:
Clear labels.
Consistent field spacing.
Appropriate input types.
Required-field indicators where necessary.
Useful validation.
Save/cancel actions.
Loading feedback.
Server-side validation.
10.8 Responsive Design
Support:
Desktop.
Laptop.
Tablet.
Mobile.
Mobile navigation must remain accessible. Do not simply hide the desktop sidebar without an alternative.
10.9 UI Consistency
Use reusable components for:
Buttons and inputs.
Select fields.
Tables and dialogs.
Status badges.
Page headers.
Empty and loading states.
Form sections.
Avoid unrelated styles across modules.
11. Business Workflow Rules
These rules are mandatory throughout implementation.
11.1 Purchase Workflow
Create Purchase → Draft → Order → Receive Goods → Partially/Fully Received → Update Inventory
Rules:
Creation does not update stock.
Ordering does not update stock.
Receiving updates stock.
Partial receipts are supported.
Stock movements are recorded.
Duplicate receipts are prevented.
11.2 Sales Workflow
Create Order → Draft → Confirm → Processing → Dispatch → Delivered
Rules:
No approval workflow initially.
Draft does not deduct stock.
Confirmed does not deduct physical stock.
Dispatch deducts stock.
Dispatch quantities are tracked.
Partial dispatch is supported.
11.3 Invoice Workflow
Sales Transaction → Generate Invoice → Validate Financial Values → Assign Company Invoice Number → Save Invoice → Generate PDF
Rules:
Unique invoice numbers.
Server-side financial validation.
Correct company association.
Approved GST calculations only.
11.4 Payment Workflow
Record Payment → Select Invoice/Document → Allocate Payment → Calculate Outstanding → Update Summary
Rules:
Partial payments work.
Allocations are traceable.
Outstanding balances reconcile.
Invalid allocations are prevented.
Overpayments, reversals, and unallocated credits require confirmation.
11.5 Dispatch Workflow
Sales Order → Prepare Goods → Create Dispatch → Validate Quantities → Deduct Stock → Track Delivery → Delivered
Rules:
Only dispatched quantities decrease stock.
Dispatch links to the original order.
Partial dispatch is supported.
Duplicate stock deductions are prevented.
11.6 Return Workflow
Returns must link to original sales/invoices where applicable.
Inspection, restocking, damaged goods, refunds, and exchanges must follow explicitly approved rules.
12. Security and Data Integrity Requirements
Security is mandatory at every implementation stage.
12.1 Authentication
Use Supabase Auth.
Protect authenticated pages.
Verify server-side sessions.
Do not trust client-side authentication state alone.
Handle expired sessions.
Validate authentication callbacks.
12.2 Authorization
Use company membership.
Use role-based permissions.
Verify permissions on protected operations.
Do not rely on hidden navigation items.
Reject unauthorized API and server requests.
12.3 Database Security
Enable RLS on every tenant-owned table.
Create explicit policies.
Validate company ownership.
Validate role permissions.
Use database constraints.
Avoid overly broad grants.
12.4 Cross-Company Security
Tests must prove Company A cannot:
Read or update Company B products.
Read Company B customers.
Access Company B sales.
Access Company B invoices.
Access Company B payments.
Access Company B inventory.
Access Company B dispatch records.
Tests must use actual authenticated database/API requests, not just the UI.
12.5 Financial Security
Never trust client-supplied totals.
Validate prices and quantities server-side.
Use decimal-safe financial storage.
Prevent duplicate invoice numbers.
Prevent invalid payment allocations.
Preserve issued invoice information.
12.6 Inventory Security
Prevent unauthorized stock adjustments.
Prevent duplicate receipt processing.
Prevent duplicate dispatch processing.
Preserve stock movement history.
Link movements to source transactions.
13. Testing Strategy
Testing must happen throughout development.
13.1 Stage 1 Testing
Area	Tests
Authentication	Registration, login, logout, recovery, sessions
Company	Creation, Owner assignment, settings, membership
Permissions	Owner, Manager, Salesman access and restrictions
Security	RLS, cross-company read/write denial, unauthorized requests
13.2 Module Testing
Module	Required tests
Products	Create, update, search, company isolation
Inventory	Movements, adjustments, quantity validation, history
Purchases	Draft, ordered, partial/full receipt, stock update
Sales	Draft, confirmed, processing, dispatch, delivery, stock rules
Invoices	Numbering, calculations, GST, PDF
Payments	Partial payments, allocations, outstanding balances
Returns	Records, stock disposition, approved refund/exchange behavior
Dispatch	Partial dispatch, stock deduction, duplicate prevention
Reports	Company isolation, accurate totals, reconciliation
13.3 Technical Quality Checks
At minimum:
bash
npm install
npm run lint
npm run build
npm run dev
Also verify:
Browser console and server logs.
Form validation and API responses.
Responsive layouts.
RLS policies and database constraints.
Transaction rollback behavior.
Resolve errors before accepting a stage.
14. Deployment Requirements
14.1 Development Environment
Approved tools:
VS Code.
Next.js.
Supabase.
.env.local.
Expected project structure:
text
truvexa/
├── .env.local
├── .env.example
├── package.json
├── README.md
├── src/
└── supabase/
    └── migrations/
The actual repository may contain additional files.
14.2 Environment Variables
The generated starter expects:
env
NEXT_PUBLIC_SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_LEGACY_ANON_KEY
Rules:
.env.local contains real development credentials.
.env.example remains a placeholder template.
Never commit .env.local.
Never expose credentials.
14.3 Supabase Configuration
The Supabase project was created with:
Region selection under Asia-Pacific.
Data API enabled.
Automatic API access grants for new public-schema tables enabled.
Automatic RLS enablement for new public-schema tables enabled.
.env.local updated with Supabase credentials.
The exact selected sub-region should be verified in Supabase settings if needed. Mumbai was recommended if available.
14.4 Database Migrations
Apply in order:
text
202612140001_foundation.sql
202612140002_security.sql
Rules:
Record every database change in a migration.
Do not manually modify production structures without recording the change.
Do not blindly rerun partially applied migrations.
Inspect database state and resolve errors safely.
14.5 Production Hosting
Approved hosting: Vercel.
Production requirements:
Production environment variables.
Production Supabase configuration.
Production authentication URLs.
Production domain.
Reviewed migrations.
Build verification.
Smoke testing.
Never deploy with development credentials or untested security policies.
15. Current Project Status
Last recorded status: 15 December 2026.
15.1 Completed Preparation
Original Truvexa product direction established.
Target business type established.
Technology stack selected.
Multi-tenant architecture selected.
Initial roles selected.
Core modules identified.
Six-stage roadmap established.
Stage 1 starter project generated.
Supabase project created.
Supabase Data API enabled.
Automatic API access grants enabled.
Automatic RLS enablement enabled.
.env.local updated.
.env.example left unchanged.
Development continued in VS Code with Codex.
15.2 Not Yet Verified
Do not describe the following as complete until tested:
npm install successful.
Supabase migrations applied.
Tables verified.
RLS policies verified.
Authentication tested.
Company onboarding tested.
Owner assignment tested.
Manager permissions tested.
Salesman permissions tested.
Cross-company isolation tested.
ESLint passed.
Production build passed.
Local application tested.
Mobile layout tested.
UI/UX audit fixes implemented and reviewed.
15.3 Immediate Next Actions
Continue in this exact order:
Confirm the Truvexa project root in VS Code.
Confirm npm install completed successfully.
Apply both Supabase migrations in order.
Configure Supabase Auth Site URL and allowed local redirect URLs.
Start the application using npm run dev.
Test authentication.
Test company onboarding.
Test role permissions.
Test RLS and company isolation.
Run lint and production build.
Complete outstanding Stage 1 UI/UX checks.
Accept Stage 1 only when all acceptance criteria pass.
Begin Stage 2.
16. Open Decisions — Do Not Invent Requirements
The following decisions have not been conclusively established.
Codex must not silently decide or introduce these requirements.
Area	Decision required
Products	Mandatory fields, SKU/barcode uniqueness, variants, units
Inventory	Warehouses, branches, reservations, low-stock thresholds
Customers	Exact required fields
Suppliers	Exact required fields
Purchases	Numbering, purchase returns
Sales	Numbering, cancellation, backorders, reservations
Invoices	Numbering format and reset period
GST	Calculation, intra/inter-state treatment, HSN/SAC
GST	E-invoicing and e-way bills
Payments	Payment methods, overpayments, reversals
Returns	Eligibility, damaged/restockable goods, refunds, exchanges
Dispatch	Courier integration, delivery tracking
Reports	Exact report catalogue
Employees	Custom roles and broader role-management UI. Invitation lifecycle is approved as a single-use 7-day Manager/Salesman link.
Settings	Fiscal year, timezone
Audit	Audit log scope and retention
These are decision points, not approved features.
17. Instructions for OpenAI Codex
This section is mandatory. Codex must use this document as the project reference before making changes.
17.1 First Action: Inspect the Repository
Before writing or modifying code, inspect:
package.json
README.md
.env.example
src/
supabase/
supabase/migrations/
Never display or expose .env.local contents.
17.2 Preserve Existing Architecture
Do not:
Replace Next.js.
Replace Supabase.
Change JavaScript to TypeScript without approval.
Introduce another database.
Introduce microservices.
Remove the existing authentication approach.
Rewrite the entire project unnecessarily.
Skip implementation stages.
Introduce unapproved business features.
Change the stock deduction rule.
Add a sales approval workflow.
17.3 Required Development Process
For every task:
Read the relevant section of PROJECT_BLUEPRINT.md.
Inspect the existing implementation.
Identify the smallest required changes.
Explain the proposed changes.
Implement the changes.
Review affected code.
Run relevant checks.
Report what changed.
Report what was tested.
Identify anything still pending.
Avoid unnecessary refactoring or unrelated changes.
17.4 Database Changes
When implementing a module:
Review existing tables.
Define relationships.
Include company_id.
Add foreign keys and constraints.
Enable RLS.
Write explicit policies.
Add permission checks.
Create a new migration.
Test cross-company isolation.
Never weaken existing RLS policies to make an operation work.
17.5 Business Logic
Keep important business logic server-side.
Examples:
Stock calculations and adjustments.
Purchase receipts.
Dispatch.
Invoice calculations and numbering.
Payment allocations.
Permission checks.
Never rely on browser-submitted totals or company IDs as authoritative values.
17.6 UI/UX
Follow Section 10.
In particular:
Use white and soft-blue surfaces.
Use professional blue accents and dark navy text.
Do not use grey as a dominant background.
Add sidebar icons.
Keep active navigation consistent.
Improve sign-out contrast.
Make Settings functional and relevant.
Do not implement sidebar collapse yet.
Maintain responsive behavior.
17.7 Stage Control
Complete one stage at a time.
Do not start Stage 2 while Stage 1 security and acceptance testing remain incomplete.
Do not implement Stage 3 functionality before Stage 2 product and inventory foundations are complete.
Each stage must satisfy its acceptance criteria before proceeding.
Do not skip stages or work ahead without explicit approval.
18. Definition of Done
A stage is complete only when all applicable requirements are satisfied:
Approved functionality implemented.
Database schema completed.
Relationships and constraints implemented.
RLS enabled and tested.
Company isolation verified.
Server-side permission checks implemented.
Business rules validated.
UI/UX requirements satisfied.
Error and empty states implemented.
Relevant tests passed.
ESLint passed.
Production build passed.
No secrets exposed.
Documentation updated.
Database migrations recorded.
User review completed.
A feature must not be marked complete merely because its UI has been created.
19. Final Product Direction
Truvexa must remain a simple, professional, India-first Business Management SaaS platform for distributors and trading companies.
19.1 Approved Technical Foundation
Next.js App Router.
React.
JavaScript.
Tailwind CSS.
shadcn/ui direction.
Supabase.
PostgreSQL.
Supabase Auth.
PostgreSQL RLS.
Vercel.
19.2 Approved Business Foundation
Multi-tenant company workspaces.
One active company membership per user initially.
Owner, Manager, and Salesman roles.
INR.
Indian GST.
No sales approval workflow initially.
Stock increases on purchase receipt.
Stock decreases at dispatch.
19.3 Approved Modules
Dashboard.
Products.
Inventory.
Customers.
Suppliers.
Purchases.
Sales and Orders.
Invoices.
Payments.
Returns.
Dispatch.
Reports.
Settings.
19.4 Approved Implementation Sequence
Foundation, Authentication, Company Setup and Permissions.
Dashboard, Products and Inventory.
Customers, Suppliers and Purchases.
Sales, Orders, Invoices and Billing.
Payments, Returns and Dispatch.
Reports, Audit, Testing and Production Deployment.
Final Instruction: This blueprint is the source of truth for Truvexa development. Preserve the original product direction, approved architecture, business rules, and six-stage implementation sequence. Do not introduce unapproved requirements, silently change established decisions, or proceed to the next stage before the current stage satisfies its acceptance criteria.
