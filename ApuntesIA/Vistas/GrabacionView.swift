import SwiftUI
import SwiftData

struct GrabacionView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Environment(Grabadora.self) private var grabadora
    @Environment(ProcesadorSesiones.self) private var procesador
    @AppStorage("borrarAudioTrasGenerar") private var borrarAudio = false

    @State private var confirmarDescartar = false

    var body: some View {
        VStack(spacing: 32) {
            VStack(spacing: 6) {
                Text(grabadora.temaGrabando?.asignatura?.nombre ?? "")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(grabadora.temaGrabando?.nombre ?? "")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 40)

            Spacer()

            Medidor(nivel: grabadora.nivel, activo: grabadora.estado == .grabando)
                .frame(height: 80)

            Text(Formato.duracion(grabadora.tiempo))
                .font(.system(size: 56, weight: .light, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())

            Label(grabadora.estado == .enPausa ? "En pausa" : "Grabando · audio cifrado en el iPhone",
                  systemImage: grabadora.estado == .enPausa ? "pause.fill" : "lock.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 48) {
                Button {
                    confirmarDescartar = true
                } label: {
                    Image(systemName: "trash").font(.title2).frame(width: 64, height: 64)
                }
                .buttonStyle(.bordered).clipShape(Circle())
                .accessibilityLabel("Descartar grabación")

                Button {
                    terminar()
                } label: {
                    Image(systemName: "stop.fill").font(.largeTitle).frame(width: 88, height: 88)
                }
                .buttonStyle(.borderedProminent).tint(.red).clipShape(Circle())
                .accessibilityLabel("Terminar y generar apuntes")

                Button {
                    grabadora.estado == .enPausa ? grabadora.reanudar() : grabadora.pausar()
                } label: {
                    Image(systemName: grabadora.estado == .enPausa ? "play.fill" : "pause.fill")
                        .font(.title2).frame(width: 64, height: 64)
                }
                .buttonStyle(.bordered).clipShape(Circle())
                .accessibilityLabel(grabadora.estado == .enPausa ? "Reanudar" : "Pausar")
            }
            .padding(.bottom, 48)

            Text("Al terminar, la transcripción y los apuntes se generan en el propio iPhone.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal).padding(.bottom)
        }
        .padding(.horizontal)
        .interactiveDismissDisabled()
        .confirmationDialog("¿Descartar la grabación?", isPresented: $confirmarDescartar, titleVisibility: .visible) {
            Button("Descartar y borrar audio", role: .destructive) {
                grabadora.descartar()
                cerrar()
            }
        }
    }

    private func terminar() {
        guard let r = grabadora.detener() else { cerrar(); return }
        let titulo = "Clase del " + Date.now.formatted(.dateTime.day().month(.wide).hour().minute())
        let sesion = Sesion(titulo: titulo, duracion: r.duracion, archivoAudio: r.archivo)
        sesion.tema = r.tema
        contexto.insert(sesion)
        try? contexto.save()
        let borrar = borrarAudio
        Task { await procesador.procesar(sesion, contexto: contexto, borrarAudioAlTerminar: borrar) }
        cerrar()
    }
}

struct Medidor: View {
    let nivel: Float
    let activo: Bool
    private let barras = 24

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(0..<barras, id: \.self) { i in
                let centro = abs(Double(i) - Double(barras - 1) / 2) / (Double(barras) / 2)
                let altura = max(0.08, Double(nivel) * (1 - centro * 0.7))
                Capsule()
                    .fill(activo ? Color.red : Color.secondary)
                    .frame(width: 6, height: 80 * altura)
            }
        }
        .animation(.easeOut(duration: 0.1), value: nivel)
    }
}
