import SwiftUI
import SwiftData

/// Apartado "Sugeridos": material de estudio que la IA prepara para cada tema.
struct SugeridosView: View {
    @Query(sort: \Tema.creado, order: .reverse) private var temas: [Tema]

    var body: some View {
        NavigationStack {
            Group {
                if temas.isEmpty {
                    ContentUnavailableView("Sin temas",
                                           systemImage: "sparkles",
                                           description: Text("Crea una asignatura y un tema para que la IA te prepare material de estudio."))
                } else {
                    List(temas) { tema in
                        NavigationLink { SugeridosTemaView(tema: tema) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tema.nombre).font(.headline)
                                Text(tema.asignatura?.nombre ?? "").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Apuntes sugeridos")
        }
    }
}

struct SugeridosTemaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(ProcesadorSesiones.self) private var procesador
    @Bindable var tema: Tema

    private var hayMaterial: Bool { tema.sesiones.contains { $0.estado == .lista } }

    var body: some View {
        List {
            Section {
                ForEach(TipoSugerido.allCases) { tipo in
                    Button {
                        Task { await procesador.generarSugerido(tipo, tema: tema, contexto: contexto) }
                    } label: {
                        Label("Generar \(tipo.rawValue.lowercased())", systemImage: tipo.icono)
                    }
                    .disabled(procesador.generando(tema))
                }
                if procesador.generando(tema) {
                    HStack { ProgressView(); Text("La IA está preparando el material…").foregroundStyle(.secondary) }
                }
            } header: {
                Text("Generar")
            } footer: {
                Text(hayMaterial
                     ? "Se basa en los apuntes de tus clases grabadas de este tema."
                     : "Aún no hay clases grabadas: la IA usará sus conocimientos generales. Revísalo con tu material de clase.")
            }

            if !tema.sugeridos.isEmpty {
                Section("Generados") {
                    ForEach(tema.sugeridos.sorted { $0.creado > $1.creado }) { s in
                        NavigationLink { DetalleSugerido(sugerido: s) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Label(s.tipo.rawValue, systemImage: s.tipo.icono)
                                Text(s.creado, format: .dateTime.day().month().hour().minute())
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { indices in
                        let lista = tema.sugeridos.sorted { $0.creado > $1.creado }
                        indices.forEach { contexto.delete(lista[$0]) }
                        try? contexto.save()
                    }
                }
            }
        }
        .navigationTitle(tema.nombre)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DetalleSugerido: View {
    let sugerido: ApunteSugerido
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if sugerido.basadoSoloEnModelo {
                    Label("Generado sin tus apuntes de clase. Puede contener errores: compruébalo.",
                          systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                MarkdownView(texto: sugerido.contenido).textSelection(.enabled)
            }
            .padding()
        }
        .navigationTitle(sugerido.tipo.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: sugerido.contenido) { Image(systemName: "square.and.arrow.up") }
        }
    }
}
