// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import SwiftUI

/// Bağımsız konut kredisi simülasyonu.
/// Üstteki fizibilite tablosuna / peşinata bağlı değildir; girilen tutar kredinin tamamıdır.
/// Konut finansmanı vergi/fon istisnaları (BSMV, KKDF, damga, ipotek harcı) hesaba yansıtılır.
struct MortgageCalculatorCard: View {
    /// İsteğe bağlı kira karşılaştırması (hesaba girmez).
    var monthlyRent: Double = 0

    @State private var loanAmountText: String = "2.500.000"
    @State private var loanAmount: Double = 2_500_000
    /// Bankaların gösterdiği aylık faiz oranı (%).
    @State private var monthlyRatePercent: Double = 2.89
    @State private var termYears: Double = 10
    @FocusState private var loanFieldFocused: Bool

    private var result: MortgageFormulas.Result {
        MortgageFormulas.calculate(
            scenario: MortgageFormulas.Scenario(
                principal: max(loanAmount, 0),
                monthlyRatePercent: monthlyRatePercent,
                termMonths: max(Int(termYears) * 12, 1)
            ),
            monthlyRent: monthlyRent
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                InfoTitle(
                    title: "Konut Kredisi Simülasyonu",
                    info: "Çekilecek kredi tutarı anaparadır; peşinat yoktur. Taksit anüite formülüyle hesaplanır. Konut finansmanında BSMV ve KKDF faiz üzerinden alınmaz; banka kredisi sözleşmesi/ipotek kâğıtları damga ve ipotek tapu harcından istisnadır. Satış tapu harcı ve banka ekspertiz/tahsis/sigorta ücretleri bu karta dahil değildir. Banka teklifi değildir."
                )
            } icon: {
                Image(systemName: "percent")
                    .foregroundStyle(Color("AccentOrange"))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Çekilecek kredi tutarı")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    TextField("Örn. 2.500.000", text: $loanAmountText)
                        .keyboardType(.numberPad)
                        .focused($loanFieldFocused)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: loanAmountText) { _, newValue in
                            applyLoanText(newValue)
                        }
                    Text("₺")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading) {
                    Text("Aylık faiz %\(monthlyRatePercent, format: .number.precision(.fractionLength(2)))")
                        .font(.caption)
                    Slider(value: $monthlyRatePercent, in: 0.50...6.00, step: 0.01)
                }
                VStack(alignment: .leading) {
                    Text("Vade \(Int(termYears)) yıl (\(Int(termYears) * 12) ay)")
                        .font(.caption)
                    Slider(value: $termYears, in: 1...20, step: 1)
                }
            }

            HStack {
                VStack(alignment: .leading) {
                    Text("Aylık taksit")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(result.monthlyPayment.rounded()).formatted()) ₺")
                        .font(.headline)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("Toplam geri ödeme")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(result.totalPayment.rounded()).formatted()) ₺")
                        .font(.subheadline.bold())
                }
            }

            HStack {
                VStack(alignment: .leading) {
                    Text("Toplam faiz")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(result.totalInterest.rounded()).formatted()) ₺")
                        .font(.subheadline.bold())
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("Kredi tutarı")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(loanAmount.rounded()).formatted()) ₺")
                        .font(.subheadline.bold())
                }
            }

            taxSection(tax: result.taxTreatment)

            if monthlyRent > 0, let cashFlow = result.netMonthlyCashFlow {
                Text("Kira − taksit: \(Int(cashFlow.rounded()).formatted()) ₺/ay")
                    .font(.caption)
                    .foregroundStyle(cashFlow >= 0 ? Color("SuccessGreen") : Color("DangerRed"))
            }

            Text("Formül: taksit = K × [r(1+r)ⁿ] / [(1+r)ⁿ − 1] · r = aylık faiz · n = ay. Oranlar değişebilir; kesin bilgi banka/GİB’dendir.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func taxSection(tax: MortgageFormulas.TaxTreatment) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Vergi ve harçlar (konut kredisi)")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            taxRow("BSMV (faiz üzerinden)", amount: tax.bsmvOnInterest, note: "İstisna")
            taxRow("KKDF (faiz üzerinden)", amount: tax.kkdfOnInterest, note: "İstisna")
            taxRow("Damga vergisi (sözleşme / ipotek)", amount: tax.stampTax, note: "İstisna")
            taxRow("İpotek tapu harcı", amount: tax.mortgageRegistrationFee, note: "İstisna")

            HStack {
                Text("Krediye eklenen vergi / harç")
                    .font(.caption)
                Spacer()
                Text("\(Int(tax.totalLoanTaxesAndDuties.rounded()).formatted()) ₺")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color("SuccessGreen"))
            }

            if tax.taxSavingsVsConsumerLoan > 0 {
                Text("Aynı faiz için ihtiyaç kredisinde tahmini BSMV+KKDF (~%30 faiz): \(Int(tax.taxSavingsVsConsumerLoan.rounded()).formatted()) ₺ — konut kredisinde alınmaz.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text("Satış tapu harcı (%2 alıcı) konut alımına aittir, kredi taksitine eklenmez. Ekspertiz, tahsis (en fazla binde 5) ve sigorta banka ücretidir; vergi değildir.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private func taxRow(_ title: String, amount: Double, note: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(Int(amount.rounded()).formatted()) ₺")
                .font(.caption.monospacedDigit())
            Text(note)
                .font(.caption2.bold())
                .foregroundStyle(Color("SuccessGreen"))
                .frame(minWidth: 52, alignment: .trailing)
        }
    }

    private func applyLoanText(_ raw: String) {
        let digits = raw.filter(\.isNumber)
        guard !digits.isEmpty else {
            loanAmountText = ""
            loanAmount = 0
            return
        }
        let limited = String(digits.prefix(12))
        let value = Double(limited) ?? 0
        loanAmount = max(value, 0)
        let formatted = Int(loanAmount).formatted()
        if loanAmountText != formatted {
            loanAmountText = formatted
        }
    }
}
