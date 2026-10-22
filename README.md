# ApuntesIA

App para iPhone que graba tus clases y genera apuntes con IA. Todo se hace **dentro del iPhone**: no hay servidores, cuentas, claves de API ni analíticas.

## Qué hace

1. **Indicas asignatura y tema** antes de grabar.
2. **Apuntes de referencia.** Desde el tema puedes abrir Wuolah en un Safari aislado, descargar los apuntes del tema con tu cuenta e importarlos (PDF, TXT o RTF). La IA analiza **el formato** (títulos, viñetas, definiciones…) y lo imita. No copia su contenido.
3. **Grabar clase.** Se puede pausar y sigue grabando con la pantalla apagada. Al terminar:
   - transcripción en el dispositivo con `SpeechAnalyzer` (iOS 26);
   - apuntes con el modelo de Apple Intelligence (`FoundationModels`). Las clases largas se trocean, se extraen las ideas de cada parte y se fusionan en unos apuntes finales en Markdown con la sección «Lo más importante».
4. **Sugeridos.** Por cada tema, la IA genera resumen, glosario de conceptos, preguntas de repaso o esquema. Usa tus clases grabadas. Si aún no hay ninguna, usa su conocimiento general y lo marca con un aviso.

## Seguridad y privacidad

| Medida | Dónde |
|---|---|
| IA y transcripción 100 % en el dispositivo, sin red | `GeneradorApuntes.swift`, `Transcriptor.swift` |
| Archivos cifrados con la clave del código del iPhone (`NSFileProtectionComplete`); el audio usa `completeUnlessOpen` para no cortar una grabación si el móvil se bloquea | `AlmacenSeguro.swift`, entitlement |
| Sin iCloud ni CloudKit; excluido de copias de iCloud salvo que lo actives | `AlmacenSeguro.swift` |
| Bloqueo con Face ID / Touch ID / código al abrir y al volver del fondo, también sobre hojas modales | `BloqueoApp.swift`, `Protegido` |
| Cortina en el selector de apps | `CortinaPrivacidad` |
| Defensa ante inyección de órdenes en el texto transcrito o importado | `reglaSeguridad` |
| ATS estricto, manifiesto de privacidad sin rastreo ni datos recogidos | `project.yml`, `PrivacyInfo.xcprivacy` |
| Wuolah en `SFSafariViewController`: la app no ve tu sesión ni tus contraseñas | `SafariView` |
| Borrar audio tras generar, borrar sesión o borrar todos los datos | Ajustes / sesión |

## Requisitos

- Xcode 26 o posterior y un iPhone con **iOS 26**.
- Para generar apuntes, un iPhone compatible con **Apple Intelligence** (iPhone 15 Pro o posterior) con Apple Intelligence activado. En otros modelos la app graba y transcribe, pero no genera apuntes.
- La primera transcripción descarga el modelo de voz en español de Apple. Después funciona sin conexión.

## Cómo compilar

```bash
brew install xcodegen
cd ApuntesIA
xcodegen generate
open ApuntesIA.xcodeproj
```

En Xcode, en *Signing & Capabilities*, elige tu equipo y cambia `com.tuempresa.apuntesia` por tu propio identificador. Luego ejecútala en un iPhone real. El simulador no tiene micrófono real ni Apple Intelligence.

## Notas

- **Wuolah:** la app no descarga apuntes automáticamente de Wuolah. Sus documentos tienen derechos de autor, exigen iniciar sesión y sus condiciones no permiten la descarga automatizada. Por eso el usuario descarga los PDF él mismo y la app solo los usa en local como guía de formato.
- **PDF escaneados:** no tienen texto seleccionable y no se pueden importar.
- **Procesado:** mantén la app abierta mientras se procesa una clase larga. La pantalla no se apaga durante el procesado.
# PruebaAppIOs-Opus5.5
