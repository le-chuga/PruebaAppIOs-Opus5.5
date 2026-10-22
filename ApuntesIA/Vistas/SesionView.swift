import SwiftUI
import SwiftData

struct SesionView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Environment(ProcesadorSesiones.self) private var procesador
    @AppStorage("borrarAudioTrasGenerar") private var borrarAudio = false
    @Bindable var sesion: Sesion

    enum Vista: String, CaseIterable { case apuntes = "Apuntes", transcripcion = "Transcripción" }
    @State private var vista: Vista = .apuntes
    @State private var editando = false
    @State private var confirmarBorrado = false
    @State private var confirmarBorrarAudio = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Vista", selection: $vista) {
                    ForEach(Vista.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)

                estado

                switch vista {
                case .apuntes:
                    if !sesion.apuntes.isEmpty {
                        MarkdownView(texto: sesion.apuntes)
                            .textSelection(.enabled)
                    }
                case .transcripcion:
                    if sesion.transcripcion.isEmpty {
                        Text("Sin transcripción todavía.").foregroundStyle(.secondary)
                    } else {
                        Text(sesion.transcripcion)
                            .font(.callout)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding()
        }
        .navigationTitle(sesion.titulo)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !sesion.apuntes.isEmpty {
                    // Compartir solo ocurre si el usuario lo pide explícitamente.
                    ShareLink(item: sesion.apuntes, subject: Text(sesion.titulo)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
                Menu {
                    Button("Editar apuntes", systemImage: "pencil") { editando = true }
                        .disabled(sesion.estado != .lista)
                    Button("Regenerar apuntes", systemImage: "arrow.clockwise") { reprocesar(regenerar: true) }
                        .disabled(procesador.enCurso(sesion) != nil || sesion.transcripcion.isEmpty)
                    if sesion.archivoAudio != nil {
                        Button("Borrar el audio (conservar apuntes)", systemImage: "waveform.slash") {
                            confirmarBorrarAudio = true
                        }
                    }
                    Divider()
                    Button("Borrar sesión", systemImage: "trash", role: .destructive) { confirmarBorrado = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $editando) {
            EditorApuntes(sesion: sesion).protegido()
        }
        .confirmationDialog("¿Borrar esta sesión?", isPresented: $confirmarBorrado, titleVisibility: .visible) {
            Button("Borrar audio, transcripción y apuntes", role: .destructive) {
                Borrado.sesion(sesion, en: contexto)
                cerrar()
            }
        }
        .confirmationDialog("¿Borrar el audio?", isPresented: $confirmarBorrarAudio, titleVisibility: .visible) {
            Button("Borrar audio", role: .destructive) {
                AlmacenSeguro.borrarAudio(sesion.archivoAudio)
                sesion.archivoAudio = nil
                try? contexto.save()
            }
        } message: {
            Text("La transcripción y los apuntes se conservan. No podrás volver a transcribir esta clase.")
        }
    }

    @ViewBuilder private var estado: some View {
        switch sesion.estado {
        case .lista:
            Label("Generado en el iPhone · \(Formato.duracion(sesion.duracion)) de clase", systemImage: "lock.fill")
                .font(.caption).foregroundStyle(.secondary)
        case .error:
            VStack(alignment: .leading, spacing: 8) {
                Label(sesion.mensajeError ?? "Error desconocido", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("Reintentar") { reprocesar(regenerar: false) }
                    .buttonStyle(.bordered)
                    .disabled(sesion.archivoAudio == nil && sesion.transcripcion.isEmpty)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.1), in: .rect(cornerRadius: 12))
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ProgressView()
                    Text(procesador.enCurso(sesion) ?? "Pendiente de procesar")
                }
                if procesador.enCurso(sesion) == nil {
                    Button("Procesar ahora") { reprocesar(regenerar: false) }.buttonStyle(.bordered)
                } else {
                    Text("Mantén la app abierta; puede tardar unos minutos en clases largas.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.secondary.opacity(0.1), in: .rect(cornerRadius: 12))
        }
    }

    private func reprocesar(regenerar: Bool) {
        if regenerar { sesion.apuntes = "" }
        let borrar = borrarAudio
        Task { await procesador.procesar(sesion, contexto: contexto, borrarAudioAlTerminar: borrar) }
    }
}

struct EditorApuntes: View {
    @Environment(\.dismiss) private var cerrar
    @Environment(\.modelContext) private var contexto
    @Bindable var sesion: Sesion
    @State private var titulo = ""
    @State private var texto = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Título") { TextField("Título", text: $titulo) }
                Section("Apuntes (Markdown)") {
                    TextEditor(text: $texto)
                        .font(.system(.callout, design: .monospaced))
                        .frame(minHeight: 400)
                }
            }
            .navigationTitle("Editar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        sesion.titulo = titulo.isEmpty ? sesion.titulo : titulo
                        sesion.apuntes = texto
                        try? contexto.save()
                        cerrar()
                    }
                }
            }
            .onAppear { titulo = sesion.titulo; texto = sesion.apuntes }
        }
    }
}
