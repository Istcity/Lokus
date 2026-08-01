// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Konut kredisi — Türkiye'de kullanılan aylık faiz + anüite formu.
/// Vergi/fon: konut finansmanı kapsamında BSMV ve KKDF alınmaz.
enum MortgageFormulas {
    struct Scenario: Equatable {
        let principal: Double
        /// Aylık faiz oranı, yüzde (örn. 2.89 → %2,89 / ay).
        let monthlyRatePercent: Double
        let termMonths: Int
    }

    /// Konut finansmanı (konut kredisi) vergi / fon / harç durumu.
    /// Kaynak: 6802 sk. BSMV istisnası (konut finansmanı), KKDF’de konut kredisi muafiyeti,
    /// 488 sk. damga (banka kredileri kâğıtları), 492 sk. / 5035 sk. ipotek tapu harcı istisnası.
    struct TaxTreatment: Equatable {
        /// Faiz üzerinden BSMV — konut kredisinde istisna.
        let bsmvOnInterest: Double
        /// Faiz üzerinden KKDF — konut kredisinde istisna.
        let kkdfOnInterest: Double
        /// Kredi sözleşmesi / ipotek kâğıtları damga vergisi — banka kredilerinde istisna.
        let stampTax: Double
        /// Banka kredisi teminatı için ipotek tesis tapu harcı — istisna.
        let mortgageRegistrationFee: Double

        var totalLoanTaxesAndDuties: Double {
            bsmvOnInterest + kkdfOnInterest + stampTax + mortgageRegistrationFee
        }

        /// Aynı faiz toplamı için ihtiyaç kredisinde tipik BSMV (%15) + KKDF (%15) yükü (karşılaştırma).
        let hypotheticalConsumerTaxOnInterest: Double

        /// Konut kredisi sayesinde faiz üzerinden alınmayan tahmini vergi/fon.
        var taxSavingsVsConsumerLoan: Double { hypotheticalConsumerTaxOnInterest }
    }

    struct Result: Equatable {
        let monthlyPayment: Double
        let totalPayment: Double
        let totalInterest: Double
        let taxTreatment: TaxTreatment
        let monthlyPaymentToRentRatio: Double?
        let netMonthlyCashFlow: Double?
    }

    /// Tüketici/ihtiyaç kredisinde faiz üzerinden yaygın oranlar (karşılaştırma amacıyla).
    private static let consumerBsmvRate = 0.15
    private static let consumerKkdfRate = 0.15

    /// Taksit = K × [r(1+r)^n] / [(1+r)^n − 1]
    static func monthlyPayment(principal: Double, monthlyRatePercent: Double, termMonths: Int) -> Double {
        guard principal > 0, termMonths > 0 else { return 0 }
        let r = monthlyRatePercent / 100.0
        if r <= 0.0000001 {
            return principal / Double(termMonths)
        }
        let factor = pow(1 + r, Double(termMonths))
        return principal * r * factor / (factor - 1)
    }

    static func calculate(
        scenario: Scenario,
        monthlyRent: Double = 0
    ) -> Result {
        let payment = monthlyPayment(
            principal: scenario.principal,
            monthlyRatePercent: scenario.monthlyRatePercent,
            termMonths: scenario.termMonths
        )
        let total = payment * Double(scenario.termMonths)
        let interest = max(total - scenario.principal, 0)
        let tax = TaxTreatment(
            bsmvOnInterest: 0,
            kkdfOnInterest: 0,
            stampTax: 0,
            mortgageRegistrationFee: 0,
            hypotheticalConsumerTaxOnInterest: interest * (consumerBsmvRate + consumerKkdfRate)
        )
        let rentRatio = monthlyRent > 0 ? payment / monthlyRent : nil
        let cashFlow = monthlyRent > 0 ? monthlyRent - payment : nil
        return Result(
            monthlyPayment: payment,
            totalPayment: total,
            totalInterest: interest,
            taxTreatment: tax,
            monthlyPaymentToRentRatio: rentRatio,
            netMonthlyCashFlow: cashFlow
        )
    }
}
