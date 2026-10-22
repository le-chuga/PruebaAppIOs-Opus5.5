import SwiftUI
import SwiftData

struct AsignaturasView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Asignatura.nombre) private var asignaturas: [Asignatura]
    @State private var mostrarNuevo = false
    @State private var aBorrar: Asignatura?

    var body: some View {
        NavigationStack {
            Group {
                if asignaturas.isEmpty {
                    ContentUnavailableView {
                        Label("Sin asignaturas", systemImage: "books.vertical")
                    } description: {
                        Text("Indica la asignatura y el tema antes de grabar tu primera clase.")
                    } actions: {
                        Button("Añadir asignatura y tema") { mostrarNuevo = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(asignaturas) { asignatura in
                            Section {
                                ForEach(asignatura.temasOrdenados) { tema in
                                    NavigationLink(value: tema) {
                                        FilaTema(tema: tema)
                                    }
                                }
                                .onDelete { indices in
                                    let temas = asignatura.temasOrdenados
                                    indices.forEach { Borrado.tema(temas[$0], en: contexto) }
                                }
                            } header: {
                                HStack {
                                    Text(asignatura.nombre)
                                    Spacer()
                                    Menu {
                                        Button("Borrar asignatura", systemImage: "trash", role: .destructive) {
                                            aBorrar = asignatura
                                        }
                                    } label: {
                                        Image(systemName: "ellipsis.circle")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Asignaturas")
            .navigationDestination(for: Tema.self) { TemaView(tema: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nuevo tema", systemImage: "plus") { mostrarNuevo = true }
                }
            }
            .sheet(isPresented: $mostrarNuevo) { NuevoTemaView().protegido() }
            .confirmationDialog("¿Borrar \(aBorrar?.nombre ?? "")?",
                                isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }),
                                titleVisibility: .visible) {
                Button("Borrar asignatura, temas y grabaciones", role: .destructive) {
                    if let a = aBorrar { Borrado.asignatura(a, en: contexto) }
                    aBorrar = nil
                }
            } message: {
                Text("Se eliminarán de forma permanente de este iPhone.")
            }
        }
    }
}

struct FilaTema: View {
    let tema: Tema
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tema.nombre).font(.headline)
            HStack(spacing: 12) {
                Label("\(tema.sesiones.count)", systemImage: "waveform")
                Label("\(tema.ejemplos.count)", systemImage: "doc.richtext")
                if !tema.sugeridos.isEmpty {
                    Label("\(tema.sugeridos.count)", systemImage: "sparkles")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Nuevo tema

/// Primer paso: el usuario indica asignatura y tema.
struct NuevoTemaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Query(sort: \Asignatura.nombre) private var asignaturas: [Asignatura]

    @State private var asignaturaElegida: Asignatura?
    @State private var nombreAsignatura = ""
    @State private var nombreTema = ""

    private var nombreAsignaturaFinal: String {
        (asignaturaElegida?.nombre ?? nombreAsignatura).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var valido: Bool {
        !nombreAsignaturaFinal.isEmpty && !nombreTema.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Asignatura") {
                    if !asignaturas.isEmpty {
                        Picker("Asignatura", selection: $asignaturaElegida) {
                            Text("Nueva…").tag(Asignatura?.none)
                            ForEach(asignaturas) { Text($0.nombre).tag(Optional($0)) }
                        }
                    }
                    if asignaturaElegida == nil {
                        TextField("Ej.: Bioquímica", text: $nombreAsignatura)
                            .textInputAutocapitalization(.sentences)
                    }
                }
                Section {
                    TextField("Ej.: Tema 3 · Enzimas", text: $nombreTema)
                } header: {
                    Text("Tema")
                } footer: {
                    Text("Después podrás importar apuntes de referencia de este tema (por ejemplo de Wuolah) para que la IA imite su formato.")
                }
            }
            .navigationTitle("Nuevo tema")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crear") { crear() }.disabled(!valido)
                }
            }
        }
    }

    private func crear() {
        let asignatura: Asignatura
        if let elegida = asignaturaElegida {
            asignatura = elegida
        } else if let existente = asignaturas.first(where: {
            $0.nombre.localizedCaseInsensitiveCompare(nombreAsignaturaFinal) == .orderedSame
        }) {
            asignatura = existente
        } else {
            asignatura = Asignatura(nombre: nombreAsignaturaFinal)
            contexto.insert(asignatura)
        }
        let tema = Tema(nombre: nombreTema.trimmingCharacters(in: .whitespacesAndNewlines))
        tema.asignatura = asignatura
        contexto.insert(tema)
        try? contexto.save()
        cerrar()
    }
}
