import Foundation
import SwiftData
import UIKit
import Observation

/// Orquesta transcripción + generación de apuntes de una sesión y guarda el resultado.
@MainActor
@Observable
final class ProcesadorSesiones {

    /// Mensaje de progreso por sesión (clave: identificador persistente).
    private(set) var progreso: [PersistentIdentifier: String] = [:]
    private(set) var generandoSugerido: Set<PersistentIdentifier> = []
    var error: String?

    func enCurso(_ sesion: Sesion) -> String? { progreso[sesion.persistentModelID] }

    func procesar(_ sesion: Sesion, contexto: ModelContext, borrarAudioAlTerminar: Bool) async {
        let id = sesion.persistentModelID
        guard progreso[id] == nil, let tema = sesion.tema else { return }

        // La pantalla no se apaga mientras trabaja la IA y se pide algo de tiempo extra
        // por si el usuario sale de la app un momento.
        UIApplication.shared.isIdleTimerDisabled = true
        let tareaFondo = UIApplication.shared.beginBackgroundTask(withName: "ProcesarSesion")
        defer {
            progreso[id] = nil
            UIApplication.shared.isIdleTimerDisabled = !progreso.isEmpty
            UIApplication.shared.endBackgroundTask(tareaFondo)
        }

        do {
            if sesion.transcripcion.isEmpty {
                guard let audio = sesion.archivoAudio else { throw Transcriptor.Fallo.audioNoEncontrado }
                sesion.estado = .transcribiendo
                progreso[id] = "Transcribiendo en el iPhone…"
                try? contexto.save()
                sesion.transcripcion = try await Transcriptor.transcribir(audio: AlmacenSeguro.urlAudio(audio))
                try? contexto.save()
            }

            sesion.estado = .generando
            progreso[id] = "Preparando apuntes…"
            let datosTema = ContextoTema(tema)
            let apuntes = try await GeneradorApuntes.apuntesDeSesion(
                transcripcion: sesion.transcripcion, tema: datosTema
            ) { [weak self] mensaje in
                await MainActor.run { self?.progreso[id] = mensaje }
            }
            sesion.apuntes = apuntes
            sesion.estado = .lista
            sesion.mensajeError = nil

            if borrarAudioAlTerminar {
                AlmacenSeguro.borrarAudio(sesion.archivoAudio)
                sesion.archivoAudio = nil
            }
            try? contexto.save()
        } catch {
            sesion.estado = .error
            sesion.mensajeError = GeneradorApuntes.describir(error)
            try? contexto.save()
        }
    }

    func generarSugerido(_ tipo: TipoSugerido, tema: Tema, contexto: ModelContext) async {
        let id = tema.persistentModelID
        guard !generandoSugerido.contains(id) else { return }
        generandoSugerido.insert(id)
        UIApplication.shared.isIdleTimerDisabled = true
        defer {
            generandoSugerido.remove(id)
            UIApplication.shared.isIdleTimerDisabled = !progreso.isEmpty || !generandoSugerido.isEmpty
        }
        do {
            let r = try await GeneradorApuntes.apunteSugerido(tipo, tema: ContextoTema(tema))
            let nuevo = ApunteSugerido(tipo: tipo, contenido: r.texto, basadoSoloEnModelo: r.soloModelo)
            nuevo.tema = tema
            contexto.insert(nuevo)
            try? contexto.save()
        } catch {
            self.error = GeneradorApuntes.describir(error)
        }
    }

    func generando(_ tema: Tema) -> Bool { generandoSugerido.contains(tema.persistentModelID) }
}
