// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import PDFKit
import UIKit

/// Resmi dilekçe / sözleşme PDF üretimi — markasız, hologramsız A4 çıktı.
final class PDFGenerator {
    private let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private let margin: CGFloat = 48

    /// Şablon ve kullanıcı bilgilerinden resmi evrak görünümünde A4 PDF üretir.
    func generate(template: DocumentTemplate, userInfo: DocumentUserInfo) -> Data {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 5
        paragraphStyle.alignment = .left

        let bodyFont = UIFont(name: "TimesNewRomanPSMT", size: 11)
            ?? UIFont.systemFont(ofSize: 11)
        let titleFont = UIFont(name: "TimesNewRomanPS-BoldMT", size: 13)
            ?? UIFont.boldSystemFont(ofSize: 13)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: bodyFont,
            .foregroundColor: UIColor.black,
            .paragraphStyle: paragraphStyle
        ]

        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: UIColor.black
        ]

        let centerParagraph = NSMutableParagraphStyle()
        centerParagraph.alignment = .center
        centerParagraph.lineSpacing = 4
        let centeredTitleAttributes: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: UIColor.black,
            .paragraphStyle: centerParagraph
        ]

        let title = template.type.rawValue
        let text = template.renderedText(userInfo: userInfo)
        let contentWidth = pageRect.width - margin * 2
        let lines = text.components(separatedBy: "\n")
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        return renderer.pdfData { context in
            var y: CGFloat = 0
            var contentBottom: CGFloat = 0
            var isFirstPage = true

            func startPage() {
                context.beginPage()
                // Resmi evrak: Lokus hologramı / logosu / marka footeri yok.

                if isFirstPage {
                    title.draw(
                        in: CGRect(x: margin, y: margin, width: contentWidth, height: 48),
                        withAttributes: template.type.isPetition ? titleAttributes : centeredTitleAttributes
                    )
                    y = margin + 56
                    isFirstPage = false
                } else {
                    y = margin + 8
                }
                contentBottom = pageRect.height - margin
            }

            startPage()

            for line in lines {
                let displayLine = line.isEmpty ? " " : line
                let attributed = NSAttributedString(string: displayLine, attributes: attributes)
                let lineHeight = ceil(
                    attributed.boundingRect(
                        with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        context: nil
                    ).height
                ) + 2

                if y + lineHeight > contentBottom {
                    startPage()
                }

                attributed.draw(
                    with: CGRect(x: margin, y: y, width: contentWidth, height: lineHeight),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    context: nil
                )
                y += lineHeight
            }
        }
    }

    /// PDF verisini geçici dosyaya yazar ve URL döner.
    func writeToTemporaryFile(data: Data, fileName: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try data.write(to: url)
        return url
    }
}
