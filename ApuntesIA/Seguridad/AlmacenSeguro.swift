import Foundation
import SwiftData

/// Gestiona dónde y cómo se guardan los datos del usuario.
///
/// - Todo vive en Application Support, dentro del sandbox de la app.
/// - La base de datos usa protección `.complete`: el archivo está cifrado con una clave
///   derivada del código del iPhone y es ilegible mientras el teléfono está bloqueado.
/// - El audio usa `.completeUnlessOpen` para que una grabación en curso no se corte
///   si el móvil se bloquea en mitad de la clase; en cuanto se cierra el archivo vuelve
///   a estar inaccesible hasta desbloquear.
/// - Por defecto los datos se excluyen de las copias de iCloud, así no salen del iPhone.
enum AlmacenSeguro {

    static let fm = FileManager.default

    static var raiz: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appending(path: "ApuntesIA", directoryHint: .isDirectory)
    }

    static var directorioDatos: URL { raiz.appending(path: "Datos", directoryHint: .isDirectory) }
    static var directorioAudio: URL { raiz.appending(path: "Audio", directoryHint: .isDirectory) }

    static var urlBaseDatos: URL { directorioDatos.appending(path: "apuntes.store") }

    /// Crea los directorios con su clase de protección. Se llama al arrancar.
    static func prepararDirectorios() {
        crear(directorioDatos, proteccion: .complete)
        crear(directorioAudio, proteccion: .completeUnlessOpen)
        aplicarPreferenciaCopia()
    }

    private static func crear(_ url: URL, proteccion: FileProtectionType) {
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true,
                                    attributes: [.protectionKey: proteccion])
        }
        try? fm.setAttributes([.protectionKey: proteccion], ofItemAtPath: url.path)
    }

    // MARK: Copias de seguridad

    static let claveIncluirEnCopia = "incluirEnCopiaICloud"

    static var incluirEnCopia: Bool {
        get { UserDefaults.standard.bool(forKey: claveIncluirEnCopia) } // false por defecto
        set {
            UserDefaults.standard.set(newValue, forKey: claveIncluirEnCopia)
            aplicarPreferenciaCopia()
        }
    }

    static func aplicarPreferenciaCopia() {
        var url = raiz
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = !incluirEnCopia
        try? url.setResourceValues(valores)
    }

    // MARK: Audio

    static func nuevaURLAudio() -> (nombre: String, url: URL) {
        prepararDirectorios()   // por si el directorio no existe todavía
        let nombre = "\(UUID().uuidString).m4a"
        return (nombre, directorioAudio.appending(path: nombre))
    }

    static func urlAudio(_ nombre: String) -> URL {
        // Solo se acepta un nombre de archivo, nunca una ruta, para evitar salir del directorio.
        directorioAudio.appending(path: (nombre as NSString).lastPathComponent)
    }

    static func borrarAudio(_ nombre: String?) {
        guard let nombre else { return }
        try? fm.removeItem(at: urlAudio(nombre))
    }

    /// Tras cerrar la grabación, la sube a protección completa.
    static func endurecerProteccion(de url: URL) {
        try? fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
    }

    // MARK: SwiftData

    static func crearContenedor() throws -> ModelContainer {
        prepararDirectorios()
        let esquema = Schema([Asignatura.self, Tema.self, EjemploEstilo.self, Sesion.self, ApunteSugerido.self])
        let config = ModelConfiguration(
            "ApuntesIA",
            schema: esquema,
            url: urlBaseDatos,
            allowsSave: true,
            cloudKitDatabase: .none   // Nada de sincronización en la nube
        )
        let contenedor = try ModelContainer(for: esquema, configurations: [config])
        protegerArchivosBaseDatos()
        return contenedor
    }

    /// SQLite crea archivos auxiliares (-wal, -shm); también se protegen.
    static func protegerArchivosBaseDatos() {
        guard let archivos = try? fm.contentsOfDirectory(at: directorioDatos, includingPropertiesForKeys: nil) else { return }
        for archivo in archivos {
            try? fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: archivo.path)
        }
    }

    // MARK: Borrado total

    /// Borra todos los datos del usuario: base de datos, audio y archivos temporales.
    @MainActor
    static func borrarTodo(contexto: ModelContext) throws {
        try contexto.delete(model: Asignatura.self)
        try contexto.delete(model: Tema.self)
        try contexto.delete(model: EjemploEstilo.self)
        try contexto.delete(model: Sesion.self)
        try contexto.delete(model: ApunteSugerido.self)
        try contexto.save()

        if let audios = try? fm.contentsOfDirectory(at: directorioAudio, includingPropertiesForKeys: nil) {
            audios.forEach { try? fm.removeItem(at: $0) }
        }
        let tmp = fm.temporaryDirectory
        if let temporales = try? fm.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil) {
            temporales.forEach { try? fm.removeItem(at: $0) }
        }
    }
}
