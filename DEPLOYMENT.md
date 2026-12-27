# ANAM GLOW
A private, test-mode beauty storefront backed by a separate Supabase project. Two responsive themes: blush pink and black/pink.

## Run
Serve this directory over HTTP, e.g. `python3 -m http.server 8080`, then open http://localhost:8080. The project uses the public Supabase API key in config.js (not a service/secret key).
Routes: #home, #shop, #category/Makeup, #wishlist, #account, #orders, #admin, #staff.

## Included
- Catalog reads, search, filters, wishlist and shopping bag; test COD checkout with server-side price calculation.
- Email/password account creation and sign-in, profile and order history.
- Owner dashboard, catalog editing, order status/tracking, staff application review, scoped staff access, settings and audit trail.
- Five illustrative sample products, original generated product imagery, and database RLS.
- Database migration applied on ANAM GLOW only. Owner bootstrap grants access only to the confirmed email configured in the database.

## Before public launch
- Host the private repo on a suitable host, e.g. Cloudflare Pages connected to GitHub. GitHub Pages on a free private repo is not supported; its terms also disallow commercial e-commerce hosting. Keep test mode enabled during review.
- Set the Supabase Auth site URL and allowed redirect URLs to the chosen host; configure custom SMTP/Resend after a verified sender domain is available. Default email delivery may be restricted.
- Sign up with the verified owner email specified during setup; no password shared with the developer.
- Replace illustrative sample products, prices, stock, and fee assumptions with real inventory; add actual product image URLs.
- Complete end-to-end deployment, signup, owner activation, staff authorization, inventory reservation/stock deduction, real payment and courier testing before enabling real orders.
- SMS/Google OAuth, KYC, face/bank verification, private document upload, real payment methods, refunds settlement, inventory deduction, expiry/cost reporting, promotional codes, reviews, email/push notifications, and APK are future integrations, not implemented in this foundation.
- Never add secret keys, credentials, CNICs or staff documents to the repository. Keep KYC disabled until an approved provider and secure access/retention policy are configured.
