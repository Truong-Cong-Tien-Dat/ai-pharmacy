# Figma V5 logic audit — initial

File access verified through Figma MCP, including frame hierarchy and Home Mobile design context with screenshot. The file is read-only for this task. Detailed per-control review remains in progress; findings below are verified against frame inventory and current source/API.

| Finding | Adjustment in Flutter | Business reason |
| --- | --- | --- |
| Two Admin Dashboard Desktop and two Medicine Management Desktop frames | Treat as variants, select canonical composition after visual review | Avoid duplicate routes and inconsistent sidebar |
| Desktop references are 1280px, V5 asks 1440px | Responsive max-width shell with fluid outer space | Preserve style without fixed viewport overflow |
| No separate Catalog Flutter route currently; Home toggles section locally | Add stable route/deep-link when implementing shared shell | Browser refresh/direct URL must preserve destination |
| No pharmacist screen in Figma; backend still requires approval for Rx | Remove pharmacist from new UI and block Rx/UNKNOWN online checkout under V5; retain historical data/endpoints until migration review | Do not silently remove safety gate or clinical history |
| Existing mobile bottom nav includes Cart, not Account | V5 shell: Home, Catalog, Scan, Orders, Account; Cart in header | Consistent new navigation contract |
| PurchaseRestrictionNotice missing in Figma | Design reusable state component based on backend eligibility response | Limits/retry date must come from backend |
| Current UI shows dose and some marketing copy; V5 asks minimal content | Keep product facts and safety information, remove unsupported actions or claims | Figma is visual reference, not business authority |

Further audit: inspect every visible control, image and asset in key frames and record discrepancies before Flutter conversion. Do not implement fake rating/discount/wishlist/notification/payment method if present.

## Cart Mobile `1:7176` — design context and screenshot reviewed

The frame has a compact header, product cards with image/price/unit/quantity, policy notice, and sticky total/CTA. Its visual hierarchy is usable. Logic corrections required before implementation:

| Figma element | Required adjustment | Reason |
| --- | --- | --- |
| “Bộ Y Tế” badge on “Quy chế an toàn sử dụng thuốc” | Remove badge unless there is a verified, applicable official basis | Current project policy is an ADMIN configured backend rule; the frame implies government endorsement without evidence |
| Fixed “30 ngày” policy banner | Render product-specific `purchase_limit_days` from API, or generic language when no limit applies | V5 policy is configurable per medicine |
| “Đạt tối đa” badge plus active checkout CTA | Disable increase for the affected item and show current remaining quantity; backend rechecks at checkout/payment | A buyer can have other cart items while one item is over a changed limit |
| “100% Chính Hãng / Chứng nhận GPP” and “Giao nhanh 2h” | Show only if verified business data/service guarantees exist | These are unsupported claims in the existing API/data |
| “Đã gồm VAT” | Show only when tax handling is represented by backend pricing contract | Avoid unsupported price representation |
| Static item count/amount/images | Bind to API, with loading, empty and error states | Figma values are examples only |

The original Figma file was not edited. This is the first detailed commerce screen review; the remaining 39 frames still need design-context/screenshot inspection, so Phase 3.0 audit is not complete.

## Auth and storefront mobile group — contexts and screenshots reviewed

Reviewed Login Mobile `1:998`, Home Mobile `1:475`, Catalog Mobile `1:724`, Product Detail Mobile `1:891` through Figma `get_design_context` and rendered screenshots. The blue visual language, compact cards and mobile navigation are a useful design direction. Required corrections:

| Frame | Finding | Flutter treatment |
| --- | --- | --- |
| Login | “Dược sĩ số” implies AI clinical authority; “Bảo mật chuẩn y tế & Dữ liệu mã hóa” is an unverified compliance/security claim | Use neutral printed-prescription assistance copy and only verified security statements |
| Home | AI hero says it extracts “liều dùng”; V5 forbids inferring missing dosage | Describe medicine name/strength/dispensed quantity only, with user confirmation |
| Home, Catalog | Rx product cards show active “Thêm vào giỏ”; Home also shows this on UNKNOWN | Replace purchase action with clear non-payable status/detail link; use backend eligibility, never let a disabled button be the only protection |
| Home, Catalog | Static products, counts, stock, classification and prices are examples; some labels conflict across frames | Bind all content to API and render loading/empty/error states, no aesthetic fallback data |
| Product Detail | Limit text says 1 **vỉ**/30 days while sale unit says **hộp**; product image is a 24-tablet box while details claim 10 strips × 10 tablets | Render limit in exact backend sale unit and period; use verified product imagery matching the actual catalog item or neutral placeholder |
| Product Detail | Descriptive claims of rapid pain relief and specific uses are not supported by current product data | Show only product description from API after content review; no generated clinical claim |

Desktop partners and Register have not yet been visually reviewed. Current detailed reviews: Home Mobile, Cart Mobile, Login Mobile, Catalog Mobile, Product Detail Mobile (5 of 40 frames). Original Figma remains unchanged.

## Desktop storefront and admin contexts

Read design context and screenshots for Home Desktop `1:2`, Catalog Desktop `1:238`, Product Detail Desktop `1:7050`, and Admin Dashboard Desktop `1:5011`. Home Desktop screenshot was visually inspected. These are 1280px frames; Flutter should use a centered max-width content area that grows gracefully at 1366/1920 rather than freezing page width. Desktop header navigation places Home, Catalog, Scan and Orders before cart/account; mobile uses five bottom tabs and cart in the header.

| Frame | Finding | Flutter treatment |
| --- | --- | --- |
| Home Desktop | Rx card uses “Cần đơn thuốc”, which can suggest Rx becomes payable after upload; UNKNOWN item is shown “Còn hàng” without a purchase action | Explain online purchase is unavailable for RX/UNKNOWN regardless of scan; stock and sale eligibility are separate states |
| Home Desktop | “Đối chiếu danh mục thuốc chính xác trong vài giây” implies validated speed/accuracy; footer claims “Nhà thuốc trực tuyến tin cậy” | Use neutral capability copy, avoid unverified performance/trust claims |
| Catalog/Desktop Detail | Same product has conflicting price, strength and packaging across mobile/desktop examples; detail says 1 **vỉ** limit while sale unit is **hộp** | API is the sole source of product/price/limit data; never map example Figma values into Flutter catalog |
| Product Detail Desktop | Clinical efficacy and home-stock advice appears as static description | Render only reviewed API description, no generated medical advice |
| Admin Dashboard Desktop | Static 99.98% DB availability, OCR stability, fixed counts, dates in 2024, “chuẩn dược thư quốc gia”, batch/expiry features and clinical-review language lack backend evidence | Omit unsupported metrics/claims or bind to implemented API fields; keep layout hierarchy and management navigation |

Detailed reviews so far: 9/40 frames. Desktop screenshot QA is still needed for Catalog, Detail and Admin, and the remaining frames require group-wise inspection before implementation. Original Figma was not modified.

## Authentication counterparts

Read design contexts and screenshots for Login Desktop `1:1063`, Register Mobile `1:1197`, and Register Desktop `1:1322`; Login Desktop screenshot was visually inspected. The desktop split composition and mobile single-column form are useful. The copy is not suitable for implementation as written: it asserts “99.8%” matching, Ministry of Health standards, GPP status, 100% genuine products/invoices, 15-minute pharmacist response, 24/7 pharmacist support, instant delivery, electronic prescription recognition and “medical grade” security without evidence or API support. V5 Flutter AuthLayout therefore keeps the split visual hierarchy while using neutral printed-prescription and product-search copy. Do not show fabricated verification badges or performance metrics. Detailed frame reviews now 12/40; original Figma unchanged.

## Commerce, orders and profile group — 9 additional frames

Read `get_design_context` with screenshots and inspected layer labels/controls for Cart Desktop `1:7692`, Checkout Mobile `1:8053`, Checkout Desktop `1:7323`, My Orders Mobile `1:3761`, My Orders Desktop `1:3938`, Order Detail Mobile `1:4664`, Order Detail Desktop `1:4213`, Profile Mobile `1:4859`, Profile Desktop `1:4492`. Figma file remains unchanged. Detailed context reviews total **21/40**.

| Figma element | Flutter/API decision | Reason |
| --- | --- | --- |
| Cart Desktop fixed “1 hộp / 30 ngày”, 0 bought, 1 remaining | Fetch buyer eligibility per cart item and display returned unit, cap, period and remaining | Policy varies per item and buyer |
| Cart/Checkout badges “Bộ Y Tế”, GPP, 100% genuine, 2h delivery, free shipping and VAT included | Omit unless backed by business data/API | No verified claim, delivery or tax contract |
| Checkout “đã duyệt giới hạn”, “đủ điều kiện y khoa”, “Backend Verified” before final payment | Present read-only preview as advisory and state that backend rechecks during payment | Eligibility may change with stock, price or concurrent purchases |
| Checkout simulated VISA/NAPAS card, AES-256/FHIR, fake transaction ID | Show only the supported `MOCK` method and explicit no-real-money notice | Backend accepts `MOCK` only; no card gateway or such certifications |
| My Orders Mobile and Order Detail both show “Chờ dược sĩ duyệt”, pharmacist progress and Rx checkout | Remove new pharmacist gate/actions; historical Rx orders remain visible but cannot pay | V5 blocks Rx online purchase even if historically approved |
| My Orders static order counts/dates/statuses, Order Detail static products and prices | Bind to orders API and render loading, empty and error states | Example Figma content is not real account data |
| Profile “mã tài khoản bệnh nhân”, medical-grade security and shipping-tracking promises | Display existing account fields, orders and prescription history routes only | No patient ID, tracking or assurance endpoint |

Source review found a separate navigation defect unrelated to Figma: cart and order cards pushed `/order/{id}` while the route table recognizes `/orders/{id}`. This is being corrected along with a provider return-value error that could navigate using an error message as an order ID. The Figma checkout form includes recipient fields that current order API does not support beyond `shipping_address`; do not build nonfunctional fields. No pharmacist UI will be restored.

## AI prescription group — 10 additional frames

Read design context and screenshot blocks for Upload Mobile/Desktop `1:2040`/`1:1484`, Processing Mobile/Desktop `1:1725`/`1:1846`, Result Mobile/Desktop `1:2211`/`1:2737`, Confirmation Mobile/Desktop `1:3171`/`1:2498`, History Mobile/Desktop `1:3600`/`1:3349`. The Result Mobile screenshot was displayed and visually inspected. Context reviews total **31/40**.

The Figma flow has a useful four-step structure and an image-preview/results comparison layout. Required corrections: upload/processing copy mentions AI inference of dosage; processing promises a short fixed time and certified HIPAA/GPP security; result shows invented OCR accuracy percentages and patient/doctor details; result cards imply auto-selection of a similar product; confirmation calls the result an approved clinical file and includes Rx in a purchasable list; history includes pharmacist approval/rejection states. Flutter must show only returned raw text and nullable extracted fields, user-selected matching, explicit Rx/UNKNOWN online-sale blocks, and historical status without offering pharmacist review. No fabricated OCR bounding boxes/confidence or clinical certification.

## Admin group — 9 additional frames

Read design context and screenshot blocks for Dashboard Mobile `1:5383`, Dashboard Desktop variant `1:10103`, Medicine Management Mobile `1:6006`, both Desktop variants `1:6317`/`1:8205`, Category Mobile/Desktop `1:5680`/`1:6702`, Inventory Desktop `1:8757`, Order Management Desktop `1:9138`, AI Monitoring Desktop `1:9591`. Together with previously reviewed Dashboard Desktop `1:5011`, **all 40 top-level Figma frames have design-context and screenshot retrieval**. Medicine Management V5 Desktop variant `1:8205` was displayed and visually inspected; use its policy editor hierarchy as the main admin reference. The other desktop medicine variant reflects older V4 content.

Admin frames show fixed inventory/order/scan counts, claimed 98.4% OCR accuracy, 92.3% matching, fake growth/revenue, 3-minute inventory sync, delivery/packing promises, export/report buttons and accreditation language. None can be rendered as real metrics or functional actions without backend data/endpoints. The policy editor must enforce UNKNOWN as default, Rx online-sale disabled, sale-unit-aware quantity/period fields, and backend validation. Mobile admin navigation should be derived from the same actual modules as desktop sidebar; duplicate desktop variants are visual references, not separate routes.

Screenshot blocks were returned for every frame and representative screens in the commerce, AI and admin groups were displayed and inspected. **Per-frame pixel-level screenshot QA of all 40 is still pending**; do not conflate context/structure review with final visual acceptance. Original Figma file unchanged.

## Additional direct screenshot review — 2026-11-30

Displayed the five AI Desktop frames (`1:1484`, `1:1846`, `1:2737`, `1:2498`, `1:3349`) and Admin Dashboard Desktop `1:5011` at screen scale, in addition to the previously reviewed mobile AI and commerce frames. The AI Desktop flow uses a clear step indicator and review summary, but the Processing frame presents a hospital prescription sample plus HIPAA/GPP badges and a short processing-time promise. The Result frame overlays OCR boxes and numeric confidence on an example image, while the History frame presents a claimed 100% completion rate. None of these are supported as verified production measures by the current fallback AI engine or API. The Confirmation frame correctly foregrounds OTC selection, but its static total, certification badge, and footer claims cannot be copied. Admin Dashboard displays static 99.98% availability and 2024 example records; current Flutter panels instead use loaded test-API records and do not assert service availability. This visual review reinforces the existing Figma-to-Flutter adjustments. More per-frame pixel inspection remains, so the 40-frame visual audit is not yet complete. The original Figma file was not changed.

Directly displayed all other Admin screenshots: Mobile Dashboard `1:5383`, Desktop Dashboard V5 `1:10103`, Medicine Mobile `1:6006`, Medicine Desktop variants `1:6317`/`1:8205`, Category Mobile/Desktop `1:5680`/`1:6702`, Inventory Desktop `1:8757`, Orders Desktop `1:9138`, and AI Monitoring Desktop `1:9591`. The mobile layouts have a visible drawer and bottom navigation but only four bottom destinations, whereas the actual Admin workspace has six modules; Flutter uses one drawer/sidebar module list to avoid an unreachable destination. The older medicine desktop variant shows RX rows as generally “đang bán”, which must never be interpreted as online purchase permission. The V5 editor correctly shows UNKNOWN and an online-sale switch, but static counts and example products are illustrative only. Category includes an Export action without a matching backend export endpoint. Inventory asks for adjustment reasons and low-stock thresholds that are not represented in the current stock update API; Flutter exposes only supported quantity updates. Orders includes export and revenue figures unsupported by current API. The AI Monitoring modal includes “Tạo đơn chờ thanh toán” for a prescription with Rx examples; this action conflicts with V5 and must stay absent. These Admin frames are now individually visually inspected; storefront/auth and some commerce frames still require per-frame review.

## Full 40-frame visual inventory completed — 2026-11-30

The remaining screenshots were directly displayed and visually inspected at reduced screen scale: Login/Register Mobile and Desktop (`1:998`, `1:1063`, `1:1197`, `1:1322`); Home/Catalog/Product Detail Mobile and Desktop (`1:475`, `1:2`, `1:724`, `1:238`, `1:891`, `1:7050`); Cart/Checkout/Orders/Order Detail/Profile Mobile and Desktop (`1:7176`, `1:7692`, `1:8053`, `1:7323`, `1:3761`, `1:3938`, `1:4664`, `1:4213`, `1:4859`, `1:4492`); and all AI Mobile frames (`1:2040`, `1:1725`, `1:2211`, `1:3171`, `1:3600`). Combined with the five AI Desktop and ten Admin frames above, **all 40 top-level frames have both design-context review and direct screenshot inspection**. This is a composition/control/logic review at reduced scale, not an assertion that each pixel was compared with Flutter.

Additional cross-frame findings: Register Desktop promises 100% genuine products and a 15-minute pharmacist response, while Mobile makes a patient-data security claim; neither has evidence or an implemented service-level contract. Home and Catalog Mobile display active purchase actions on Rx/UNKNOWN examples. Mobile/desktop Product Detail disagree on price and packaging and both show a limit in `vỉ` while the sale unit is `hộp`; Flutter must use one backend product record and exact sale-unit policy. Checkout Desktop draws a card-number form and “Backend Verified” label although payment supports only `MOCK`; the customer UI must identify simulated payment and avoid premature verification claims. My Orders and Order Detail frames still represent pharmacist approval and Rx checkout, prohibited for new V5 purchases. AI Mobile Result offers similar-product selection and the Confirmation frame includes Rx in a summary above “Lưu đơn nháp”; Flutter must require explicit buyer choice and block Rx online. AI History uses example dates/statuses and an unverified completion label; bind to API. The original Figma file remains unchanged.
