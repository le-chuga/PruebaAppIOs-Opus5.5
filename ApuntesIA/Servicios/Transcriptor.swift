import Foundation
import AVFoundation
import Speech

/// Transcribe el audio de la clase **en el propio iPhone** con SpeechAnalyzer (iOS 26).
/// El audio no se envía a ningún servidor. La primera vez iOS descarga el modelo de
/// idioma de Apple; después funciona sin conexión.
enum Transcriptor {

    enum Fallo: LocalizedError {
        case idiomaNoDisponible
        case audioNoEncontrado

        var errorDescription: String? {
            switch self {
            case .idiomaNoDisponible: "Este iPhone no tiene transcripción en el dispositivo para el idioma de la clase."
            case .audioNoEncontrado: "No se encuentra el audio de la sesión."
            }
        }
    }

    static func transcribir(audio url: URL, idioma: Locale = Locale(identifier: "es-ES")) async throws -> String {
        guard FileManager.default.fileExists(atPath: url.path) else { throw Fallo.audioNoEncontrado }

        _ = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }

        guard let local = await SpeechTranscriber.supportedLocale(equivalentTo: idioma) else {
            throw Fallo.idiomaNoDisponible
        }
        let transcriptor = SpeechTranscriber(locale: local, preset: .transcription)

        // Descarga (una sola vez) el modelo de voz de Apple si falta.
        if let peticion = try await AssetInventory.assetInstallationRequest(supporting: [transcriptor]) {
            try await peticion.downloadAndInstall()
        }

        let analizador = SpeechAnalyzer(modules: [transcriptor])

        let recolector = Task { () -> String in
            var partes: [String] = []
            for try await resultado in transcriptor.results where resultado.isFinal {
                let texto = String(resultado.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                if !texto.isEmpty { partes.append(texto) }
            }
            return partes.joined(separator: " ")
        }

        let archivo = try AVAudioFile(forReading: url)
        if let ultimo = try await analizador.analyzeSequence(from: archivo) {
            try await analizador.finalizeAndFinish(through: ultimo)
        } else {
            await analizador.cancelAndFinishNow()
        }
        return try await recolector.value
    }
}
