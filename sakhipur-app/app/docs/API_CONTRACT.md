> **Current backend: the Express server on Suga** (`sakhipur-mart-backend`). The app uses its paths:
> `/api/auth/otp/send`, `/api/auth/register`, `/api/auth/phone-login` (patched; falls back to `/api/auth/resolve`),
> `/api/auth/google-profile` (patched), `/api/auth/reset-password`, `/api/orders/coupons/validate`, `/api/orders/place`,
> `/api/orders/cancel`, `/api/auth/delete-account`. Set the Suga URL with `API_BASE_URL`. The Next.js routes below are the older design.

# Server API contract (IMPLEMENTED in `sakhipur_admin/`)

The app talks to a serverless API (Vercel/Netlify, free) at `API_BASE_URL`. Firebase Spark has no Cloud Functions,
so everything privileged lives here, using the Firebase Admin SDK. All bodies are JSON. Errors return
`{ "message": "English text", "messageBn": "বাংলা বার্তা" }` with a 4xx status.
Endpoints marked 🔐 require `Authorization: Bearer <Firebase ID token>`.

## Auth / OTP

| Endpoint | Body | Behaviour |
|---|---|---|
| `POST /api/otp/send` | `{email, purpose: "register"\|"reset"}` | Crypto-random 6-digit code, store **salted hash** in `otps/{email}` with `expiresAt = now+5min`, `attempts=0`. Cooldown 60 s, max 5 sends/hour per email+IP. `register`: fail if email already has an account. `reset`: respond OK even if the email is unknown (no account enumeration), just don't send. Send via Gmail SMTP (Nodemailer + App Password). |
| `POST /api/auth/register` | `{name, phone, email, password, code}` | Verify OTP (constant-time, max 5 attempts, single use). Validate phone `^01[3-9]\d{8}$`, password ≥ 8. Reject duplicate phone. Create Auth user (`emailVerified: true`) and `users/{uid}` = `{name, phone, email, provider:"password", role:"customer", blocked:false, createdAt}`. |
| `POST /api/auth/phone-login` | `{phone, password}` | Phone + password login without exposing the email: server looks up the account, verifies the password via Firebase REST `signInWithPassword`, returns `{token}` (custom token). The app then calls `signInWithCustomToken`. Rate-limited per IP and per phone. |
| `POST /api/auth/reset-password` | `{email, code, newPassword}` | Verify OTP then `auth.updateUser(uid,{password})`. |
| `POST /api/auth/delete-account` 🔐 | `{}` | Delete Auth user, `users/{uid}` and subcollections. Keep orders (anonymise name/phone) for accounting. |

### Email templates (plain, short, no links/images)
- Register — subject `Sakhipur Mart verification code`: "Your verification code is **123456**. It expires in 5 minutes. If you didn't request it, ignore this email."
- Reset — subject `Sakhipur Mart password reset code`: "Use **123456** to reset your password. Valid for 5 minutes. If this wasn't you, no action is needed."

## Orders

| Endpoint | Body | Behaviour |
|---|---|---|
| `POST /api/coupons/validate` 🔐 | `{code, items:[{productId, qty}]}` | Re-price items from Firestore, check coupon (active, dates, min order, usage limits total/per-user, shop/category scope, first-order-only). Return `{code, discount}`. |
| `POST /api/orders/place` 🔐 | `{items:[{productId, qty}], address:{label, zoneId, zoneText, line, phone, lat, lng}, couponCode, note, paymentMethod:"cod"}` | **Never trust client prices.** Load products (must be `enabled` and `available`, shop open), compute subtotal, coupon discount, delivery charge (zone → walk up parents → `settings/app.defaultDeliveryCharge`; `freeAbove`), enforce min order (zone → parent → settings), service open / not in maintenance, user not blocked. In a transaction: next `orderNo` from `counters/orders`, write `orders/{id}`, bump coupon usage. Return `{orderId, orderNo}`. Then push "new order" to admins. |
| `POST /api/orders/cancel` 🔐 | `{orderId}` | Only owner, only while status is `placed` or `confirmed`. Append to `statusHistory`. |
| `POST /api/orders/status` 🔐 (admin) | `{orderId, status, riderId?, reason?}` | Updates `status`, appends `{status, at}` to `statusHistory`, writes `users/{uid}/notifications/{id}` and sends FCM to the customer's `tokens`. |
| `POST /api/notify/send` 🔐 (admin) | `{target:"all"\|"user", userId?, title, body}` | Topic `all` or user tokens; also stores in the notifications inbox. |

### Order document (written by server)
```
orders/{id}: {
  orderNo, userId, status: placed|confirmed|preparing|picked_up|out_for_delivery|delivered|cancelled,
  items: [{productId, shopId, shopName, name, image, unit, price, qty}],   // price snapshots
  subtotal, discount, deliveryCharge, total, couponCode,
  address: {label, zoneId, zoneText, line, phone, lat, lng},
  pickups: [{shopId, shopName, lat, lng, phone}],     // used for the tracking map
  customer: {name, phone, email}, deliveryPin: "4 digits",  // PIN the customer gives the rider (rider app verifies)
  rider: {id, name, phone} | null,
  statusHistory: [{status, at}], note, paymentMethod:"cod", createdAt
}
orders/{id}/live/rider: { location: GeoPoint, updatedAt }   // written by the future rider app
```

## Firestore collections the app reads

| Collection | Fields |
|---|---|
| `settings/app` | `minOrder, defaultDeliveryCharge, freeDeliveryAbove, serviceOpen, maintenance, closedMessage, supportPhone, whatsapp, codEnabled, minVersionCode` |
| `categories` | `nameBn, nameEn, iconUrl, emoji, order, enabled` |
| `shops` | `nameBn, nameEn, logoUrl, coverUrl, address, phone, lat, lng, rating, ratingCount, deliveryMinutes, categoryIds[], openTime "09:00", closeTime "22:00", isOpen, featured, enabled` |
| `products` | `shopId, categoryId, nameBn, nameEn, descBn, descEn, unit, price, oldPrice, images[] (URLs), available, featured, popular, enabled` |
| `zones` | `nameBn, nameEn, type: area\|village\|building, parentId, deliveryCharge?, minOrder?, freeAbove?, order, enabled` (null charge = inherit parent) |
| `banners` | `imageUrl, linkType: none\|shop\|product\|category, linkId, order, enabled` |
| `users/{uid}` | `name, phone, email, provider, role, blocked, createdAt` + `addresses/`, `tokens/`, `notifications/` |

Admin accounts: set the custom claim once with the Admin SDK: `auth.setCustomUserClaims(uid, {role: "admin"})`.

## Riders (admin panel manages them now; rider app comes later)
```
riders/{uid}: { name, phone, vehicle, active, online, location: GeoPoint, locationUpdatedAt, currentOrderId, cashCollected }
```
Auth: email `<phone>@rider.sakhipurmart.app` + password, custom claim `role: "rider"`. The future rider app signs in with phone+password (build that email),
sets `online`, and writes `location` + `locationUpdatedAt` to `riders/{uid}` every 10-15 s while on a delivery (rules already allow only those fields),
and the same position to `orders/{id}/live/rider` for the customer's map. The admin Live Map and the order detail map update in real time from `riders/{uid}`.
