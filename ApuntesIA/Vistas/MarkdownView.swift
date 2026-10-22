import SwiftUI

/// Muestra el Markdown que genera la IA: títulos, viñetas (anidadas), listas numeradas,
/// citas y párrafos con negrita/cursiva/código en línea.
struct MarkdownView: View {
    let texto: String

    private enum Bloque: Hashable {
        case titulo(nivel: Int, texto: String)
        case vineta(nivel: Int, texto: String)
        case numerada(numero: String, texto: String)
        case cita(String)
        case parrafo(String)
        case separador
    }

    private var bloques: [Bloque] {
        texto.components(separatedBy: .newlines).compactMap { lineaOriginal in
            let sangria = lineaOriginal.prefix { $0 == " " || $0 == "\t" }.count
            let linea = lineaOriginal.trimmingCharacters(in: .whitespaces)
            guard !linea.isEmpty else { return nil }
            if linea == "---" || linea == "***" { return .separador }
            if linea.hasPrefix("#") {
                let nivel = linea.prefix { $0 == "#" }.count
                return .titulo(nivel: min(nivel, 4), texto: linea.dropFirst(nivel).trimmingCharacters(in: .whitespaces))
            }
            if linea.hasPrefix("- ") || linea.hasPrefix("* ") || linea.hasPrefix("• ") {
                return .vineta(nivel: sangria / 2, texto: String(linea.dropFirst(2)))
            }
            if let punto = linea.firstIndex(of: "."), linea[..<punto].allSatisfy(\.isNumber),
               !linea[..<punto].isEmpty, linea[linea.index(after: punto)...].hasPrefix(" ") {
                return .numerada(numero: String(linea[..<punto]),
                                 texto: linea[linea.index(after: punto)...].trimmingCharacters(in: .whitespaces))
            }
            if linea.hasPrefix(">") { return .cita(linea.dropFirst().trimmingCharacters(in: .whitespaces)) }
            return .parrafo(linea)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(bloques.enumerated()), id: \.offset) { _, bloque in
                vista(bloque)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func vista(_ b: Bloque) -> some View {
        switch b {
        case .titulo(let nivel, let t):
            Text(enLinea(t))
                .font(nivel == 1 ? .title.bold() : nivel == 2 ? .title3.bold() : .headline)
                .padding(.top, nivel <= 2 ? 10 : 4)
        case .vineta(let nivel, let t):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(nivel == 0 ? "•" : "◦").foregroundStyle(.secondary)
                Text(enLinea(t))
            }
            .padding(.leading, CGFloat(nivel) * 18)
        case .numerada(let n, let t):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(n).").monospacedDigit().foregroundStyle(.secondary)
                Text(enLinea(t))
            }
        case .cita(let t):
            Text(enLinea(t))
                .italic()
                .padding(.leading, 10)
                .overlay(alignment: .leading) { Rectangle().fill(.tint).frame(width: 3) }
        case .parrafo(let t):
            Text(enLinea(t))
        case .separador:
            Divider()
        }
    }

    private func enLinea(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(s)
    }
}
