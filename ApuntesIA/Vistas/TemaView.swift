import SwiftUI
import SwiftData
import SafariServices

struct TemaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(Grabadora.self) private var grabadora
    @Environment(ProcesadorSesiones.self) private var procesador
    @Bindable var tema: Tema

    @State private var mostrarWuolah = false
    @State private var mostrarImportador = false
    @State private var mostrarGrabacion = false
    @State private var importando = false
    @State private var errorImportacion: String?

    var body: some View {
        List {
            // Grabar
            Section {
                Button {
                    Task {
                        await grabadora.empezar(tema: tema)
                        if grabadora.grabando { mostrarGrabacion = true }
                    }
                } label: {
                    Label("Grabar clase", systemImage: "record.circle")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(grabadora.grabando)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            // Apuntes de referencia (Wuolah)
            Section {
                if tema.ejemplos.isEmpty {
                    Text("Aún no hay apuntes de referencia. Sin ellos, la IA usará un formato estándar.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                ForEach(tema.ejemplos.sorted { $0.importado < $1.importado }) { ejemplo in
                    NavigationLink {
                        EjemploView(ejemplo: ejemplo)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ejemplo.titulo).lineLimit(1)
                            Text(ejemplo.descripcionEstilo == nil ? "Estilo sin analizar" : "Estilo analizado")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { indices in
                    let lista = tema.ejemplos.sorted { $0.importado < $1.importado }
                    indices.forEach { contexto.delete(lista[$0]) }
                    try? contexto.save()
                }

                Button("Buscar apuntes en Wuolah", systemImage: "safari") { mostrarWuolah = true }
                Button("Importar apuntes descargados", systemImage: "square.and.arrow.down") {
                    mostrarImportador = true
                }
                .disabled(importando)
                if importando {
                    HStack { ProgressView(); Text("Analizando el formato…").foregroundStyle(.secondary) }
                }
            } header: {
                Text("Apuntes de referencia")
            } footer: {
                Text("Busca «\(tema.asignatura?.nombre ?? "") \(tema.nombre)» en Wuolah, descarga el PDF con tu cuenta y luego impórtalo aquí. La IA solo copia el formato y el archivo se queda cifrado en tu iPhone.")
            }

            // Sesiones
            Section("Clases grabadas") {
                if tema.sesiones.isEmpty {
                    Text("Todavía no has grabado ninguna clase de este tema.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                ForEach(tema.sesionesOrdenadas) { sesion in
                    NavigationLink { SesionView(sesion: sesion) } label: { FilaSesion(sesion: sesion) }
                }
                .onDelete { indices in
                    let lista = tema.sesionesOrdenadas
                    indices.forEach { Borrado.sesion(lista[$0], en: contexto) }
                }
            }

            Section {
                NavigationLink {
                    SugeridosTemaView(tema: tema)
                } label: {
                    Label("Apuntes sugeridos por la IA", systemImage: "sparkles")
                }
            }
        }
        .navigationTitle(tema.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $mostrarWuolah) {
            SafariView(url: ImportadorEstilo.urlWuolah).ignoresSafeArea()
        }
        .fileImporter(isPresented: $mostrarImportador,
                      allowedContentTypes: ImportadorEstilo.tiposAdmitidos,
                      allowsMultipleSelection: false) { resultado in
            if case .success(let urls) = resultado, let url = urls.first {
                Task { await importar(url) }
            }
        }
        .fullScreenCover(isPresented: $mostrarGrabacion) {
            GrabacionView().protegido()
        }
        .alert("No se pudo importar", isPresented: Binding(
            get: { errorImportacion != nil }, set: { if !$0 { errorImportacion = nil } })
        ) { Button("Aceptar", role: .cancel) {} } message: { Text(errorImportacion ?? "") }
        .alert("Micrófono", isPresented: Binding(
            get: { grabadora.error != nil }, set: { if !$0 { grabadora.error = nil } })
        ) { Button("Aceptar", role: .cancel) {} } message: { Text(grabadora.error ?? "") }
    }

    private func importar(_ url: URL) async {
        importando = true
        defer { importando = false }
        do {
            let texto = try ImportadorEstilo.extraerTexto(de: url)
            let ejemplo = EjemploEstilo(titulo: url.deletingPathExtension().lastPathComponent, texto: texto)
            ejemplo.tema = tema
            contexto.insert(ejemplo)
            try? contexto.save()
            // El análisis del formato es opcional: si Apple Intelligence no está disponible,
            // se usará igualmente el extracto del documento.
            if let estilo = try? await GeneradorApuntes.describirEstilo(de: texto) {
                ejemplo.descripcionEstilo = estilo
                try? contexto.save()
            }
        } catch {
            errorImportacion = error.localizedDescription
        }
    }
}

struct FilaSesion: View {
    @Environment(ProcesadorSesiones.self) private var procesador
    let sesion: Sesion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(sesion.titulo).font(.headline).lineLimit(1)
            HStack(spacing: 8) {
                Text(sesion.fecha, format: .dateTime.day().month().hour().minute())
                Text("·")
                Text(Formato.duracion(sesion.duracion))
            }
            .font(.caption).foregroundStyle(.secondary)
            switch sesion.estado {
            case .lista: EmptyView()
            case .error:
                Label("Error al procesar", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            default:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(procesador.enCurso(sesion) ?? "Pendiente").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct EjemploView: View {
    let ejemplo: EjemploEstilo
    var body: some View {
        List {
            if let estilo = ejemplo.descripcionEstilo {
                Section("Formato detectado") { MarkdownView(texto: estilo) }
            }
            Section("Texto importado") {
                Text(String(ejemplo.texto.prefix(6_000)) + (ejemplo.texto.count > 6_000 ? "…" : ""))
                    .font(.footnote)
                    .textSelection(.enabled)
            }
        }
        .navigationTitle(ejemplo.titulo)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Navegador Safari aislado: la app no puede leer lo que se hace dentro
/// (sesión, contraseñas, cookies). Las descargas van a la app Archivos.
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        return SFSafariViewController(url: url, configuration: config)
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}
