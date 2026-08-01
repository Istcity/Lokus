# App Store Rejection Checklist — Lokus 1.0

## Terms of Use / EULA (blocks review for subscriptions)

Apple: auto-renewable subscriptions require a **functional Terms of Use (EULA) link in app metadata**.

### Fastest fix (Apple Standard EULA)

1. App Store Connect → **Apps → LOKUS → App Information** (or the version’s **Description**)
2. In **Description** (and preferably also **Promotional Text** if space), add this exact line:

```
Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
```

3. Optional but recommended — App Information → **License Agreement** → choose **Apple’s Standard License Agreement**, **or** paste a custom EULA under **Custom License Agreement**.
4. Save → Resubmit with the new binary.

Turkish description example (append at the end):

```
Kullanım Koşulları (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
```

In-app: Profil → Abonelik → “Kullanım Koşulları (EULA)” + Profil → Kullanım Koşulları.

---

## 2.1(b) In-App Purchase (MUST FIX — this blocks review)

Apple rejected because Premium is shown in the app but `lokus_premium_annual` was **not submitted for review with the binary**.

### App Store Connect steps (do in order)

1. Open **App Store Connect → Your App → Monetization → Subscriptions**
2. Create/open subscription group: **Lokus Premium**
3. Product ID must be exactly: **`lokus_premium_annual`**
   - Duration: **1 Year**
   - Availability: Turkey (and any other stores you need)
4. Fill **localization** (required):
   - Display Name (EN): Lokus Premium Annual
   - Description (EN): Ad-free experience, PDF reports, and document export
   - Display Name (TR): Lokus Premium Yıllık
   - Description (TR): Reklamsız deneyim, PDF rapor ve belge çıktısı
5. Set the annual **price** you intend to charge
6. Upload **App Review Screenshot** for the IAP (required):
   - Screenshot of Profile → Premium purchase button, OR
   - Screenshot of “PDF Oluştur (Premium)” on Documents
7. For a first subscription, **Prepare for Submission** is normal after metadata is complete; it must be attached to an app version before it can be submitted
8. Open **RevenueCat** dashboard:
   - Product `lokus_premium_annual` linked to App Store
   - Entitlement `premium`
   - Your `Lokuspremium` offering marked **Current**
9. Archive & upload **build 45 or newer**
10. On the iOS version page → **In-App Purchases and Subscriptions**:
    - Click **+**
    - Select `lokus_premium_annual`
    - Save the version page
    - Click **Add for Review**
    - On the final App Review submission screen, verify that **two items** are listed:
      1. LOKUS 1.0 (new build)
      2. Lokus Premium Annual
    - Only then click **Submit to App Review**

> “Prepare for Submission” is not the problem for the first subscription. The rejection happens when the subscription is not added to the app version/final review submission. “Missing Metadata” or “Developer Action Needed” must still be fixed.

---

## 4.2 Minimum Functionality

Free tools reviewers should see immediately (iPad):

1. **Explore** — sample Kadıköy analysis opens on first launch
2. **Piyasa tab** — 81 provinces + TCMB m² prices (no map tap needed)
3. **Piyasa → Yatırım Karar Laboratuvarı** — budget/area scenario, 3-province comparison, affordability ranking
4. **Fizibilite** — ROI, mortgage and cash-flow calculator
5. **Belgeler** — 16 templates + free filled-text preview
6. **Profil/Piyasa → Tapu sözlüğü** — 50+ searchable terms

Premium is **optional** (PDF export + ad-free only).

---

## Review Notes (paste into App Store Connect)

```
Thank you for re-reviewing LOKUS (build 45 or newer).

2.1(b): The auto-renewable subscription "lokus_premium_annual" (Lokus Premium Annual) is submitted for review together with this binary, including the required App Review screenshot and complete metadata.

4.2 — How to verify free core functionality on iPad (no purchase needed):
1. Open Explore — a sample Kadıköy region analysis opens automatically (price, zoning, infrastructure, fault proximity, Lokus Score).
2. Open the Piyasa (Market) tab — browse 81 provinces with TCMB housing ₺/m² references.
3. Tap “Yatırım Karar Laboratuvarı” — change budget and target area, compare three provinces, and see the affordability ranking. Tap a result to analyze it on the map.
4. Open Feasibility — run ROI / cost / mortgage / cash-flow calculations for free.
5. Open Documents — fill one of 16 templates and tap “Metni Önizle” (text preview is free). PDF export alone requires Premium.
6. Profile or Piyasa → Tapu & Hukuk Sözlüğü — searchable legal/real-estate glossary (50+ terms).

Premium is optional and only unlocks PDF export and an ad-free experience. Core map analysis, market overview, feasibility, glossary, and document preview do not require In-App Purchase.
```

---

## Reply to Apple Resolution Center (optional)

```
Hello,

Thank you for the feedback.

For Guideline 2.1(b): We have now submitted the In-App Purchase product "lokus_premium_annual" for review together with a new binary, including the required App Review screenshot and subscription metadata.

For Guideline 4.2: LOKUS provides free interactive tools beyond static content:
• Map-based region analysis (price, zoning, infrastructure, fault distance, scoring)
• 81-province market overview with TCMB reference prices (Piyasa tab)
• Interactive Investment Decision Lab (budget/area scenario, three-province comparison and affordability ranking)
• Feasibility / ROI / mortgage / cash-flow calculator
• 16 document templates with free filled-text preview
• Real-estate legal glossary

Premium is limited to PDF export and removing ads. Please see the Review Notes for step-by-step test instructions on iPad.

Best regards
```
