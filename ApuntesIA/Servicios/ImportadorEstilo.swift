import Foundation
import PDFKit
import UniformTypeIdentifiers

/// Lee el texto de unos apuntes que el usuario ha descargado (por ejemplo de Wuolah,
/// con su propia cuenta) para usarlos como modelo de formato. Todo ocurre en el iPhone.
enum ImportadorEstilo {

    static let tiposAdmitidos: [UTType] = [.pdf, .plainText, .utf8PlainText, .rtf]
    static let tamMaximo = 50 * 1024 * 1024   // 50 MB

    enum Fallo: LocalizedError {
        case sinTexto, demasiadoGrande, ilegible
        var errorDescription: String? {
            switch self {
            case .sinTexto: "El archivo no contiene texto seleccionable (puede ser un PDF escaneado)."
            case .demasiadoGrande: "El archivo supera los 50 MB."
            case .ilegible: "No se ha podido leer el archivo."
            }
        }
    }

    static func extraerTexto(de url: URL) throws -> String {
        // Archivo elegido con el selector de iOS: acceso temporal y acotado.
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }

        let tam = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard tam <= tamMaximo else { throw Fallo.demasiadoGrande }

        let tipo = UTType(filenameExtension: url.pathExtension) ?? .data
        let texto: String
        if tipo.conforms(to: .pdf) {
            guard let doc = PDFDocument(url: url) else { throw Fallo.ilegible }
            var paginas: [String] = []
            for i in 0..<doc.pageCount {
                if let t = doc.page(at: i)?.string { paginas.append(t) }
            }
            texto = paginas.joined(separator: "\n")
        } else if tipo.conforms(to: .rtf) {
            let datos = try Data(contentsOf: url)
            let attr = try NSAttributedString(data: datos,
                                              options: [.documentType: NSAttributedString.DocumentType.rtf],
                                              documentAttributes: nil)
            texto = attr.string
        } else {
            texto = try String(contentsOf: url, encoding: .utf8)
        }

        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard limpio.count > 100 else { throw Fallo.sinTexto }
        return limpio
    }

    /// Página de Wuolah que se abre en un navegador aislado (Safari) dentro de la app.
    /// La app no lee ese navegador: tus credenciales y cookies de Wuolah quedan en Safari.
    static let urlWuolah = URL(string: "https://wuolah.com/university")!
}
