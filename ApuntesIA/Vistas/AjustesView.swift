import SwiftUI
import SwiftData

struct AjustesView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(BloqueoApp.self) private var bloqueo
    @Environment(Grabadora.self) private var grabadora
    @AppStorage("borrarAudioTrasGenerar") private var borrarAudio = false
    @State private var copiaICloud = AlmacenSeguro.incluirEnCopia
    @State private var confirmarBorrarTodo = false
    @State private var borrado = false

    var body: some View {
        @Bindable var bloqueo = bloqueo
        NavigationStack {
            Form {
                Section {
                    Toggle("Bloquear con \(bloqueo.nombreBiometria)", isOn: $bloqueo.activado)
                    Toggle("Borrar el audio tras generar los apuntes", isOn: $borrarAudio)
                    Toggle("Incluir en la copia de iCloud", isOn: $copiaICloud)
                        .onChange(of: copiaICloud) { _, v in AlmacenSeguro.incluirEnCopia = v }
                } header: {
                    Text("Seguridad")
                } footer: {
                    Text("Por defecto tus datos no se copian a iCloud y solo existen en este iPhone. Si activas la copia y quieres que Apple tampoco pueda leerla, activa la Protección de datos avanzada en tu cuenta de Apple.")
                }

                Section("Inteligencia artificial") {
                    let d = GeneradorApuntes.disponibilidad
                    LabeledContent("Apple Intelligence") {
                        Text(d.ok ? "Disponible" : "No disponible").foregroundStyle(d.ok ? .green : .orange)
                    }
                    if !d.ok { Text(d.motivo).font(.footnote).foregroundStyle(.secondary) }
                }

                Section("Cómo se protegen tus datos") {
                    Punto(icono: "iphone", texto: "La transcripción y los apuntes se generan en el propio iPhone. Ningún audio ni texto se envía a servidores.")
                    Punto(icono: "lock.doc", texto: "Grabaciones y apuntes se guardan cifrados con la clave de tu código del iPhone y son ilegibles con el teléfono bloqueado.")
                    Punto(icono: "faceid", texto: "La app se bloquea al salir y se oculta en el selector de apps.")
                    Punto(icono: "eye.slash", texto: "Sin cuentas, sin anuncios, sin analíticas ni rastreo.")
                    Punto(icono: "safari", texto: "Wuolah se abre en Safari aislado: la app no ve tu cuenta ni tus contraseñas.")
                }

                Section {
                    Button("Borrar todos mis datos", role: .destructive) { confirmarBorrarTodo = true }
                        .disabled(grabadora.grabando)
                } footer: {
                    Text("Elimina asignaturas, grabaciones, transcripciones y apuntes de forma permanente.")
                }
            }
            .navigationTitle("Ajustes")
            .confirmationDialog("¿Borrar todos tus datos?", isPresented: $confirmarBorrarTodo, titleVisibility: .visible) {
                Button("Borrar todo", role: .destructive) {
                    try? AlmacenSeguro.borrarTodo(contexto: contexto)
                    borrado = true
                }
            } message: {
                Text("No se puede deshacer.")
            }
            .alert("Datos borrados", isPresented: $borrado) { Button("Aceptar", role: .cancel) {} }
        }
    }
}

private struct Punto: View {
    let icono: String
    let texto: String
    var body: some View {
        Label { Text(texto).font(.callout) } icon: { Image(systemName: icono).foregroundStyle(.tint) }
    }
}
