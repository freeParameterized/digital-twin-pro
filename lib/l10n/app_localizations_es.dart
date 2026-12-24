// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get commonOk => 'Aceptar';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonSave => 'Guardar';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get commonUndo => 'Deshacer';

  @override
  String get commonUndoCaps => 'DESHACER';

  @override
  String get commonApply => 'Aplicar';

  @override
  String get commonSkip => 'Omitir';

  @override
  String get commonBack => 'Atrás';

  @override
  String get commonDone => 'Listo';

  @override
  String get commonYes => 'Sí';

  @override
  String get commonNo => 'No';

  @override
  String get commonRetry => 'Reintentar';

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonAdd => 'Agregar';

  @override
  String get commonRemove => 'Quitar';

  @override
  String get commonClear => 'Borrar';

  @override
  String get commonNext => 'Siguiente';

  @override
  String get commonPrevious => 'Anterior';

  @override
  String get commonSearch => 'Buscar';

  @override
  String get commonSettings => 'Configuración';

  @override
  String get commonOn => 'Sí';

  @override
  String get commonOff => 'No';

  @override
  String get commonError => 'Error';

  @override
  String commonErrorDetail(String detail) {
    return 'Error: $detail';
  }

  @override
  String get languageSection => 'IDIOMA';

  @override
  String get languageTitle => 'Idioma';

  @override
  String get languageSubtitle =>
      'Textos de la app y los nombres que la IA da a los artículos nuevos';

  @override
  String get languageSystem => 'Idioma del teléfono';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get categoryTools => 'Herramientas';

  @override
  String get categoryHardware => 'Ferretería';

  @override
  String get categoryElectrical => 'Electricidad';

  @override
  String get categoryCraft => 'Manualidades';

  @override
  String get categoryOfficePaper => 'Oficina y papel';

  @override
  String get categoryKitchen => 'Cocina';

  @override
  String get categoryFoodPantry => 'Comida y despensa';

  @override
  String get categoryClothing => 'Ropa';

  @override
  String get categoryLinens => 'Ropa de cama';

  @override
  String get categoryHolidayDecor => 'Fiestas y decoración';

  @override
  String get categoryToysGames => 'Juguetes y juegos';

  @override
  String get categorySportsOutdoor => 'Deportes y aire libre';

  @override
  String get categoryGarden => 'Jardín';

  @override
  String get categoryCleaning => 'Limpieza';

  @override
  String get categoryAutomotive => 'Automotriz';

  @override
  String get categoryHealthPersonal => 'Salud y cuidado personal';

  @override
  String get categoryPaintFinishing => 'Pintura y acabados';

  @override
  String get categoryGeneral => 'General';

  @override
  String get aiUnavailable =>
      'La IA está apagada o no tiene clave. Abre Configuración > IA para agregar tu clave de Claude, Gemini o Grok.';

  @override
  String get loginGoogleBlocked =>
      'El inicio de sesión con Google no funciona dentro de este marco de teléfono. Abre la demo en una pestaña nueva para usar una cuenta real, u omítelo abajo.';

  @override
  String get loginOpenDemo => 'Abrir la demo para iniciar sesión';

  @override
  String get loginWithGoogle => 'Iniciar sesión con Google';

  @override
  String get loginSkip => 'Seguir con la demo / Omitir inicio de sesión';

  @override
  String get loginConfirmAge =>
      'Al hacer clic, confirmas que tienes 18 años o más y aceptas los términos.';

  @override
  String get loginDisclaimer => 'AVISO';

  @override
  String get loginTerms => 'TÉRMINOS Y CONDICIONES';

  @override
  String get aiProviderOff => 'IA apagada';

  @override
  String get aiPhotoUnreadable =>
      'No se pudo leer esta foto. Vuelve a tomarla e inténtalo de nuevo.';

  @override
  String get aiStatusOff =>
      'La IA está apagada. Las fotos se guardan sin reconocimiento.';

  @override
  String aiStatusClaudeReady(String model, String key) {
    return 'Claude $model listo (clave $key)';
  }

  @override
  String get aiStatusClaudeNoKey =>
      'Claude seleccionado, aún sin clave. Escanea o pega una.';

  @override
  String aiStatusGeminiReady(String key) {
    return 'Gemini listo (clave $key)';
  }

  @override
  String get aiStatusGeminiNoKey => 'Gemini seleccionado, aún sin clave.';

  @override
  String get aiModelNoteSonnet =>
      'Predeterminado. Buena visión, cuesta cerca de la mitad que Opus.';

  @override
  String get aiModelNoteOpus =>
      'El mejor reconocimiento en cajas desordenadas. Más lento y más caro.';

  @override
  String get aiModelNoteHaiku =>
      'El más barato y rápido. Más flojo con cajas desordenadas.';

  @override
  String get claudeNoKey =>
      'No hay clave de Claude en este teléfono. Abre Configuración > IA y escanea tu clave.';

  @override
  String get claudeTimeout =>
      'Claude tardó demasiado en responder. La foto está guardada; inténtalo de nuevo.';

  @override
  String get claudeOffline =>
      'Sin conexión con Claude. La foto está guardada; vuelve a escanear cuando tengas conexión.';

  @override
  String get claudeFailed => 'Falló la solicitud a Claude.';

  @override
  String get claudeNoKeyToTest => 'No hay clave para probar.';

  @override
  String get claudeNoConnection => 'Sin conexión con Claude.';

  @override
  String get claudeUnreadable => 'Claude envió una respuesta ilegible.';

  @override
  String get claudeDeclined =>
      'Claude no quiso describir esta foto. Agrega los artículos a mano o vuelve a tomar la foto.';

  @override
  String get claudeOutOfRoom =>
      'A Claude se le acabó el espacio antes de responder. Prueba con menos fotos a la vez.';

  @override
  String get claudeRejected => 'Claude rechazó la solicitud';

  @override
  String claudeRejectedDetail(String detail) {
    return 'Claude rechazó la solicitud: $detail';
  }

  @override
  String get claudeKeyRejected =>
      'Claude rechazó la clave. Escanea una clave nueva en Configuración > IA.';

  @override
  String get claudeModelForbidden =>
      'Esta clave no puede usar ese modelo. Elige otro modelo en Configuración > IA.';

  @override
  String get claudeModelMissing =>
      'Ese modelo no está disponible para esta clave. Elige otro modelo en Configuración > IA.';

  @override
  String get claudeTooLarge =>
      'Las fotos son demasiado grandes para enviarlas. Prueba con menos fotos a la vez.';

  @override
  String get claudeRateLimit =>
      'Se alcanzó el límite de uso de Claude. Esperando para reintentar...';

  @override
  String get claudeBusy =>
      'Claude está ocupado ahora. Inténtalo de nuevo en un minuto.';

  @override
  String claudeErrorStatus(int status) {
    return 'Error de Claude $status';
  }

  @override
  String claudeErrorStatusDetail(int status, String detail) {
    return 'Error de Claude $status: $detail';
  }

  @override
  String get pairInvalid =>
      'El archivo de emparejamiento no tenía una clave válida.';

  @override
  String get pairClaude => 'Claude conectado desde tu PC';

  @override
  String get pairGemini => 'Gemini conectado desde tu PC';

  @override
  String sortAlreadyGrouped(String zones) {
    return 'La estantería ya está agrupada por categoría ($zones).';
  }

  @override
  String sortMergeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count combinaciones',
      one: '1 combinación',
    );
    return '$_temp0 + ';
  }

  @override
  String sortSummary(
      String merges, int moves, int before, int after, String zones) {
    String _temp0 = intl.Intl.pluralLogic(
      moves,
      locale: localeName,
      other: '$moves movimientos',
      one: '1 movimiento',
    );
    return '$merges$_temp0 para agrupar la estantería. Vecinos que coinciden: $before% → $after%. Zonas: $zones';
  }

  @override
  String get sortEmptyZone => 'Vacías';

  @override
  String sortMergeStep(String from, String into, String category) {
    return 'Vacía $from en $into ($category) y luego quita la caja vacía';
  }

  @override
  String get sortGatherEmpty =>
      'Junta las cajas vacías para tener el espacio libre en un solo lugar';

  @override
  String sortGroup(String category) {
    return 'Agrupa las cajas de $category';
  }

  @override
  String get sortBothInPlace => 'las dos quedan en su lugar';

  @override
  String get sortAlreadyOptimized =>
      'El inventario ya está optimizado o no hay movimientos claros.';

  @override
  String get sortSmarterLayout => 'Mejor distribución';

  @override
  String get guestAiBlockedHome =>
      'La IA necesita una clave. Abre Configuración > IA y agrega tu clave de Claude, Gemini o Grok.';

  @override
  String get guestAiBlockedPublic =>
      'La IA necesita tu propia clave. Abre Configuración > IA y agrega una clave de Claude, Gemini o Grok.';

  @override
  String get guestTipTitle => 'Demo para invitados';

  @override
  String get guestTipBody =>
      'Puedes explorar sin iniciar sesión. Llena la estantería con cajas de prueba y arrástralas entre espacios para probar cómo mover el inventario.';

  @override
  String get authIframeBlocked =>
      'El inicio de sesión con Google no funciona dentro de este marco. Abre la demo en una pestaña nueva.';

  @override
  String get authNoIdToken =>
      'Google no devolvió un token de ID. Revisa las huellas SHA de Android y el ID de cliente web.';

  @override
  String get authNotConfigured =>
      'El inicio de sesión con Google no está configurado para este sitio. Usa Seguir con la demo o abre el sitio en su propia pestaña.';

  @override
  String get authConfigError =>
      'Error de configuración: revisa el SHA-1 en Firebase y GOOGLE_WEB_CLIENT_ID en .env.';

  @override
  String authGoogleError(String detail) {
    return 'Error al iniciar sesión con Google: $detail';
  }

  @override
  String get projectPickLocation => 'Elige dónde guardar el proyecto';

  @override
  String get projectPickFolder => 'Selecciona la carpeta del proyecto';

  @override
  String get projectPickCsv => 'Selecciona el archivo CSV para importar';

  @override
  String get exportShareText => 'Exportación del inventario';

  @override
  String get historyTitle => 'Historial de movimientos';

  @override
  String get historySubtitle => '¿Qué pasó antes de este momento?';

  @override
  String get historyEmpty =>
      'Aún no hay movimientos.\nArrastra cajas para ver el historial aquí.';

  @override
  String get historyBack => 'Volver al inventario';

  @override
  String get historyJustNow => 'Ahora mismo';

  @override
  String historyMinutesAgo(int n) {
    return 'hace $n min';
  }

  @override
  String historyHoursAgo(int n) {
    return 'hace $n h';
  }

  @override
  String get toteColorCollapse => 'Contraer';

  @override
  String toteColorBatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cajas',
      one: '1 caja',
    );
    return '$_temp0';
  }

  @override
  String get toteColorBody => 'Cuerpo';

  @override
  String get toteColorAppliesAll => '(se aplica a todas)';

  @override
  String get toteColorLid => 'Tapa';

  @override
  String photoErrorCapturing(String error) {
    return 'Error al tomar la foto: $error';
  }

  @override
  String photoErrorPicking(String error) {
    return 'Error al elegir la foto: $error';
  }

  @override
  String get photoCaptureTitle => 'Foto de la caja';

  @override
  String get photoCamera => 'Cámara';

  @override
  String get photoGallery => 'Galería';

  @override
  String get qrScanTitle => 'Escanear código QR';

  @override
  String get qrScannerUnavailable =>
      'El escáner de cámara solo está disponible en dispositivos móviles.\nEn Windows, usa la entrada manual o sube una imagen QR.';

  @override
  String get qrCameraPreview => 'Vista de cámara';

  @override
  String get qrHowScanned => 'Así se ve al escanear:';

  @override
  String get qrContains => 'El QR contiene:';

  @override
  String get qrCopyJson => 'Copiar JSON';

  @override
  String get qrCopied => 'Copiado al portapapeles';

  @override
  String get qrToteTitle => 'Código QR de la caja';

  @override
  String get qrFloor => 'Piso';

  @override
  String qrRowCol(int row, int col) {
    return 'Fila $row, Col. $col';
  }

  @override
  String get qrPreviewTooltip =>
      'Vista de cámara: cómo se ve el QR al escanear';

  @override
  String get qrExportPng => 'Exportar PNG';

  @override
  String qrShareText(String label) {
    return 'Código QR de la caja $label';
  }

  @override
  String qrExportError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get inputEnterValue => 'Escribe un valor...';

  @override
  String get inputQuantity => 'Cantidad';

  @override
  String get inputTapDismiss => 'Toca para cerrar';

  @override
  String get inputCancelCaps => 'CANCELAR';

  @override
  String get inputConfirmCaps => 'CONFIRMAR';

  @override
  String get wheelAddPhotoTooltip => 'Agregar foto (cámara)';

  @override
  String get wheelTitle => 'Carrete de la caja';

  @override
  String wheelReels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carretes',
      one: '1 carrete',
    );
    return '$_temp0';
  }

  @override
  String get wheelAddReel => 'Agregar carrete';

  @override
  String get invFloor => 'Piso';

  @override
  String invRowCol(String row, String col) {
    return 'Fila $row, Col. $col';
  }

  @override
  String invFloorCol(String alias) {
    return 'Piso col. $alias';
  }

  @override
  String get canvasMergePrompt =>
      'Elige la caja con la que combinar y arrástrala...';

  @override
  String canvasMerged(String from, String to) {
    return '$from combinada con $to';
  }

  @override
  String canvasMsgFloorCol(String slot) {
    return '📦 PISO: col. $slot';
  }

  @override
  String canvasMsgSwap(String a, String b) {
    return '⇄ INTERCAMBIO: $a ↔ $b';
  }

  @override
  String canvasMsgFloorParkedAt(String name, String slot) {
    return '📦 PISO: $name dejada en col. $slot';
  }

  @override
  String canvasMsgDocked(String name) {
    return 'ACOPLADA: $name';
  }

  @override
  String canvasMsgFloorParked(String name) {
    return '📦 PISO: $name dejada';
  }

  @override
  String get canvasSwapBadge => 'INTERCAMBIO';

  @override
  String get canvasView3dIso => '3D ISO';

  @override
  String get canvasViewFront2d => 'FRONTAL 2D';

  @override
  String get canvasFaceQr => 'QR';

  @override
  String get canvasFacePhoto => 'FOTO';

  @override
  String get canvasFaceHidden => 'OCULTO';

  @override
  String get canvasFaceText => 'TEXTO';

  @override
  String get canvasFaceTote => 'CAJA';

  @override
  String get canvasDatabaseBtn => 'BASE DE DATOS';

  @override
  String get canvasSettingsBtn => 'CONFIGURACIÓN';

  @override
  String get canvasPrevRow => 'Fila anterior';

  @override
  String get canvasPrevCol => 'Columna anterior';

  @override
  String get canvasNextCol => 'Columna siguiente';

  @override
  String get canvasNextRow => 'Fila siguiente';

  @override
  String canvasSelectedForQr(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cajas seleccionadas para QR/color',
      one: '1 caja seleccionada para QR/color',
    );
    return '$_temp0';
  }

  @override
  String get canvasSelectionCleared => 'Selección borrada';

  @override
  String canvasSlotsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count espacios seleccionados',
      one: '1 espacio seleccionado',
    );
    return '$_temp0';
  }

  @override
  String canvasAddAll(int count) {
    return 'Agregar todas ($count)';
  }

  @override
  String get canvasDeselect => 'Deseleccionar';

  @override
  String get canvasPhotoFabTooltip => 'Foto (mantén: elegir de la galería)';

  @override
  String get canvasQrBookTooltip => 'Exportar libro QR de varias páginas';

  @override
  String get canvasSelectToteCamera =>
      'Primero selecciona una caja para usar la cámara';

  @override
  String get canvasGuestWandTitle => 'Varita de organización con IA';

  @override
  String canvasTestDataAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Se agregaron $count cajas de prueba. Arrastra una caja a otro espacio para moverla.',
      one:
          'Se agregó 1 caja de prueba. Arrástrala a otro espacio para moverla.',
    );
    return '$_temp0';
  }

  @override
  String get canvasTestDataNone =>
      'No hay espacios vacíos para datos de prueba. Arrastra las cajas existentes entre espacios.';

  @override
  String get canvasOrganizerTitle => 'ORGANIZADOR CON IA';

  @override
  String get canvasOrganizerSubtitle =>
      'Agrupa las cajas por contenido: las categorías pesadas abajo, las vacías juntas, los mínimos movimientos';

  @override
  String get canvasPreviewSort => 'VISTA PREVIA DEL ORDEN';

  @override
  String get canvasPreviewSortDesc =>
      'Agrupa las cajas por categoría; mira los siguientes movimientos con estelas de anillos de Saturno';

  @override
  String get canvasSortAllNow => 'ORDENAR TODO YA';

  @override
  String get canvasSortAllNowDesc =>
      'Aplica todos los movimientos de una vez (nunca se borra ninguna caja)';

  @override
  String get canvasRereadCategories => 'RELEER CATEGORÍAS';

  @override
  String canvasRereadDescAi(String provider) {
    return 'Pide a $provider que recategorice cada caja y luego muestra la vista previa';
  }

  @override
  String get canvasRereadDescOffline =>
      'Recategoriza cada caja según su lista de artículos (sin conexión) y luego muestra la vista previa';

  @override
  String get canvasExplainLogic => 'EXPLICAR LÓGICA';

  @override
  String get canvasExplainLogicDesc =>
      'Descubre cómo decide la IA dónde va cada caja';

  @override
  String canvasRereadingBusy(String provider) {
    return '$provider está releyendo las categorías...';
  }

  @override
  String get canvasGroupingBusy => 'Agrupando las cajas por categoría...';

  @override
  String canvasPreviewBatchNote(String summary, int count) {
    return '$summary\nMostrando las primeras $count; vuelve a ejecutar la vista previa para ver las siguientes.';
  }

  @override
  String canvasSortFailed(String error) {
    return 'Error al ordenar: $error';
  }

  @override
  String get canvasMsgRemoved => '🗑️ QUITADA';

  @override
  String get canvasMsgMerged => '🌀 COMBINADAS';

  @override
  String get canvasMsgSwapped => '🔄 INTERCAMBIO';

  @override
  String get canvasMsgMoved => '📦 MOVIDA';

  @override
  String get canvasMsgUndone => '↩️ DESHECHO';

  @override
  String get canvasHowAiTitle => 'Cómo organiza la IA';

  @override
  String get canvasHowAi1Title => '1. Categorías';

  @override
  String get canvasHowAi1 =>
      'Cada caja recibe una categoría a partir de la lectura de su foto (Claude) o de su lista de artículos (sin conexión). Se guarda, así que al reordenar todo se mantiene estable.';

  @override
  String get canvasHowAi2Title => '2. Zonas';

  @override
  String get canvasHowAi2 =>
      'Cada categoría recibe una tira continua de espacios, en serpentina nivel por nivel desde abajo.';

  @override
  String get canvasHowAi3Title => '3. Pesado abajo, vacías juntas';

  @override
  String get canvasHowAi3 =>
      'Las cajas de herramientas, ferretería y jardín van en los niveles bajos; las cajas vacías se juntan al final como espacio libre.';

  @override
  String get canvasHowAi4Title => '4. Mínimos movimientos';

  @override
  String get canvasHowAi4 =>
      'Las cajas que ya están en su zona se quedan. Los movimientos son intercambios o cambios a espacios vacíos, los mejores primero. Nunca se borra nada.';

  @override
  String get canvasGotItCaps => 'ENTENDIDO';

  @override
  String get canvasMsgDeleted => '🗑️ ELIMINADA';

  @override
  String get canvasMsgUndoShort => '↩️ DESHACER';

  @override
  String get canvasMsgToteNotFound => '⚠️ ERROR: caja no encontrada';

  @override
  String canvasMsgFloorSlot(String slot) {
    return '📦 PISO: espacio $slot';
  }

  @override
  String get canvasMsgFloorFull => '⚠️ PISO LLENO';

  @override
  String get canvasOffSnapTitle => 'SOLTADA FUERA DE LUGAR';

  @override
  String get canvasOffSnapBody =>
      'La caja se soltó fuera de las zonas de encaje. Elige una acción:';

  @override
  String get canvasDeleteCaps => 'ELIMINAR';

  @override
  String get canvasFloorCaps => 'PISO';

  @override
  String get canvasAddTagTitle => 'AGREGAR ETIQUETA';

  @override
  String get canvasAddTagHint => 'Escribe la etiqueta del artículo...';

  @override
  String get canvasCancelCaps => 'CANCELAR';

  @override
  String get canvasAddCaps => 'AGREGAR';

  @override
  String get canvasSelectTotesCaret => 'Primero selecciona cajas (flecha ^)';

  @override
  String get canvasGeneratingPdf => 'Generando PDF...';

  @override
  String canvasFloorCoords(String x, String z) {
    return 'Piso ($x, $z)';
  }

  @override
  String get canvasNoValidQrExport => 'No hay códigos QR válidos para exportar';

  @override
  String get canvasShareQrBook => 'Libro QR de Digital Twin';

  @override
  String canvasExportedPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas exportadas',
      one: '1 página exportada',
    );
    return '$_temp0';
  }

  @override
  String canvasExportError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get canvasSelectToteFirstBang => '¡Primero selecciona una caja!';

  @override
  String canvasCanisterEmpty(String name) {
    return 'El carrete de $name está vacío. ¡Toma una foto!';
  }

  @override
  String get canvasCameraCaps => 'CÁMARA';

  @override
  String canvasFrontPhotoUpdated(String name) {
    return 'Foto frontal actualizada para $name';
  }

  @override
  String canvasPhotoLimit(int max) {
    return 'Esta caja ya tiene $max fotos. Desliza el anillo de fotos para elegir o quitar una.';
  }

  @override
  String get canvasContentsLabel => 'Contenido';

  @override
  String get canvasVoiceInput => 'Entrada por voz';

  @override
  String get canvasNewItem => 'Nuevo artículo';

  @override
  String get canvasNameHint => 'Nombre (p. ej. ~5 tornillos)';

  @override
  String get canvasEditTote => 'Editar caja';

  @override
  String get canvasLabelAlias => 'Etiqueta/Alias';

  @override
  String get canvasEmojisHeader => 'EMOJIS (partículas de rayos X)';

  @override
  String get canvasInventoryQuantities => 'CANTIDADES DEL INVENTARIO';

  @override
  String get canvasAddItemCaps => 'AGREGAR ARTÍCULO';

  @override
  String get canvasVoiceAddItem => 'Agregar artículo por voz';

  @override
  String get canvasApplyChangesCaps => 'APLICAR CAMBIOS';

  @override
  String canvasToteUpdated(String name) {
    return 'Caja actualizada: $name';
  }

  @override
  String get canvasPhotoAddedGallery => '📦 Foto agregada a la galería';

  @override
  String get canvasPhotoSavedOffline =>
      '📦 Foto guardada (modo sin conexión: sin IA)';

  @override
  String get canvasSyncError =>
      'Error de sincronización: caja no encontrada en la base de datos. Intenta actualizar.';

  @override
  String canvasPhotoSavedTo(String bin, String note) {
    return 'Foto guardada en $bin. $note';
  }

  @override
  String canvasReadingBin(String provider, String bin, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
    );
    return '$provider está leyendo $bin ($_temp0)...';
  }

  @override
  String get canvasAiReadFailed => 'La lectura con IA falló; foto guardada.';

  @override
  String canvasNothingListed(String notes) {
    return 'Nada que listar: $notes Foto guardada.';
  }

  @override
  String get canvasNoRecognise =>
      'No se reconocieron artículos. Foto guardada; prueba una foto desde arriba con la tapa abierta.';

  @override
  String canvasCameraError(String message) {
    return 'Error de cámara: tu espacio de trabajo se conservó. ($message)';
  }

  @override
  String get canvasRetryCaps => 'REINTENTAR';

  @override
  String get canvasSelectToteFirst => 'Primero selecciona una caja';

  @override
  String canvasPosition(String location) {
    return 'Posición: $location';
  }

  @override
  String get canvasContentsColon => 'Contenido:';

  @override
  String get canvasInventoryCaps => 'INVENTARIO';

  @override
  String canvasGridSize(int rows, int cols) {
    return 'Cuadrícula de $rows × $cols';
  }

  @override
  String get canvasNoTotesSelected => 'No hay cajas seleccionadas';

  @override
  String canvasToteLoc(String name, String location) {
    return '$name: $location';
  }

  @override
  String canvasMoreCount(int count) {
    return ' (+$count más)';
  }

  @override
  String canvasSelectionLocations(String locations, String more) {
    return 'Selección: $locations$more';
  }

  @override
  String canvasTotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cajas',
      one: '1 caja',
    );
    return '$_temp0';
  }

  @override
  String get canvasShareQrPng => 'Códigos QR de Digital Twin (PNG)';

  @override
  String get canvasShareQrJpeg => 'Códigos QR de Digital Twin (JPEG)';

  @override
  String canvasExportedPng(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos PNG exportados',
      one: '1 archivo PNG exportado',
    );
    return '$_temp0';
  }

  @override
  String canvasExportedJpeg(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos JPEG exportados',
      one: '1 archivo JPEG exportado',
    );
    return '$_temp0';
  }

  @override
  String get canvasNoValidQr => 'No hay códigos QR válidos';

  @override
  String canvasCameraPreviewFor(String name) {
    return 'Vista de cámara — $name';
  }

  @override
  String get canvasFlipbookTitle => 'Álbum QR';

  @override
  String canvasPageOf(int page, int total) {
    return '$page de $total — Selección múltiple';
  }

  @override
  String get consoleTitle => 'CONSOLA DEL SISTEMA';

  @override
  String get consoleDebugOn =>
      'MODO DEPURACIÓN ACTIVADO - Mostrando registros del sistema';

  @override
  String get consoleLogsCleared => 'REGISTROS BORRADOS';

  @override
  String get consoleHelpText => 'Comandos disponibles: debug, clear, help';

  @override
  String get consoleInvalid =>
      'COMANDO NO VÁLIDO: Solo se aceptan comandos \'debug\'';

  @override
  String get consoleCopyTooltip => 'Copiar registros al portapapeles';

  @override
  String get consoleCopied =>
      'Registros de la consola copiados al portapapeles';

  @override
  String get consoleClearTooltip => 'Borrar registros';

  @override
  String get consoleHint => 'Escribe un comando (debug, clear, help)...';

  @override
  String get consoleNoLogs => 'NO HAY REGISTROS DEL SISTEMA';

  @override
  String get profileTitle => 'PERFIL Y PLAN';

  @override
  String get profileUser => 'USUARIO: EXPLORER_01';

  @override
  String get profileFreeBadge => 'NIVEL GRATIS - INSIGNIA DE PRUEBA';

  @override
  String get profileProBadge => 'MODO PRO - FOTONES ILIMITADOS';

  @override
  String get profileReturn => 'VOLVER A LA BASE';

  @override
  String get exportTitle => 'EXPORTACIÓN INTELIGENTE';

  @override
  String get exportOptions => 'OPCIONES DE EXPORTACIÓN';

  @override
  String get exportProjectFolder => 'Carpeta del proyecto actual';

  @override
  String exportProjectFolderSub(String project) {
    return 'Guardar CSV + JSON en $project/data';
  }

  @override
  String get exportExternal => 'Almacenamiento externo / Compartir';

  @override
  String get exportExternalSub =>
      'Elige una ubicación o comparte por correo/WhatsApp';

  @override
  String get exportNoProject => 'Ningún proyecto activo';

  @override
  String get exportDone => '¡Exportado a la carpeta del proyecto!';

  @override
  String exportFailed(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get guestTipMoreBody =>
      'La búsqueda por foto y la varita de organización con IA funcionan con tu propia clave de IA. Agrega una clave de Claude, Gemini o Grok en Configuración > IA. Contacta a soporte para solicitar más funciones.';

  @override
  String get guestTipDismiss => 'Descartar';

  @override
  String guestTipContact(String email) {
    return 'Contactar a soporte: $email';
  }

  @override
  String get guestTipFill => 'Llenar con datos de prueba';

  @override
  String get guestTipLess => 'Menos';

  @override
  String get guestTipMore => 'Más';

  @override
  String get guestTipBulb =>
      'Consejo del demo para invitados — toca para activar';

  @override
  String get guestTipTap => 'Toca';

  @override
  String get tutorialSubscriptTitle => 'NOTACIÓN DE SUBÍNDICES';

  @override
  String get tutorialProTipsTitle => 'CONSEJOS Y TRUCOS PRO';

  @override
  String get tutorialNotationA1 =>
      'Letra = columna, número = fila (o al revés según la configuración)';

  @override
  String get tutorialNotationA34 =>
      'Espacio A, contiene las cajas 3 Y 4 (combinadas)';

  @override
  String get tutorialVisualIndicators => 'INDICADORES VISUALES:';

  @override
  String get tutorialOrangeDot =>
      'Punto naranja = contenido cambiado (movido). Brilla suavemente en la esquina.';

  @override
  String get tutorialCyanDot =>
      'Punto azul cian = cajas combinadas (varias cajas en un espacio).';

  @override
  String get tutorialTipApproxTitle => 'APROXIMACIONES (~)';

  @override
  String get tutorialTipApproxBody =>
      'Usa el botón amarillo ~ para alternar entre cantidades exactas y aproximadas. O di \'unos 5\' al usar la voz.';

  @override
  String get tutorialTipVoiceTitle => 'ENTRADA POR VOZ';

  @override
  String get tutorialTipVoiceBody =>
      'Micrófono junto a la descripción y la cantidad: habla para llenar los campos. Modo Pro: cantidades por voz para inventarios de varios artículos.';

  @override
  String get tutorialTipQrTitle => 'EXPORTAR QR';

  @override
  String get tutorialTipQrBody =>
      'Genera un QR por caja en Base de datos. Activa o desactiva campos en Configuración > Exportar código QR. Usa las flechas ^/v sobre el ojo para seleccionar todo para QR.';

  @override
  String get tutorialTipPanTitle => 'IR A LA SELECCIÓN';

  @override
  String get tutorialTipPanBody =>
      'En modo Base de datos, usa el icono de objetivo para llevar la cámara a la última caja seleccionada.';

  @override
  String get tutorialTipSelectTitle => 'MODO SELECCIONAR CAJA';

  @override
  String get tutorialTipSelectBody =>
      'Usa este modo para tocar rápidamente cualquier caja desde una vista amplia y saltar directo a su registro en la base de datos.';

  @override
  String get tutorialTipAiTitle => 'ORGANIZADOR CON IA';

  @override
  String get tutorialTipAiBody =>
      'La varita mágica analiza tu contenido y sugiere un plan de movimientos físicos para agrupar artículos parecidos.';

  @override
  String get tutorialNext => 'SIGUIENTE';

  @override
  String get tutorialBack => 'ATRÁS';

  @override
  String get tutorialGotIt => 'ENTENDIDO';

  @override
  String get tutorialFinish => 'TERMINAR';

  @override
  String get reviewTitle => '¿Te gusta Digital Twin?';

  @override
  String get reviewSubtitle => '¡Tus comentarios nos ayudan a mejorar!';

  @override
  String get reviewHint => '¿Cómo podemos mejorar?';

  @override
  String get reviewLater => 'DESPUÉS';

  @override
  String get reviewSubmit => 'ENVIAR';

  @override
  String get reviewRateNow => 'CALIFICAR';

  @override
  String get reviewRating1 => '😔 Podemos mejorar';

  @override
  String get reviewRating2 => '🤔 Hay espacio para mejorar';

  @override
  String get reviewRating3 => '😊 Está bien';

  @override
  String get reviewRating4 => '😃 ¡Gran app!';

  @override
  String get reviewRating5 => '🤩 ¡Me encanta!';

  @override
  String get reviewThanksHigh => '¡Gracias por ser parte del futuro!';

  @override
  String get reviewThanksLow => 'Valoramos tu opinión. Vamos a mejorarlo.';

  @override
  String get voiceTitle => 'CANTIDADES POR VOZ';

  @override
  String voiceListening(int seconds) {
    return 'Escuchando... $seconds s';
  }

  @override
  String get voiceParsing => 'Analizando...';

  @override
  String get voiceSpeakPrompt => 'Di tu inventario';

  @override
  String get voiceLimit => 'Sé breve; límite alcanzado';

  @override
  String get voiceEditHint => 'Edita las cantidades y toca Listo:';

  @override
  String get voiceCancel => 'CANCELAR';

  @override
  String get voiceParse => 'ANALIZAR';

  @override
  String get voiceBack => 'ATRÁS';

  @override
  String get voiceDone => 'LISTO';

  @override
  String get aiPanelBadCode =>
      'Esa no es una clave de Claude (sk-ant-...), Gemini (AIza...) ni Grok (xai-...).';

  @override
  String get aiPanelClaudeSaved =>
      'Clave de Claude guardada en el almacén seguro del teléfono.';

  @override
  String get aiPanelGeminiSaved => 'Clave de Gemini guardada.';

  @override
  String get aiPanelPasteTitle => 'Pegar clave de API';

  @override
  String get aiPanelCancel => 'CANCELAR';

  @override
  String get aiPanelSave => 'GUARDAR';

  @override
  String get aiPanelNoKey => 'Aún no hay clave.';

  @override
  String aiPanelConnected(String name) {
    return 'Conectado: $name';
  }

  @override
  String aiPanelSignedInAs(String who) {
    return 'Sesión iniciada como $who';
  }

  @override
  String get aiPanelHeader => 'CONEXIÓN DE IA';

  @override
  String get aiPanelOff => 'Apagada';

  @override
  String get aiPanelModel => 'Modelo';

  @override
  String get aiPanelScanKey => 'ESCANEAR QR DE CLAVE';

  @override
  String get aiPanelPasteKey => 'PEGAR CLAVE';

  @override
  String get aiPanelTest => 'PROBAR';

  @override
  String get aiPanelForgetKey => 'OLVIDAR CLAVE';

  @override
  String get aiPanelKeyRemoved => 'Clave eliminada de este teléfono.';

  @override
  String get aiPanelFastest =>
      'Tu clave se queda en el almacenamiento seguro de este dispositivo, nunca en proyectos ni copias de seguridad. El uso se cobra a tu propia cuenta con ese proveedor.';

  @override
  String get aiPanelAccount => 'CUENTA';

  @override
  String get aiPanelGuest =>
      'Usando como invitado. Todo se queda en este teléfono y funciona sin conexión.';

  @override
  String get aiPanelGoogle => 'INICIAR SESIÓN CON GOOGLE (OPCIONAL)';

  @override
  String get aiPanelSignedIn => 'Sesión iniciada';

  @override
  String get aiPanelSignOut => 'CERRAR SESIÓN';

  @override
  String get aiPanelScanTitle => 'Escanear QR de clave';

  @override
  String get aiPanelScanHint =>
      'Apunta la cámara a un código QR que contenga tu clave.';

  @override
  String get aiPanelStatusOff =>
      'La IA está apagada. Las fotos se guardan sin reconocimiento.';

  @override
  String aiPanelStatusClaudeReady(String model, String key) {
    return 'Claude $model listo (clave $key)';
  }

  @override
  String get aiPanelStatusClaudeNoKey =>
      'Claude seleccionado, aún sin clave. Escanea o pega una.';

  @override
  String aiPanelStatusGeminiReady(String key) {
    return 'Gemini listo (clave $key)';
  }

  @override
  String get aiPanelStatusGeminiNoKey => 'Gemini seleccionado, aún sin clave.';

  @override
  String get aiPanelNoteSonnet =>
      'Predeterminado. Buena visión, cerca de la mitad del costo de Opus.';

  @override
  String get aiPanelNoteOpus =>
      'Mejor reconocimiento en cajas desordenadas. Más lento y cuesta más.';

  @override
  String get aiPanelNoteHaiku =>
      'El más barato y rápido. Más débil en cajas desordenadas.';

  @override
  String get firstRunStep0Title => 'Agregar inventario';

  @override
  String get firstRunStep0Desc =>
      'Toca un espacio vacío del nivel para crear una caja. Arrastra las cajas para moverlas.';

  @override
  String get firstRunStep1Title => 'Rollo de fotos';

  @override
  String get firstRunStep1Desc =>
      'Primero selecciona una caja. El rollo de fotos aparece cuando hay una caja seleccionada: agrega varias fotos por caja.';

  @override
  String get firstRunStep2Title => 'Cámara';

  @override
  String get firstRunStep2Desc =>
      'Primero selecciona una caja y luego usa el botón de la cámara para fotografiar el contenido. La IA puede analizar los artículos.';

  @override
  String get firstRunStep3Title => 'Base de datos';

  @override
  String get firstRunStep3Desc =>
      'Abre la base de datos para editar descripciones y cantidades y administrar todas las cajas. Desliza hacia abajo para ocultarla o arrastra el asa superior para cambiar su tamaño. ¡Pruébalo!';

  @override
  String get firstRunStep4Title => 'Organizador con IA';

  @override
  String get firstRunStep4Desc =>
      'La varita mágica sugiere cómo reorganizar el inventario para agrupar mejor.';

  @override
  String get firstRunHeader => 'RECORRIDO DE FUNCIONES';

  @override
  String firstRunStepOf(int step, int total) {
    return 'Paso $step de $total';
  }

  @override
  String get firstRunSeeHelp =>
      'Mira Ayuda en Configuración para más consejos.';

  @override
  String get firstRunDontShow => 'No volver a mostrar';

  @override
  String get firstRunHelp => 'AYUDA';

  @override
  String get firstRunSkip => 'OMITIR';

  @override
  String get firstRunFinish => 'TERMINAR TUTORIAL';

  @override
  String get firstRunNext => 'SIGUIENTE';

  @override
  String get firstRunGotIt => 'ENTENDIDO';

  @override
  String get sheetVoiceUnavailable =>
      'La búsqueda por voz no está disponible en este dispositivo';

  @override
  String get sheetWandTitle => 'Varita de organización con IA';

  @override
  String get sheetNothingToOrganize =>
      '¡No hay artículos que ordenar! Primero agrega contenido a las cajas.';

  @override
  String sheetAiError(String error) {
    return 'Error de IA: $error';
  }

  @override
  String get sheetPlanTitle => 'Plan de organización con IA';

  @override
  String get sheetPlanEmpty => 'No se identificaron pasos de organización.';

  @override
  String get sheetPoweredByGemini => 'Con tecnología de Google Gemini';

  @override
  String get sheetClose => 'CERRAR';

  @override
  String get sheetBatchColorTitle => 'Color en lote: aplicar a todas las cajas';

  @override
  String get sheetBody => 'Cuerpo';

  @override
  String get sheetLid => 'Tapa';

  @override
  String sheetApplyAll(int count) {
    return 'Aplicar a las $count cajas';
  }

  @override
  String get sheetDatabaseTitle => 'BASE DE DATOS DEL ALMACÉN';

  @override
  String get sheetPanLast => 'Ir a la última selección';

  @override
  String get sheetSelectMode => 'Modo seleccionar caja';

  @override
  String get sheetCollapseAll => 'Contraer todo';

  @override
  String get sheetExpandAll => 'Expandir todo';

  @override
  String get sheetHideFloor => 'Ocultar cajas sueltas';

  @override
  String get sheetShowFloor => 'Mostrar cajas sueltas';

  @override
  String get sheetAddSmart => 'Agregar caja inteligente';

  @override
  String get sheetMagicWand => 'Varita mágica: organizador con IA';

  @override
  String get sheetBatchColorTip => 'Color en lote: aplicar a todas las cajas';

  @override
  String get sheetSearchHint => 'Buscar artículos o ID de caja...';

  @override
  String get sheetVoiceSearch => 'Búsqueda por voz';

  @override
  String sheetToteName(String name) {
    return 'CAJA $name';
  }

  @override
  String get sheetContentsPending => 'CONTENIDO PENDIENTE';

  @override
  String get sheetLabel => 'ETIQUETA: ';

  @override
  String get sheetPhoto => 'Foto';

  @override
  String get sheetQr => 'QR';

  @override
  String get sheetColor => 'Color';

  @override
  String get sheetStyle => 'ESTILO: ';

  @override
  String get sheetXray => 'RAYOS X';

  @override
  String get sheetDetailedDesc => 'DESCRIPCIÓN DETALLADA';

  @override
  String get sheetTapAddDesc => '(Toca para agregar descripción)';

  @override
  String get sheetQuantities => 'CANTIDADES DEL INVENTARIO';

  @override
  String get sheetNoItems => 'Aún no hay artículos';

  @override
  String get sheetVoiceQuantityTip => 'Cantidad por voz';

  @override
  String get sheetAddNewItem => 'AGREGAR ARTÍCULO';

  @override
  String get sheetVoiceAddItem => 'Agregar artículo por voz';

  @override
  String get sheetGenerateQr => 'Generar nuevo código QR';

  @override
  String get sheetEditDescTitle => 'EDITAR DESCRIPCIÓN';

  @override
  String get sheetDescHint => 'Escribe una descripción detallada...';

  @override
  String get sheetVoiceInput => 'Entrada por voz';

  @override
  String get sheetCancel => 'CANCELAR';

  @override
  String get sheetSave => 'GUARDAR';

  @override
  String get sheetAddItemTitle => 'AGREGAR ARTÍCULO';

  @override
  String get sheetItemHint =>
      'Nombre del artículo (p. ej. Camisetas o ~5 Tornillos)';

  @override
  String get sheetAdd => 'AGREGAR';

  @override
  String sheetQtyHint(String item) {
    return 'Escribe la cantidad de $item';
  }

  @override
  String sheetVoiceQtyTitle(String item) {
    return 'Cantidad por voz de $item';
  }

  @override
  String get sheetListening => 'Escuchando...';

  @override
  String get sheetTapMic => 'Toca el micrófono para hablar';

  @override
  String get sheetListen => 'ESCUCHAR';

  @override
  String get sheetVocalButton => 'Agregar cantidades por voz (experimental)';

  @override
  String get sheetLess => 'Menos';

  @override
  String get sheetMore => 'Más';

  @override
  String get sheetVocalHelp =>
      'Di tu inventario de una vez. Ejemplo: \"Tengo unos 5 tornillos, exactamente 2 martillos y como 10 clavos\". La IA lo analiza y agrega los artículos.';

  @override
  String get organizerHeavyLow => 'Pesado: mejor abajo';

  @override
  String get organizerLightHigh => 'Ligero: mejor arriba';

  @override
  String get organizerReleaseDock => 'Suelta para acoplar aquí';

  @override
  String get organizerDragAnySlot => 'Arrástrala a cualquier espacio';

  @override
  String organizerGrabOrAi(int seconds) {
    return 'Agárrala para colocarla, o la IA la coloca en $seconds s';
  }

  @override
  String get organizerDocking => 'Acoplando...';

  @override
  String get organizerMerging => 'Combinando...';

  @override
  String get organizerExecuting => 'Ejecutando...';

  @override
  String get organizerPreviewMode => 'Modo de vista previa';

  @override
  String get organizerTitle => 'ORGANIZADOR CON IA';

  @override
  String get organizerRemove => 'QUITAR';

  @override
  String get organizerActionSwap => 'INTERCAMBIAR';

  @override
  String get organizerActionMove => 'MOVER';

  @override
  String get organizerActionMerge => 'COMBINAR';

  @override
  String get organizerActionRemove => 'QUITAR';

  @override
  String get organizerUndo => 'DESHACER';

  @override
  String get organizerLetAiPlace => 'QUE LA IA LA COLOQUE';

  @override
  String get organizerDockingBtn => 'ACOPLANDO';

  @override
  String get organizerPlaceNow => 'COLOCAR YA';

  @override
  String get organizerApply => 'APLICAR';

  @override
  String get organizerDone => 'LISTO';

  @override
  String get organizerNext => 'SIGUIENTE';

  @override
  String get organizerSkip => 'OMITIR';

  @override
  String get organizerExit => 'SALIR';

  @override
  String get organizerAllApplied =>
      'Se aplicaron todos los\ncambios recomendados.';

  @override
  String get organizerComplete => 'Organización completa';

  @override
  String organizerCounts(int applied, int skipped) {
    return 'Aplicados: $applied  •  Omitidos: $skipped';
  }

  @override
  String get organizerClose => 'CERRAR';

  @override
  String get projectTitle => 'ADMINISTRADOR DE PROYECTOS';

  @override
  String get projectUnsaved => 'SIN GUARDAR';

  @override
  String get projectProcessing => 'Procesando...';

  @override
  String get projectActions => 'ACCIONES';

  @override
  String get projectData => 'DATOS DEL PROYECTO';

  @override
  String get projectRecent => 'PROYECTOS RECIENTES';

  @override
  String projectPathCopied(String path) {
    return 'Ruta copiada: $path';
  }

  @override
  String get projectCopyPath => 'Copiar ruta';

  @override
  String get projectOpenFolder => 'Abrir en el administrador de archivos';

  @override
  String get projectMetaCreated => 'Creado';

  @override
  String get projectMetaModified => 'Última modificación';

  @override
  String get projectMetaTotes => 'Cajas';

  @override
  String get projectMetaDescription => 'Descripción';

  @override
  String get projectSaved => 'Proyecto guardado correctamente';

  @override
  String get projectSaveFailed => 'No se pudo guardar el proyecto';

  @override
  String get projectSaveBtn => 'GUARDAR PROYECTO';

  @override
  String get projectNewBtn => 'NUEVO PROYECTO';

  @override
  String get projectOpenBtn => 'ABRIR PROYECTO';

  @override
  String get projectImportBtn => 'IMPORTAR CSV';

  @override
  String get projectCloseBtn => 'CERRAR PROYECTO';

  @override
  String get projectNoFiles => 'Aún no hay archivos de datos';

  @override
  String get projectImportHint => 'Importa un CSV para comenzar';

  @override
  String get projectNoRecent => 'No hay proyectos recientes';

  @override
  String get projectOpenChip => 'ABIERTO';

  @override
  String get projectNewTitle => 'Nuevo proyecto';

  @override
  String get projectNameLabel => 'Nombre del proyecto';

  @override
  String get projectCancel => 'CANCELAR';

  @override
  String get projectCreate => 'CREAR';

  @override
  String get projectEnterName => 'Escribe un nombre para el proyecto';

  @override
  String projectCreated(String name) {
    return 'Proyecto \"$name\" creado correctamente';
  }

  @override
  String get projectCreateFailed => 'No se pudo crear el proyecto';

  @override
  String projectOpened(String name) {
    return 'Proyecto \"$name\" abierto';
  }

  @override
  String get projectOpenCancelled =>
      'No se pudo abrir el proyecto o se canceló';

  @override
  String get projectOpenFailed => 'No se pudo abrir el proyecto';

  @override
  String projectCsvImported(String file) {
    return 'CSV importado: $file';
  }

  @override
  String get projectImportFailed => 'Importación cancelada o fallida';

  @override
  String get projectUnsavedTitle => 'Cambios sin guardar';

  @override
  String get projectUnsavedBody => '¿Guardar los cambios antes de cerrar?';

  @override
  String get projectDiscard => 'DESCARTAR';

  @override
  String get projectSave => 'GUARDAR';

  @override
  String get projectClosed => 'Proyecto cerrado';

  @override
  String projectRows(int count) {
    return '$count filas';
  }

  @override
  String get projectNoData => 'Sin datos';

  @override
  String get settingsTitle => 'CONFIGURACIÓN';

  @override
  String get settingsTitlePro => 'CONFIGURACIÓN PRO';

  @override
  String get settingsGuestBanner => 'MODO INVITADO: sincronización desactivada';

  @override
  String get settingsOperatorProfile => 'PERFIL DEL OPERADOR';

  @override
  String get settingsGuestOperator => 'OPERADOR INVITADO';

  @override
  String get settingsOfflineMode =>
      'Modo sin conexión / sincronización limitada';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsProModeHeader => 'MODO PRO';

  @override
  String get settingsProModeTitle => 'Modo Pro (funciones de IA)';

  @override
  String get settingsProModeSub =>
      'Desactívalo para ahorrar llamadas a la API (modo sin conexión)';

  @override
  String get settingsProOn => 'Modo Pro activado: funciones de IA habilitadas';

  @override
  String get settingsProOff =>
      'Modo Pro desactivado: modo sin conexión (sin IA)';

  @override
  String get settingsFacilityGrid => 'CUADRÍCULA DE LA INSTALACIÓN';

  @override
  String get settingsRows => 'Filas';

  @override
  String get settingsCols => 'Columnas';

  @override
  String get settingsApplyGrid => 'APLICAR CAMBIO DE CUADRÍCULA';

  @override
  String get settingsSlotLabels => 'ETIQUETAS DE ESPACIOS (A1, B2...)';

  @override
  String get settingsLettersOn => 'Letras en';

  @override
  String get settingsLettersColumns => 'Columnas (A,B,C de izquierda→derecha)';

  @override
  String get settingsLettersRows => 'Filas (A,B,C de abajo→arriba)';

  @override
  String get settingsColumnsCaps => 'COLUMNAS';

  @override
  String get settingsRowsCaps => 'FILAS';

  @override
  String get settingsStartAt => 'Empezar en';

  @override
  String get settingsStartBase => 'Base (abajo = 1/A)';

  @override
  String get settingsStartTop => 'Arriba (arriba = 1/A)';

  @override
  String get settingsBaseBottom => 'BASE (ABAJO)';

  @override
  String get settingsTopCaps => 'ARRIBA';

  @override
  String get settingsColorThemeHeader => 'TEMA DE COLOR (INTERFAZ)';

  @override
  String get settingsColorTheme => 'Tema de color';

  @override
  String get settingsThemeNeon => 'NEÓN';

  @override
  String get settingsThemeCyan => 'CIAN';

  @override
  String get settingsThemeXenon => 'XENÓN';

  @override
  String get settingsThemeAmber => 'ÁMBAR';

  @override
  String get settingsThemeMagenta => 'MAGENTA';

  @override
  String get settingsThemeMinimalist => 'MINIMALISTA';

  @override
  String get settingsThemeTrust => 'CONFIANZA';

  @override
  String get settingsMaterialHeader => 'SISTEMA DE MATERIAL (3D)';

  @override
  String get settingsRackMaterial => 'Material de la estantería';

  @override
  String get settingsMaterialMetalSub => 'METAL (marco de acero)';

  @override
  String get settingsMaterialWoodSub => 'MADERA (marco natural)';

  @override
  String get settingsMaterialPlasticSub => 'PLÁSTICO (tubular)';

  @override
  String get settingsMetal => 'METAL';

  @override
  String get settingsWood => 'MADERA';

  @override
  String get settingsPlastic => 'PLÁSTICO';

  @override
  String get settingsVisualHeader => 'CONFIGURACIÓN VISUAL';

  @override
  String get settingsAutoPan => 'Cámara automática';

  @override
  String get settingsAutoPanSub =>
      'La cámara sigue la selección Siguiente/Anterior';

  @override
  String get settingsEmojis => 'Emojis interactivos';

  @override
  String get settingsEmojisSub =>
      'Física divertida: saltos con rebote, deslizamiento sin fricción';

  @override
  String get settingsResetEmoji => 'Reiniciar física de emojis';

  @override
  String get settingsResetEmojiSub =>
      'Devuelve todos los emojis a sus posiciones iniciales';

  @override
  String get settingsEmojiReset => 'Física reiniciada: ¡los emojis caerán!';

  @override
  String get settingsSoundFx => 'Efectos de sonido';

  @override
  String get settingsSoundFxSub =>
      'Un sonido \'snack\' satisfactorio en las acciones';

  @override
  String get settingsVibration => 'Vibraciones de acción';

  @override
  String get settingsVibrationSub => 'Respuesta táctil al seleccionar y mover';

  @override
  String get settingsFloorTexture => 'Textura del piso';

  @override
  String settingsFloorCurrent(String texture) {
    return 'Actual: $texture';
  }

  @override
  String get settingsFloorVoid => 'VACÍO';

  @override
  String get settingsFloorConcrete => 'CONCRETO';

  @override
  String get settingsFloorVinyl => 'VINILO';

  @override
  String get settingsFloorBlackVoid => 'VACÍO NEGRO';

  @override
  String get settingsFloorVinylLight => 'VINILO (CLARO)';

  @override
  String get settingsToteShape => 'Forma de la caja';

  @override
  String get settingsToteShapeSub =>
      'Caja recta = pared sólida, Trapecio = cajas apilables';

  @override
  String get settingsStyleApplied => 'Estilo aplicado a todas las cajas';

  @override
  String get settingsShapeBox => 'CAJA RECTA';

  @override
  String get settingsShapeTrapezoid => 'CAJA TRAPECIO';

  @override
  String get settingsBodyColor => 'Color de cuerpo predeterminado';

  @override
  String get settingsAppliedNew => 'Se aplica a las cajas nuevas';

  @override
  String get settingsLidColor => 'Color de tapa predeterminado';

  @override
  String get settingsApplyStyleAll => 'APLICAR ESTILO A TODAS LAS CAJAS';

  @override
  String get settingsStyleAppliedBang => '¡Estilo aplicado a todas las cajas!';

  @override
  String get settingsQrHeader => 'EXPORTAR CÓDIGO QR';

  @override
  String get settingsQrAutoUpdate => 'Actualizar ubicaciones QR al mover cajas';

  @override
  String get settingsQrAutoUpdateSub =>
      'Si está activado, la posición del QR (fila/columna/suelta) se actualiza al lugar de llegada cuando se mueven las cajas';

  @override
  String get settingsQrColorSub => 'Colores de cuerpo/tapa';

  @override
  String get settingsQrQuantity => 'Cantidad de artículos';

  @override
  String get settingsQrQuantitySub => 'Cantidades de artículos';

  @override
  String get settingsQrItems => 'Artículos';

  @override
  String get settingsQrItemsSub => 'Nombres de artículos';

  @override
  String get settingsQrDescription => 'Descripción';

  @override
  String get settingsQrDescriptionSub => 'Texto del contenido';

  @override
  String get settingsQrPosition => 'Posición en la estantería';

  @override
  String get settingsQrPositionSub => 'Fila/columna';

  @override
  String get settingsQrWorld => 'Coordenadas del mundo';

  @override
  String get settingsQrWorldSub => 'orphanX/orphanZ (desactivado por defecto)';

  @override
  String get settingsQrPhotoPath =>
      'Enlace a la ruta de la foto frontal (EXPERIMENTAL)';

  @override
  String get settingsQrPhotoPathSub =>
      'La ruta guardada del proyecto aparecerá al escanear el QR; los enlaces a fotos en la nube llegarán pronto';

  @override
  String get settingsExportAllQr => 'EXPORTAR TODOS LOS CÓDIGOS QR';

  @override
  String get settingsExportQrBook => 'EXPORTAR LIBRO QR DE VARIAS PÁGINAS';

  @override
  String get settingsPrintQr => 'IMPRIMIR CÓDIGOS QR';

  @override
  String get settingsProjectMgmt => 'ADMINISTRACIÓN DE PROYECTOS';

  @override
  String get settingsDataHeader => 'DATOS Y LOGÍSTICA';

  @override
  String get settingsSmartExport => 'EXPORTACIÓN INTELIGENTE (CSV + JSON)';

  @override
  String get settingsOpenConsole => 'ABRIR CONSOLA DEL SISTEMA';

  @override
  String get settingsTryTestData =>
      'PROBAR CON DATOS DE PRUEBA (ESTANTERÍA DE PRUEBA)';

  @override
  String get settingsDanger => 'ZONA DE PELIGRO';

  @override
  String get settingsResetWarn =>
      'Reiniciar la instalación borrará todos los metadatos.';

  @override
  String get settingsResetLayout => 'REINICIAR DISPOSICIÓN DE LA INSTALACIÓN';

  @override
  String get settingsHelpAbout => 'AYUDA Y ACERCA DE';

  @override
  String get settingsNomenclature => 'Nomenclatura';

  @override
  String get settingsNomenclatureSub =>
      'Aprende las etiquetas de espacios con subíndice/superíndice (Letraₙᵐ)';

  @override
  String get settingsReplayTour => 'Mostrar el recorrido de funciones otra vez';

  @override
  String get settingsReplayTourSub => 'Repite el tutorial de primer uso';

  @override
  String get settingsReplayTourSnack =>
      'El recorrido de funciones aparecerá cuando regreses.';

  @override
  String get settingsHelp => 'Ayuda';

  @override
  String get settingsHelpSub => 'Guía de referencia rápida';

  @override
  String get settingsAbout => 'Acerca de';

  @override
  String get settingsAboutSub => 'Lanzamiento • Versión 1.0.5';

  @override
  String get settingsRelease => 'LANZAMIENTO';

  @override
  String get settingsAppName => 'Digital Twin Inventory';

  @override
  String get settingsCopyright => '© 2026 Todos los derechos reservados';

  @override
  String get settingsQuickHelp => 'AYUDA RÁPIDA';

  @override
  String get settingsHelpNavTitle => 'NAVEGACIÓN';

  @override
  String get settingsHelpNavBody =>
      '• Toca una caja para seleccionarla\n• Arrastra para mover cajas\n• Pellizca para hacer zoom\n• Desliza con dos dedos para desplazarte';

  @override
  String get settingsHelpCamTitle => 'CONTROLES DE CÁMARA';

  @override
  String get settingsHelpCamBody =>
      '• Usa las flechas ◀ ▶ ▲ ▼ para recorrer las cajas\n• Seleccionar todo (sobre el ojo): toca = seleccionar todo, mantén pulsado = deseleccionar\n• Icono de historial: registro detallado de movimientos\n• El icono del ojo muestra u oculta las etiquetas';

  @override
  String get settingsHelpVoiceTitle => 'VOZ Y QR';

  @override
  String get settingsHelpVoiceBody =>
      '• Micrófono junto a descripción/cantidad para usar la voz\n• El botón amarillo ~ alterna entre exacto y aproximado\n• Genera un QR por caja en Base de datos; exporta todos en Configuración';

  @override
  String get settingsHelpAiTitle => 'FUNCIONES DE IA';

  @override
  String get settingsHelpAiBody =>
      '• Primero selecciona una caja; el botón de cámara escanea el contenido\n• La varita mágica genera un plan de organización\n• El modo rayos X muestra los emojis de los artículos';

  @override
  String get settingsHelpOrgTitle => 'ORGANIZACIÓN CON IA (EXPERIMENTAL)';

  @override
  String get settingsHelpOrgBody =>
      'La función de organización con IA de Gemini es experimental y está en desarrollo. Los resultados pueden variar. Recomendamos llenar las cajas con datos de prueba primero para verificar su comportamiento.';

  @override
  String get settingsHelpColorTitle => 'COLOR Y APARIENCIA';

  @override
  String get settingsHelpColorBody =>
      '• En Configuración → Tema de color, cambia entre NEÓN, CIAN, XENÓN, ÁMBAR, MAGENTA, MINIMALISTA y CONFIANZA para cambiar el brillo de la interfaz.\n• El sistema de material (MADERA / METAL / PLÁSTICO) solo cambia el aspecto de la estantería en 3D, no los colores de la interfaz.\n• El color de cuerpo/tapa predeterminado define la paleta con la que empiezan las cajas nuevas; usa “Aplicar estilo a todas las cajas” para extenderlo a toda la estantería.';

  @override
  String get settingsHelpStartTitle => 'PRIMEROS PASOS';

  @override
  String get settingsHelpStartBody =>
      'Usa \'Abrir estantería de prueba\' en Configuración para probar el organizador con IA, las combinaciones y las animaciones de intercambio con cajas falsas. Tu estantería real no cambia.';

  @override
  String get settingsClose => 'CERRAR';

  @override
  String get settingsNoRackTotes =>
      'No hay cajas en la estantería para exportar';

  @override
  String get settingsExportAllTitle => 'EXPORTAR TODOS LOS CÓDIGOS QR';

  @override
  String settingsExportAllBody(int count) {
    return '$count cajas. Archivos individuales (uno por caja), no PDF. Comparte a una carpeta o por correo.';
  }

  @override
  String get settingsCancel => 'CANCELAR';

  @override
  String get settingsExportBtn => 'EXPORTAR';

  @override
  String get settingsExportReady => 'Exportación lista';

  @override
  String settingsExportError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get settingsGeneratingPdf => 'Generando PDF...';

  @override
  String get settingsNoValidQr => 'No hay códigos QR válidos';

  @override
  String settingsExportedPages(int count) {
    return 'Se exportaron $count páginas';
  }

  @override
  String settingsFloorLabel(String x, String z) {
    return 'Piso ($x, $z)';
  }

  @override
  String get settingsPrintTitle => 'IMPRIMIR CÓDIGOS QR';

  @override
  String get settingsPrintSizes =>
      'Tamaños de etiqueta: 1×1\", 2×2\", Avery 5160 (30/hoja), Otro (personalizado)';

  @override
  String get settingsPrintHint =>
      'Primero exporta como JPEG/PNG y luego imprime desde tu dispositivo.';

  @override
  String get settingsAboutSystem =>
      'Sistema de gestión de inventario 3D\nCon tecnología de Google Gemini IA';

  @override
  String get settingsAboutCopyright =>
      '© 2026 Digital Twin Inventory\nTodos los derechos reservados';

  @override
  String get settingsVersion => 'Versión 1.0.5';

  @override
  String get settingsGridResized => '¡Cuadrícula redimensionada correctamente!';

  @override
  String get settingsDataLoss => 'ADVERTENCIA DE PÉRDIDA DE DATOS';

  @override
  String settingsShrinkWarn(int count) {
    return 'Reducir la cuadrícula ELIMINARÁ de forma permanente $count caja(s) que ya no caben.';
  }

  @override
  String get settingsExportBefore =>
      '¿Quieres exportar tus datos antes de continuar?';

  @override
  String get settingsCannotUndo => 'Esta acción no se puede deshacer.';

  @override
  String get settingsBackupSaved =>
      '¡Copia de seguridad guardada en la carpeta del proyecto!';

  @override
  String get settingsExportBackup => 'EXPORTAR COPIA DE SEGURIDAD';

  @override
  String get settingsDeleteResize => 'ELIMINAR Y REDIMENSIONAR';

  @override
  String settingsGridResizedDeleted(int count) {
    return 'Cuadrícula redimensionada. $count caja(s) eliminada(s).';
  }

  @override
  String settingsTestRefilled(int count) {
    return 'Estantería de prueba rellenada: $count cajas falsas.';
  }

  @override
  String settingsTestOpen(int count) {
    return 'Estantería de prueba abierta: $count cajas falsas. Tu estantería está guardada y sin cambios.';
  }

  @override
  String get settingsTestFail => 'No se pudo abrir la estantería de prueba.';

  @override
  String get settingsMyRack => 'MI ESTANTERÍA';

  @override
  String get settingsRefillTest => 'RELLENAR ESTANTERÍA DE PRUEBA';

  @override
  String get settingsOpenTest => 'ABRIR ESTANTERÍA DE PRUEBA (DATOS FALSOS)';

  @override
  String get settingsBackToMine => 'VOLVER A MI ESTANTERÍA';

  @override
  String get settingsBackOnRack => 'De vuelta en tu estantería.';

  @override
  String get settingsRackReopenFail => 'No se pudo reabrir tu estantería.';

  @override
  String get settingsInTest =>
      'Estás en la estantería de prueba. Nada de aquí toca tus cajas reales.';

  @override
  String get settingsTestBlurb =>
      'Cajas falsas en un proyecto aparte, con pares que VISTA PREVIA DEL ORDEN puede combinar.';

  @override
  String get settingsNoProjectOpen => 'Ningún proyecto abierto';

  @override
  String get settingsOrganizeFolders => 'Organiza los datos con carpetas';

  @override
  String get settingsCreateOrOpen =>
      'Crea o abre un proyecto para administrar archivos';

  @override
  String get settingsOpenManager => 'ABRIR ADMINISTRADOR DE PROYECTOS';

  @override
  String get settingsQrColor => 'Color';

  @override
  String aiStatusGrokReady(String key) {
    return 'Grok listo (clave $key)';
  }

  @override
  String get aiStatusGrokNoKey =>
      'Grok seleccionado, aún sin clave. Escanea o pega una.';

  @override
  String aiPanelStatusGrokReady(String key) {
    return 'Grok listo (clave $key)';
  }

  @override
  String get aiPanelStatusGrokNoKey =>
      'Grok seleccionado, aún sin clave. Escanea o pega una.';

  @override
  String get aiPanelGrokSaved =>
      'Clave de Grok guardada en el almacén seguro del teléfono.';

  @override
  String get aiPanelWebNote =>
      'Las claves de IA se agregan en la app de Android. Esta demo web no guarda claves.';

  @override
  String get pairGrok => 'Grok conectado desde tu PC';

  @override
  String get grokNoKey =>
      'No hay clave de Grok en este teléfono. Abre Configuración > IA y agrega tu clave.';

  @override
  String get grokTimeout =>
      'Grok tardó demasiado en responder. La foto está guardada; inténtalo de nuevo.';

  @override
  String get grokOffline =>
      'Sin conexión con Grok. La foto está guardada; vuelve a escanear cuando tengas conexión.';

  @override
  String get grokUnreadable => 'Grok envió una respuesta ilegible.';

  @override
  String get grokDeclined =>
      'Grok no quiso describir esta foto. Agrega los artículos a mano o vuelve a tomar la foto.';

  @override
  String get grokOutOfRoom =>
      'A Grok se le acabó el espacio antes de responder. Prueba con menos fotos a la vez.';

  @override
  String get grokKeyRejected =>
      'Grok rechazó la clave. Agrega una clave nueva en Configuración > IA.';

  @override
  String get grokRateLimit =>
      'Se alcanzó el límite de uso de Grok. Esperando para reintentar...';

  @override
  String get grokBusy =>
      'Grok está ocupado ahora. Inténtalo de nuevo en un minuto.';

  @override
  String grokError(int status) {
    return 'Error de Grok $status';
  }

  @override
  String grokErrorDetail(int status, String detail) {
    return 'Error de Grok $status: $detail';
  }
}
