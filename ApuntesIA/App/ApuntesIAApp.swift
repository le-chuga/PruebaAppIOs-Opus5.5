import SwiftUI
import SwiftData

@main
struct ApuntesIAApp: App {
    @State private var bloqueo = BloqueoApp()
    @State private var grabadora = Grabadora()
    @State private var procesador = ProcesadorSesiones()
    @Environment(\.scenePhase) private var fase
    @State private var veniaDeFondo = true   // true: también pide Face ID al abrir la app

    private let contenedor: ModelContainer = {
        do {
            return try AlmacenSeguro.crearContenedor()
        } catch {
            fatalError("No se pudo abrir el almacenamiento cifrado: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .protegido()
                .environment(grabadora)
                .environment(procesador)
                .environment(bloqueo)
        }
        .modelContainer(contenedor)
        .onChange(of: fase) { _, nueva in
            switch nueva {
            case .background:
                bloqueo.bloquear()
                veniaDeFondo = true
                AlmacenSeguro.protegerArchivosBaseDatos()
            case .active:
                // Solo se pide Face ID automáticamente al volver del fondo; así, si el usuario
                // cancela el diálogo, no vuelve a aparecer en bucle.
                if veniaDeFondo && bloqueo.bloqueada { Task { await bloqueo.desbloquear() } }
                veniaDeFondo = false
            default:
                break
            }
        }
    }
}

/// Tapa el contenido con la pantalla de bloqueo o con una cortina en el selector de apps.
/// Se aplica a la raíz y a cada hoja modal, porque las hojas se dibujan por encima de la raíz.
struct Protegido: ViewModifier {
    @Environment(BloqueoApp.self) private var bloqueo
    @Environment(\.scenePhase) private var fase

    func body(content: Content) -> some View {
        content.overlay {
            if bloqueo.bloqueada {
                PantallaBloqueo().transition(.opacity)
            } else if fase != .active {
                CortinaPrivacidad()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: bloqueo.bloqueada)
    }
}

extension View {
    func protegido() -> some View { modifier(Protegido()) }
}

struct CortinaPrivacidad: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThickMaterial).ignoresSafeArea()
            Image(systemName: "lock.fill")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
        }
    }
}
