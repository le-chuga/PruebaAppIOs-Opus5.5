import Foundation
import LocalAuthentication
import Observation

/// Bloqueo de la app con Face ID / Touch ID / código del iPhone.
/// Se bloquea al arrancar y cada vez que la app pasa a segundo plano.
@MainActor
@Observable
final class BloqueoApp {

    static let claveActivado = "bloqueoActivado"

    var bloqueada: Bool
    var error: String?
    private var autenticando = false

    var activado: Bool {
        didSet { UserDefaults.standard.set(activado, forKey: Self.claveActivado) }
    }

    init() {
        // Activado por defecto la primera vez.
        if UserDefaults.standard.object(forKey: Self.claveActivado) == nil {
            UserDefaults.standard.set(true, forKey: Self.claveActivado)
        }
        let activo = UserDefaults.standard.bool(forKey: Self.claveActivado)
        self.activado = activo
        self.bloqueada = activo
    }

    func bloquear() {
        if activado { bloqueada = true; error = nil }
    }

    func desbloquear() async {
        guard activado else { bloqueada = false; return }
        guard !autenticando else { return }
        autenticando = true
        defer { autenticando = false }

        let contexto = LAContext()
        contexto.localizedCancelTitle = "Cancelar"
        var errorEval: NSError?
        // .deviceOwnerAuthentication = biometría con respaldo del código del iPhone.
        guard contexto.canEvaluatePolicy(.deviceOwnerAuthentication, error: &errorEval) else {
            // Sin código configurado no hay protección real posible: se avisa al usuario.
            error = "Configura un código en el iPhone (Ajustes › Face ID y código) para proteger tus apuntes."
            bloqueada = false
            return
        }
        do {
            let ok = try await contexto.evaluatePolicy(.deviceOwnerAuthentication,
                                                       localizedReason: "Desbloquea tus apuntes")
            if ok { bloqueada = false; error = nil }
        } catch {
            self.error = "No se ha podido verificar tu identidad."
        }
    }

    var nombreBiometria: String {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch c.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "código del iPhone"
        }
    }
}
