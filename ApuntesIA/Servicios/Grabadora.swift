import Foundation
import AVFoundation
import Observation

/// Graba el audio de la clase en un archivo cifrado dentro del sandbox.
/// Sigue grabando con la pantalla apagada (modo de fondo "audio").
@MainActor
@Observable
final class Grabadora {

    enum Estado { case inactiva, grabando, enPausa }

    private(set) var estado: Estado = .inactiva
    private(set) var tiempo: TimeInterval = 0
    private(set) var nivel: Float = 0          // 0…1 para el medidor
    private(set) var temaGrabando: Tema?
    var error: String?

    private var recorder: AVAudioRecorder?
    private var nombreArchivo: String?
    private var temporizador: Timer?
    private var observadorInterrupcion: NSObjectProtocol?

    var grabando: Bool { estado != .inactiva }

    // MARK: Permisos

    func pedirPermiso() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    // MARK: Control

    func empezar(tema: Tema) async {
        guard estado == .inactiva else { return }
        guard await pedirPermiso() else {
            error = "Sin acceso al micrófono. Actívalo en Ajustes › Privacidad › Micrófono."
            return
        }
        do {
            let sesion = AVAudioSession.sharedInstance()
            try sesion.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try sesion.setActive(true)

            let (nombre, url) = AlmacenSeguro.nuevaURLAudio()
            let ajustes: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 22_050,          // suficiente para voz y ocupa poco
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let r = try AVAudioRecorder(url: url, settings: ajustes)
            r.isMeteringEnabled = true
            guard r.record() else {
                throw NSError(domain: "Grabadora", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "El micrófono no ha empezado a grabar"])
            }

            recorder = r
            nombreArchivo = nombre
            temaGrabando = tema
            tiempo = 0
            estado = .grabando
            iniciarTemporizador()
            observarInterrupciones()
        } catch {
            self.error = "No se pudo iniciar la grabación: \(error.localizedDescription)"
            limpiar()
        }
    }

    func pausar() {
        guard estado == .grabando else { return }
        recorder?.pause()
        estado = .enPausa
    }

    func reanudar() {
        guard estado == .enPausa else { return }
        recorder?.record()
        estado = .grabando
    }

    /// Detiene la grabación y devuelve el nombre del archivo y su duración.
    func detener() -> (archivo: String, duracion: TimeInterval, tema: Tema)? {
        guard let recorder, let nombreArchivo, let temaGrabando else { return nil }
        let duracion = recorder.currentTime > 0 ? recorder.currentTime : tiempo
        recorder.stop()
        AlmacenSeguro.endurecerProteccion(de: AlmacenSeguro.urlAudio(nombreArchivo))
        let resultado = (nombreArchivo, max(duracion, tiempo), temaGrabando)
        limpiar()
        return resultado
    }

    /// Descarta la grabación en curso y borra el archivo.
    func descartar() {
        recorder?.stop()
        AlmacenSeguro.borrarAudio(nombreArchivo)
        limpiar()
    }

    // MARK: Internos

    private func iniciarTemporizador() {
        temporizador?.invalidate()
        temporizador = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tic() }
        }
    }

    private func tic() {
        guard let recorder else { return }
        if estado == .grabando {
            tiempo = recorder.currentTime
            recorder.updateMeters()
            let db = recorder.averagePower(forChannel: 0)        // -160…0
            nivel = max(0, min(1, (db + 50) / 50))
        } else {
            nivel = 0
        }
    }

    private func observarInterrupciones() {
        observadorInterrupcion = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] nota in
            guard let info = nota.userInfo,
                  let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let tipo = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            Task { @MainActor in
                guard let self else { return }
                if tipo == .began {
                    self.estado = self.estado == .inactiva ? .inactiva : .enPausa
                } else if let opt = info[AVAudioSessionInterruptionOptionKey] as? UInt,
                          AVAudioSession.InterruptionOptions(rawValue: opt).contains(.shouldResume) {
                    try? AVAudioSession.sharedInstance().setActive(true)
                    self.reanudar()
                }
            }
        }
    }

    private func limpiar() {
        temporizador?.invalidate()
        temporizador = nil
        if let observadorInterrupcion { NotificationCenter.default.removeObserver(observadorInterrupcion) }
        observadorInterrupcion = nil
        recorder = nil
        nombreArchivo = nil
        temaGrabando = nil
        estado = .inactiva
        nivel = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
