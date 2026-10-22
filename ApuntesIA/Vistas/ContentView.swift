import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(ProcesadorSesiones.self) private var procesador

    var body: some View {
        TabView {
            Tab("Asignaturas", systemImage: "books.vertical") {
                AsignaturasView()
            }
            Tab("Sugeridos", systemImage: "sparkles") {
                SugeridosView()
            }
            Tab("Ajustes", systemImage: "lock.shield") {
                AjustesView()
            }
        }
        .alert("Algo ha fallado", isPresented: Binding(
            get: { procesador.error != nil },
            set: { if !$0 { procesador.error = nil } }
        )) {
            Button("Aceptar", role: .cancel) {}
        } message: {
            Text(procesador.error ?? "")
        }
    }
}

// MARK: - Pantalla de bloqueo

struct PantallaBloqueo: View {
    @Environment(BloqueoApp.self) private var bloqueo
    @Environment(\.scenePhase) private var fase

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("ApuntesIA")
                .font(.largeTitle.bold())
            Text("Tus apuntes están cifrados en este iPhone.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let error = bloqueo.error {
                Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
            }
            Spacer()
            Button {
                Task { await bloqueo.desbloquear() }
            } label: {
                Label("Desbloquear con \(bloqueo.nombreBiometria)", systemImage: "faceid")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground).ignoresSafeArea())
        .task { if fase == .active { await bloqueo.desbloquear() } }
    }
}

// MARK: - Utilidades compartidas

enum Formato {
    static func duracion(_ t: TimeInterval) -> String {
        let s = Int(t)
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
            : String(format: "%02d:%02d", s / 60, s % 60)
    }
}

/// Borra un tema o asignatura junto con sus archivos de audio.
@MainActor
enum Borrado {
    static func tema(_ tema: Tema, en contexto: ModelContext) {
        tema.sesiones.forEach { AlmacenSeguro.borrarAudio($0.archivoAudio) }
        contexto.delete(tema)
        try? contexto.save()
    }

    static func asignatura(_ a: Asignatura, en contexto: ModelContext) {
        a.temas.forEach { $0.sesiones.forEach { AlmacenSeguro.borrarAudio($0.archivoAudio) } }
        contexto.delete(a)
        try? contexto.save()
    }

    static func sesion(_ s: Sesion, en contexto: ModelContext) {
        AlmacenSeguro.borrarAudio(s.archivoAudio)
        contexto.delete(s)
        try? contexto.save()
    }
}
