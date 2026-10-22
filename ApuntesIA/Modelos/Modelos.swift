import Foundation
import SwiftData

// MARK: - Asignatura

@Model
final class Asignatura {
    var nombre: String
    var creada: Date
    @Relationship(deleteRule: .cascade, inverse: \Tema.asignatura)
    var temas: [Tema] = []

    init(nombre: String) {
        self.nombre = nombre
        self.creada = .now
    }

    var temasOrdenados: [Tema] { temas.sorted { $0.creado < $1.creado } }
}

// MARK: - Tema

/// Un tema de una asignatura. Antes de grabar, el usuario indica asignatura y tema,
/// y puede importar apuntes de ejemplo (por ejemplo, descargados de Wuolah) que la IA
/// usará como modelo de estilo.
@Model
final class Tema {
    var nombre: String
    var creado: Date
    var asignatura: Asignatura?

    @Relationship(deleteRule: .cascade, inverse: \EjemploEstilo.tema)
    var ejemplos: [EjemploEstilo] = []

    @Relationship(deleteRule: .cascade, inverse: \Sesion.tema)
    var sesiones: [Sesion] = []

    @Relationship(deleteRule: .cascade, inverse: \ApunteSugerido.tema)
    var sugeridos: [ApunteSugerido] = []

    init(nombre: String) {
        self.nombre = nombre
        self.creado = .now
    }

    var sesionesOrdenadas: [Sesion] { sesiones.sorted { $0.fecha > $1.fecha } }
    var nombreCompleto: String { "\(asignatura?.nombre ?? "—") · \(nombre)" }
}

// MARK: - Ejemplo de estilo (apuntes importados)

/// Texto de unos apuntes que el usuario ha descargado con su propia cuenta e importado.
/// Se guarda solo en el dispositivo y solo se usa como referencia de formato.
@Model
final class EjemploEstilo {
    var titulo: String
    var texto: String
    /// Descripción breve del formato (títulos, viñetas, definiciones…) que la IA extrae al importar.
    var descripcionEstilo: String?
    var importado: Date
    var tema: Tema?

    init(titulo: String, texto: String) {
        self.titulo = titulo
        self.texto = texto
        self.importado = .now
    }
}

// MARK: - Sesión grabada

enum EstadoSesion: String, Codable {
    case grabada, transcribiendo, generando, lista, error
}

@Model
final class Sesion {
    var titulo: String
    var fecha: Date
    var duracion: TimeInterval
    /// Nombre del archivo de audio dentro del directorio protegido (no ruta absoluta).
    var archivoAudio: String?
    var transcripcion: String
    var apuntes: String
    var estadoRaw: String
    var mensajeError: String?
    var tema: Tema?

    init(titulo: String, duracion: TimeInterval, archivoAudio: String?) {
        self.titulo = titulo
        self.fecha = .now
        self.duracion = duracion
        self.archivoAudio = archivoAudio
        self.transcripcion = ""
        self.apuntes = ""
        self.estadoRaw = EstadoSesion.grabada.rawValue
    }

    var estado: EstadoSesion {
        get { EstadoSesion(rawValue: estadoRaw) ?? .error }
        set { estadoRaw = newValue.rawValue }
    }
}

// MARK: - Apuntes sugeridos

enum TipoSugerido: String, Codable, CaseIterable, Identifiable {
    case resumenTema = "Resumen del tema"
    case conceptosClave = "Conceptos clave"
    case preguntasRepaso = "Preguntas de repaso"
    case esquema = "Esquema para estudiar"

    var id: String { rawValue }

    var icono: String {
        switch self {
        case .resumenTema: "doc.text"
        case .conceptosClave: "key"
        case .preguntasRepaso: "questionmark.bubble"
        case .esquema: "list.bullet.indent"
        }
    }
}

@Model
final class ApunteSugerido {
    var tipoRaw: String
    var contenido: String
    var creado: Date
    /// true si se generó sin sesiones grabadas (solo con el conocimiento general del modelo).
    var basadoSoloEnModelo: Bool
    var tema: Tema?

    init(tipo: TipoSugerido, contenido: String, basadoSoloEnModelo: Bool) {
        self.tipoRaw = tipo.rawValue
        self.contenido = contenido
        self.creado = .now
        self.basadoSoloEnModelo = basadoSoloEnModelo
    }

    var tipo: TipoSugerido { TipoSugerido(rawValue: tipoRaw) ?? .resumenTema }
}
