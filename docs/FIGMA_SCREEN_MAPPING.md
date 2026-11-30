# Figma V5 screen mapping

Source file: https://www.figma.com/design/qsQTOyclXJ2RJIcHL0U5Sg/Untitled?node-id=0-1. One page, `Page 1`. Read-only inventory via Figma MCP. Desktop frames are mostly 1280px; mobile 390px. `SCR-16_AdminDashboard_Desktop` and `SCR-17_MedicineManagement_Desktop` each occur twice; inspect visual variants before choosing a canonical frame. There is no Figma pharmacist workspace.

| Figma frame(s) | Flutter screen | Route | Provider / service | API | Status |
| --- | --- | --- | --- | --- | --- |
| SCR-01_Login_Mobile/Desktop | LoginScreen | / (unauthenticated) | AuthProvider/AuthApi | auth/login | Existing, V5 redesign pending |
| SCR-02_Register_Mobile/Desktop | RegisterScreen | /register | AuthProvider/AuthApi | auth/register | Existing, V5 redesign pending |
| SCR-03_Home_Mobile/Desktop | HomeScreen | / | MedicineProvider/MedicineApi | medicines, categories | Existing, V5 redesign pending |
| SCR-04_Catalog_Mobile/Desktop | HomeScreen catalog section | / (catalog selection) | MedicineProvider/MedicineApi | medicines, categories | Dedicated route/app shell pending |
| SCR-05_ProductDetail_Mobile/Desktop | MedicineDetailScreen | /medicine/:id | MedicineProvider/MedicineApi | medicines/:id, cart/items | Existing, purchase policy pending |
| SCR-06_PrescriptionUpload_Mobile/Desktop | ScanPrescriptionScreen | /prescription/scan | PrescriptionProvider/PrescriptionApi | prescriptions/scan | Existing, redesign pending |
| SCR-07_PrescriptionProcessing_Mobile/Desktop | Scan processing state | same | PrescriptionProvider | prescriptions/scan | Existing state, redesign pending |
| SCR-08_PrescriptionResult_Mobile/Desktop | ReviewScreen | /prescription/review | PrescriptionProvider | prescriptions/:id | Existing, redesign pending |
| SCR-09_PrescriptionConfirmation_Mobile/Desktop | Review confirmation state | same | PrescriptionProvider | prescriptions/:id/confirm, create-order | Existing, V5 eligibility pending |
| SCR-10_PrescriptionHistory_Mobile/Desktop | PrescriptionHistoryScreen | /prescriptions | PrescriptionProvider | prescriptions | Existing, redesign pending |
| SCR-11_Cart_Mobile/Desktop | CartScreen | /cart | CartProvider/CartApi | cart, orders | Existing, V5 eligibility pending |
| SCR-12_Checkout_Mobile/Desktop | OrderDetailScreen checkout state | /orders/:id | OrderProvider/OrderApi | orders/:id/checkout, pay | Existing, redesign pending |
| SCR-13_MyOrders_Mobile/Desktop | OrdersScreen | /orders | OrderProvider/OrderApi | orders | Existing, redesign pending |
| SCR-14_OrderDetail_Mobile/Desktop | OrderDetailScreen | /orders/:id | OrderProvider/OrderApi | orders/:id | Existing, redesign pending |
| SCR-15_Profile_Mobile/Desktop | ProfileScreen | /profile | AuthProvider/AuthApi | auth/me | Existing, redesign pending |
| SCR-16_AdminDashboard_Mobile/2×Desktop | AdminScreen dashboard | /admin | Admin API | admin/orders, inventory | Prototype; choose canonical frame |
| SCR-17_MedicineManagement_Mobile/2×Desktop | Admin medicine view | /admin | Admin API | medicines | Prototype; purchase policy pending |
| SCR-18_CategoryManagement_Mobile/Desktop | Admin category view | /admin | Admin API | categories | Prototype |
| SCR-18_InventoryManagement_Desktop | Admin inventory view | /admin | Admin API | inventory | Prototype |
| SCR-19_OrderManagement_Desktop | Admin order view | /admin | Admin API | admin/orders | Prototype |
| SCR-20_AIScanMonitoring_Desktop | Admin scans view | /admin | Admin API | admin/prescriptions | Prototype |

No Figma frame for the purchase restriction notice yet; derive it from V5 policy and the locked design system. No `SCR-21_PharmacistWorkspace` will be implemented. Frame names alone do not establish supported features; each control requires API/flow validation before coding.

## V5 implementation checkpoint — 2026-11-30 (Takeover Final)

All 20 screen groups (SCR-01 through SCR-20; SCR-21 Pharmacist Workspace intentionally omitted per V5) are implemented in Flutter, integrated with Core Backend V5 APIs, and verified in Playwright Chromium against `ai_pharmacy_test`:

| Figma group | Flutter screen(s) & route | Verified status |
| --- | --- | --- |
| SCR-01/02 Auth | `LoginScreen` (`/`), `RegisterScreen` (`/register`), shared `AuthLayout` | Implemented, API-integrated, browser-verified (360/390/1440) |
| SCR-03/04 Home/Catalog | `HomeScreen` (`/`, `/catalog`), `CustomerShell`, `ProductTile` | Implemented, API-integrated, browser-verified (360/390/768/1366/1440/1920), empty/error states verified |
| SCR-05 Product Detail | `MedicineDetailScreen` (`/medicine/:id`) | Implemented, API eligibility preview + retry timestamp + RX/UNKNOWN blocks browser-verified |
| SCR-06/07 Scan/Processing | `ScanPrescriptionScreen` (`/prescription/scan`) | Implemented, bytes upload + processing + fallback error banner browser-verified (390/1280) |
| SCR-08/09 Review/Confirmation | `ReviewScreen` (`/prescription/review`) | Implemented, V5 OTC/Rx badges + RX block notice + unknown-qty `onChanged` + `REJECTED` collapse + confirm/draft/buy-now browser-verified (390/1440, synthetic fixture) |
| SCR-10 History | `PrescriptionHistoryScreen` (`/prescriptions`) | Implemented, API list + retryable error + reopen review browser-verified (390) |
| SCR-11 Cart | `CartScreen` (`/cart`) | Implemented, per-item eligibility + compact desktop summary + order creation browser-verified (390/1440) |
| SCR-12/13/14 Checkout/Orders/Detail | `OrdersScreen` (`/orders`), `OrderDetailScreen` (`/orders/:id`) | Implemented, 7 status filters + draft checkout + explicit `MOCK` payment notice + paid flow browser-verified (390/1440) |
| SCR-15 Profile | `ProfileScreen` (`/profile`) | Implemented, API profile + links + logout session reset browser-verified (390) |
| SCR-16–20 Admin | `AdminScreen` (`/admin`) | Implemented, role gate + 7-item sidebar/drawer (`Tổng quan`, `Quản lý thuốc`, `Danh mục`, `Tồn kho`, `Đơn hàng`, `Giám sát AI`, `Đăng xuất`), medicine create/edit, inventory search/update, category edit, order lifecycle `PAID→PROCESSING→COMPLETED`, AI scan log browser-verified (360/390/1440) |

All 40 top-level Figma frames have design-context review and screenshot inspection (`docs/FIGMA_LOGIC_AUDIT.md`). Original Figma unchanged. Phase 3 Test-Environment Gate: **PASS** (`docs/PHASE3_ACCEPTANCE_REPORT.md`).
