# Mini Writer (nombre provisional)

Editor nativo Objective-C/UIKit para iPad mini 1, iOS 9.3.5, ARMv7 y jailbreak rootful. Este repositorio contiene una **primera implementación para compilar y probar**, todavía sin validación en hardware. El workflow se ejecuta **solo con `workflow_dispatch`** y no se ha iniciado.

## Estado comprobado y límites

| Componente | Estado |
|---|---|
| Código de app nativa, biblioteca y editor | Implementado en fuente; falta compilar y probar en iPad |
| Autoguardado RTF atómico y reapertura | Implementado en fuente; falta prueba de cierre inesperado en iPad |
| DOCX OOXML/ZIP, PDF TextKit, RTF, TXT | Implementados en fuente; **no validados con archivos exportados por la app** |
| Menú DOCX → PDF → RTF → TXT y compartir nativo | Implementado en fuente; AirDrop real pendiente de iPad |
| ARMv7, paquete `.deb`, símbolos de enlace | Workflow preparado; **no ejecutado** |
| Páginas A4 sucesivas durante la edición | **Pendiente**. El editor usa una hoja A4 centrada que se prolonga verticalmente; el PDF sí crea páginas A4 por contenedores TextKit. No hay saltos visibles entre páginas editables. |
| Numeración automática al pulsar Intro | **Pendiente**. El botón de lista inserta marcadores en los párrafos seleccionados; para continuar una lista, se usa de nuevo el botón. |
| Verificación de DOCX en Word/LibreOffice | **Pendiente**, requiere exportación real y abrir el resultado |

No se presenta este estado como versión funcional validada. El código es una base instalable *si* la compilación manual supera los controles; el recorrido de aceptación requiere pruebas en el iPad.

## Arquitectura

- `DocumentStore`: índice plist en `Documents/MiniWriter/index.plist` y un RTF por documento. Escritura de RTF con `NSDataWritingAtomic`; índice con escritura atómica de plist. Si un RTF queda sin entrada de índice por un cierre inesperado, se recupera al iniciar. UUID estable, carpetas virtuales, papelera y duplicado. `Documents/Exports` contiene las copias elegidas por el usuario. La exportación trabaja sobre una copia del texto atribuido y no modifica el RTF original.
- `EditorController`: `UITextView` de TextKit, selección y portapapeles del sistema, herramientas contextuales, zoom de la hoja independiente de los tamaños de fuente, atajos por `UIKeyCommand`. La hoja visible tiene ancho A4 en puntos PDF, margen de 20 mm y crecimiento vertical continuo para evitar cortes arbitrarios durante la edición.
- `DOCXExporter`: serializa párrafos y tramos de `NSAttributedString` a WordprocessingML; `ZIPWriter` crea un contenedor ZIP válido de entradas sin compresión con CRC32 de zlib. Los prefijos `•\t` y `n.\t` se transforman en numeración OOXML real. Usa A4 y márgenes de 20 mm. No convierte `.doc` ni renombra RTF.
- `PDFExporter`: usa contenedores TextKit de área imprimible A4 por página y dibuja glifos sobre un contexto PDF, sin captura de pantalla.
- `ExportController`: selector compacto con DOCX inicial y `UIActivityViewController` configurado como popover en iPad. La app no puede imponer qué destino aparece primero dentro del panel del sistema.

Se eligió TextKit/UIKit porque Apple lo documenta como motor subyacente de `UITextView` y permite edición enriquecida, selección y diseño tipográfico nativos. [Guía original de TextKit](https://developer.apple.com/library/archive/documentation/StringsTextFonts/Conceptual/TextAndWebiPhoneOS/CustomTextProcessing/CustomTextProcessing.html). Se descartó ZSSRichTextEditor por basarse en HTML/JavaScript y DTRichTextEditor por su grafo de dependencias y motor de entrada propio; no se copia código de esos proyectos. [ZSS](https://github.com/nnhubbard/ZSSRichTextEditor), [DTRichTextEditor](https://github.com/Cocoanetics/DTRichTextEditor).

La disponibilidad de los métodos centrales (`NSAttributedString` RTF, `UIKeyCommand`, `UIGraphicsBeginPDFContextToData`, TextKit y tipografías) se contrastó con las cabeceras del [SDK iOS 9.3 de Theos](https://github.com/theos/sdks). Las plantillas OOXML pasaron un examen de ZIP/XML y una muestra armada con ellas pasó `OpenXmlValidator` de Microsoft Open XML SDK 2.20 sin errores. Estas pruebas **no sustituyen** la compilación, la revisión de símbolos ni la validación de un DOCX generado por la app en iOS 9.3.5.

## Compilación manual desde GitHub

1. Subir este directorio a un repositorio nuevo e independiente, por ejemplo `teivvo-ui/ipad-document-editor`.
2. En GitHub, abrir **Actions → Build Mini Writer ARMv7 → Run workflow**. El asistente no inicia el workflow.
3. Descargar el artifact `MiniWriter-ARMv7-rootful`. Contiene el `.deb` y `symbol-audit.txt`.
4. Confirmar que el job termina en verde. El script verifica paquete rootful, app real en `/Applications/MiniWriter.app`, `Info.plist`, icono, Mach-O ARMv7 de 32 bits y versión mínima no superior a iOS 9.3. La lista de símbolos importados queda en `symbol-audit.txt` para revisión. El workflow usa el SDK 10.3 para enlazar con stubs ARMv7 recuperados del SDK 9.3, siguiendo solo el ajuste de toolchain necesario del [workflow funcional de TubeReplacer](https://github.com/teivvo-ui/tube-replacer-2/blob/experiment/youtube-1.3-auto60/.github/workflows/build-armv7.yml).

**Si falla la compilación**, conservar el log del primer error de Objective-C o enlazado; no instalar un paquete incompleto. El workflow no publica releases ni ejecuta acciones al hacer push.

## Instalación en el iPad

1. Transferir el `.deb` descargado al iPad.
2. Abrirlo con iFile y elegir **Installer**. Debe instalar el paquete `ui.teivvo.miniwriter` (`iphoneos-arm`).
3. Si el icono no aparece, actualizar la caché de iconos mediante respring desde la herramienta de jailbreak habitual.
4. Abrir **Mini Writer**. Los documentos quedan en `Documents/MiniWriter` dentro del contenedor de la app; una actualización con el mismo identificador no debe borrarlos. Antes de desinstalar, guardar copias de documentos importantes.

## Prueba de aceptación en el dispositivo

1. Crear un documento, renombrarlo y escribir tres párrafos en español, incluyendo `á é í ó ú ñ ¿ ¡`.
2. Seleccionar palabras, aplicar negrita, cursiva, subrayado, una fuente y un tamaño diferente. Crear un título y listas de viñetas y números. Cambiar alineación.
3. Probar teclado físico: Cmd+B/I/U/Z/Shift+Z/E/F y selección, copiar, pegar, cortar y seleccionar todo con los comandos estándar de iOS. Verificar que `ñ`, tildes y signos se escriben normalmente.
4. Pegar contenido suficiente para más de dos páginas de PDF. Comprobar desplazamiento, cursor visible y zoom en vertical y horizontal. La edición mostrará una hoja larga; registrar si esto resulta incómodo.
5. Volver a biblioteca, cerrar la app, reabrir y comprobar contenido y estilos. Duplicar, mover de carpeta, buscar, enviar a papelera y recuperar.
6. Exportar. Confirmar orden DOCX, PDF, RTF, TXT y DOCX seleccionado inicialmente. Pulsar **Exportar por AirDrop**, elegir teléfono en la hoja nativa y abrir el archivo. Repetir con PDF. Guardar copia local y verificar `Documents/Exports` mediante iFile o compartición de archivos.
7. Copiar los cuatro archivos exportados al ordenador con un mismo nombre base y ejecutar `python3 tools/validate_exports.py <carpeta> <nombre-base>` tras renombrarlos. Abrir DOCX en Word o LibreOffice; comprobar negrita, cursiva, listas, alineación, títulos y A4. Abrir PDF y verificar varias páginas, márgenes y texto seleccionable. Confirmar que el original RTF permanece intacto.

## Problemas conocidos para la siguiente iteración

- La paginación en pantalla aún no es una secuencia de páginas editables. Evitamos dividir el texto por caracteres o forzar saltos en el documento. Hay que investigar múltiples `NSTextContainer` conectados al mismo `NSTextStorage` con transferencia fiable del primer respondedor y selección entre páginas.
- La barra de formato se adapta a dos filas en vertical; el comportamiento físico y la selección deben ajustarse con pruebas reales.
- Los listados se reconocen por marcadores literales en el RTF. El número no se incrementa automáticamente al pulsar Intro. El DOCX los emite como numeración OOXML.
- La exportación PDF y DOCX se ha implementado pero no se puede certificar sin generar archivos con la app compilada. `validate_exports.py` verifica estructura, texto Unicode y propiedades clave; la inspección visual en Word/LibreOffice sigue siendo obligatoria.
- La comprobación de versión mínima y arquitectura es automática; los símbolos importados se registran para inspección. Un binario que enlace con SDK 10.3 aún necesita prueba en iOS 9.3.5 para descartar un símbolo o comportamiento no disponible.

## Fuentes técnicas

- [Theos: empaquetado](https://theos.dev/docs/packaging) y [SDKs](https://github.com/theos/sdks).
- [Apple: TextKit](https://developer.apple.com/library/archive/documentation/StringsTextFonts/Conceptual/TextAndWebiPhoneOS/CustomTextProcessing/CustomTextProcessing.html), [generación PDF](https://developer.apple.com/library/archive/documentation/2DDrawing/Conceptual/DrawingPrintingiOS/GeneratingPDF/GeneratingPDF.html), [UIActivityViewController](https://developer.apple.com/documentation/uikit/uiactivityviewcontroller).

Licencia del código nuevo: MIT, en `LICENSE`. Iconos creados específicamente para este proyecto.


## Rama experimental: funciones esenciales de formato (0.2.0+format1)

Rama: \`experiment/essential-formatting-v1\`. Esta versión amplía el editor que ya funciona, manteniendo su interfaz de página centrada y barra contextual.

- Selector de familias instaladas (Helvetica, Arial, Georgia, Times New Roman, Courier, Avenir, Palatino, Verdana, Trebuchet MS, filtradas por disponibilidad del sistema).
- Tamaños tipográficos predefinidos de 9 a 36 puntos y tamaño personalizado de 8 a 72.
- Menú **Párrafo**: interlineado 1,0 / 1,15 / 1,5 / 2,0; espacio antes/después del párrafo; aumentar/disminuir sangría.
- Menú **Estilos**: texto normal, título 1 y título 2.
- Menú **Más**: color del texto, resaltado y buscar/reemplazar en todo el documento (Cmd+Shift+F).
- DOCX: propiedades OOXML de interlineado, espaciado, sangrías, colores, resaltado y estilos de títulos.
- RTF: se conserva el almacenamiento local con atributos de texto; PDF: se conserva el renderizado TextKit y sus propiedades.
- No se alteran las rutas de documentos ni el identificador del paquete. El paquete se actualiza sobre MiniWriter 0.1.0, sin borrar archivos de documentos.

**Estado:** código subido para compilación manual; NO está probado ni compilado en iPad. Las exportaciones y el guardado deben verificarse con un documento de varias páginas antes de usar para trabajos importantes. Guardar primero una copia DOCX/RTF de los apuntes actuales.

Prueba recomendada: crear un documento, cambiar familia/tamaño/estilo, seleccionar dos párrafos y configurar interlineado 1,5 + 12 puntos después y sangría; cerrar/reabrir; exportar DOCX, PDF y RTF y comprobar que el aspecto, formatos y las palabras se conservan. Probar buscar/reemplazar en texto con negritas y sin selección. Los menús se muestran desde \`Aa\` → Párrafo/Estilos/Más. Acciones GitHub exclusivamente manuales.

## MiniWriter 0.2.1+toolbar1 — corrección de la barra Aa

Rama de prueba: `experiment/format-toolbar-visibility`, derivada de `experiment/essential-formatting-v1` sin modificar `main`.

El iPad mostró que al pulsar `Aa` la página bajaba, pero la barra quedaba vacía. El origen más probable es el orden de capas: la barra se añadía antes que el `UIScrollView` del documento, por lo que el scroll podía tapar los controles. Ahora la barra se incorpora al final, se coloca explícitamente delante durante el diseño, recibe una elevación de capa y botones con color y fondo definidos. La apertura solicita un layout inmediato.

Verificación manual en el iPad: abrir un documento, pulsar `Aa`; deben verse botones `B I U Fuente Tamaño Título Alinear Lista - + Párrafo Estilos Más` en horizontal. Pulsar `Aa` nuevamente y verificar que la barra se oculta y la hoja vuelve a su posición; abrir `Párrafo` y seleccionar interlineado 1,5. Repetir al seleccionar texto, rotar el iPad y probar el teclado. No confundir el cambio de posición de la hoja con una barra realmente visible.

Esta modificación es de presentación, no de los datos guardados. No se ha ejecutado Actions ni probado el resultado en iPad; las compilaciones siguen siendo `workflow_dispatch` manuales.

## 0.2.2+nativeformat1: formato mediante menú nativo (experimental)

Tras dos builds con el mismo síntoma —al pulsar Aa se separaba la página sin mostrar controles— se deja de utilizar la barra `UIView` personalizada. Aa ahora presenta `UIAlertControllerStyleActionSheet` con las categorías **Texto**, **Párrafo**, **Estilos** y **Más**. Los submenús usan la vista principal, siempre visible, como ancla del popover; no `formatBar` oculto. El menú muestra `Formato · 0.2.2` para identificar que esta versión está efectivamente instalada.

La barra antigua queda oculta y no ocupa alto, incluso al seleccionar texto. Se conservan los atajos, el formato de los documentos, el editor visual y las exportaciones. La selección debe probarse en iPad real. Compilar solo manualmente en la rama `experiment/native-format-menu-v022` (workflow_dispatch). Antes de actualizar, exportar una copia RTF/DOCX de documentos importantes.

**Prueba:** Cydia → Instalado → Mini Writer → 0.2.2+nativeformat1. Pulsar Aa: debe abrir un menú flotante `Formato · 0.2.2` y sin desplazar la hoja. Entrar en Párrafo → Interlineado → 1,5; cambiar una fuente; cerrar/reabrir documento; exportar DOCX/PDF y comprobar resultado. Si no aparece el título 0.2.2, es necesario verificar qué versión/binario está instalado antes de seguir diagnosticando.


## MiniWriter 0.3.0+layouts1 — tres interfaces elegibles

**Rama experimental:** `experiment/layouts-ribbon-bottom-sidebar-v023`. Deriva de la versión 0.2.2 con menú nativo, cuya compilación manual ya fue satisfactoria. La rama `main` y las anteriores siguen intactas.

Las tres referencias del usuario son:

1. **Ribbon superior**: pestañas Inicio/Párrafo/Estilos/Más sobre la hoja y una fila de acciones directas. Las acciones pasan a una segunda línea en anchuras reducidas.
2. **Panel inferior expandible**: barra rápida con negrita/cursiva/subrayado y botón `Herramientas ↑`. Al expandir, muestra pestañas y más controles sobre un panel inferior, reduciendo temporalmente el área del documento sin taparlo.
3. **Barra lateral derecha (PREDETERMINADA)**: inspector de formato con secciones Texto, Párrafo, Estilos y Herramientas. Es desplazable para acceder a todas las funciones sin sacrificar la edición.

La primera vez, y también al actualizar desde versiones antiguas sin una selección guardada, se utiliza **Barra lateral derecha**. El ajuste se cambia exclusivamente desde **Biblioteca → Configuración → Apariencia del editor**, con tres vistas previas esquemáticas. Se guarda en `NSUserDefaults` bajo `MiniWriterEditorLayout` y entra en vigor al abrir un documento, no en medio de la edición actual. En pantalla estrecha (menos de 610 pt), la barra lateral se adapta temporalmente a panel inferior para conservar un ancho legible de página; la preferencia seleccionada no se altera.

### Funcionalidad compartida

Todos los botones de las tres apariencias utilizan el **mismo `EditorController` y `UITextView`**, con los mismos archivos RTF y exportadores DOCX/PDF/RTF/TXT. No se crean copias de los documentos ni se convierte su formato. Las acciones existentes se distribuyen entre pestañas y paneles: fuentes y tamaños, negrita/cursiva/subrayado, alineación, listas, estilos, interlineado, espaciado, sangrías, colores y resaltados, buscar/reemplazar, borrar formato, zoom y deshacer/rehacer (incluidos atajos). La barra principal ya no depende del `UIAlertController` flotante de la versión 0.2.2; algunos **selectores secundarios** (lista de fuentes, tamaños, colores, interlineado) siguen usando menús nativos de iOS 9, pero ahora se anclan a la herramienta elegida, no a la esquina superior.

No se incluyen controles decorativos para funciones nuevas que aún no existen: la pestaña `Más` sustituye a `Insertar`, ya que la inserción de tablas/imágenes no está implementada en el motor. Los ejemplos de diseño son referencias de distribución, no evidencia de que las tablas existan.

### Instrucciones de prueba en el iPad

**No se ha ejecutado GitHub Actions ni se ha probado esta rama en el dispositivo.** El workflow sigue teniendo solo `workflow_dispatch`; el usuario compila manualmente.

1. Exportar copia RTF o DOCX de cualquier documento importante antes de actualizar.
2. Ejecutar manualmente `Build Mini Writer ARMv7` con la rama `experiment/layouts-ribbon-bottom-sidebar-v023`; descargar el artefacto `MiniWriter-ARMv7-rootful` e instalar la versión `0.3.0+layouts1` con iFile.
3. Abrir Biblioteca → Configuración → Apariencia del editor. Confirmar que **Barra lateral derecha** tiene la marca de selección inicialmente.
4. Abrir un documento en horizontal: comprobar barra lateral derecha, categorías y desplazamiento vertical dentro del panel. Aplicar fuente, interlineado, negrita, estilo de título y lista.
5. Volver a Biblioteca, elegir **Ribbon superior**, abrir el mismo documento; pulsar Inicio, Párrafo, Estilos y Más, comprobar que sus botones son operativos.
6. Volver a Configuración, elegir **Panel inferior expandible**, abrir documento; utilizar los controles rápidos, expandir desde `Herramientas ↑`, alternar categorías y contraer desde `Cerrar ↓`. Comprobar que el texto se mantiene visible al escribir.
7. Cerrar y volver a abrir la aplicación: comprobar que la apariencia elegida permanece. Probar rotación, selección de texto y teclado físico español.
8. Exportar DOCX y PDF a través del menú de siempre; comprobar formato y apertura en Word/LibreOffice. Verificar que los documentos siguen intactos tras volver al modo predeterminado.

### Validaciones estáticas nuevas

`tools/check_layouts.py` comprueba la existencia de las tres distribuciones, la preferencia predeterminada, la persistencia desde la biblioteca, y que **cada control enlaza a una acción existente y permitida** del editor. Se ejecuta junto a los controles anteriores antes de compilar en GitHub Actions.

Las comprobaciones de fuente **no sustituyen** una compilación ARMv7 con el SDK Theos ni una prueba real en iOS 9.3.5. Ante un error del workflow, conservar la primera línea `error:` del registro para corregirlo sin tocar `main`.
