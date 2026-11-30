# AI Pharmacy V5 — UI design guide

Source of truth: user Figma file `qsQTOyclXJ2RJIcHL0U5Sg`, Master Specification V5, and implemented Flutter tokens in `app/lib/core/theme/app_theme.dart`. The earlier teal/PHARMACIST guide is obsolete. Figma supplies visual hierarchy; backend contract supplies business states and data.

## Foundations

| Token | Value |
| --- | --- |
| Primary | `#2563EB` |
| Dark blue | `#1E40AF` |
| Soft blue | `#EFF6FF` |
| Background | `#F8FAFC` |
| Surface | `#FFFFFF` |
| Primary text | `#0F172A` |
| Secondary text | `#64748B` |
| Border | `#E2E8F0` |
| Font | Be Vietnam Pro, bundled OFL static weights 400/500/600/700 |
| Spacing | 4, 8, 12, 16, 24, 32 logical px |
| Radius | 8, 12, 20 logical px |

Use the shared `CustomerShell` for customer routes: desktop header, mobile app bar and five destination bottom navigation (Home, Catalog, Scan, Orders, Profile), with cart in the header. Focused cart/review/order screens may hide the bottom tab bar and show a contextual bottom action. Admin has a desktop sidebar and mobile drawer with Dashboard, Medicine, Categories, Inventory, Orders and AI scans. Do not reintroduce pharmacist purchase navigation.

## Component and content rules

- Product cards use medicine API fields; image URLs are dynamic. If the API has no verified product image, show a neutral medication placeholder. Do not substitute a different medicine photo.
- Rx, UNKNOWN and offline products have detail actions but no direct purchase action. Backend buyer eligibility preview supplies max quantity, rolling days, exact sale unit, purchased and remaining amount. A failed preview disables purchase; backend rechecks on writes.
- AI result cards present detected name, strength, dispensed quantity, unit, raw text and warnings as available. Missing fields remain visibly missing. Match score is a catalog comparison score, not OCR accuracy or clinical equivalence.
- Checkout says “Thanh toán giả lập — Không thu tiền thật”; only `MOCK` is supported. Do not draw payment cards, shipping/tax guarantees or compliance badges without a matching API/verified claim.
- Every API-fed view needs loading, empty and explicit error states. Avoid turning network errors into empty results.
- Figma sample prices, patient names, inventory, order dates, clinical claims and dashboard metrics are examples only. Bind to API or omit.

## Responsive target

Reference widths: 360 and 390 mobile, 768 tablet, 1280 laptop, 1440 desktop. The customer content area has a 1280px maximum; outer margins grow on wider screens. Product grid currently uses two columns on mobile, three at medium width and four on desktop; verify item text and buttons at 360px. Mobile category cards scroll horizontally; desktop shows six evenly distributed categories with a link to the full Catalog. Admin tables/cards should collapse into readable lists instead of horizontal page overflow.

## Current visual evidence and open work

Firefox headless captured authenticated desktop Home and Catalog in `docs/screenshots/v5-phase3-home-desktop-current.png` and `v5-phase3-catalog-desktop-current.png`; Login desktop/mobile screenshots are also present. Firefox enforced a ~500px minimum CSS viewport, so that “mobile” image is not evidence for 390px. Browser CUA host was unavailable. Playwright is being installed under `/tmp` to obtain exact 360/390 screenshots. Cart/checkout, AI, admin and other responsive routes still require screenshot comparison and interaction checks. See `PHASE3_PROGRESS.md` and `HANDOVER.md` for precise gate status.
