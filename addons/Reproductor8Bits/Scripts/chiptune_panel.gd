@tool
extends Control

@onready var lista_partituras: ItemList = $VBoxContainer/ItemList
@onready var btn_recargar: Button = $VBoxContainer/HBoxContainer/BtnRecargar # Un botón opcional para refrescar la lista
@onready var btn_catalogo: Button = $VBoxContainer/HBoxContainer/BtnCatalogo
@onready var btn_play: Button = $VBoxContainer/HBoxContainer/BtnPlay
@onready var btn_stop: Button = $VBoxContainer/HBoxContainer/BtnStop
@onready var btn_nuevo: Button = $VBoxContainer/HBoxContainer/BtnNuevo
@onready var btn_editar: Button = $VBoxContainer/HBoxContainer/BtnEditarPartitura
@onready var btn_eliminar: Button = $VBoxContainer/HBoxContainer/BtnBorrarPartitura
@onready var btn_donar: Button = $VBoxContainer/HBoxContainer/BtnDonar
@onready var reproductor_preview: AudioStreamPlayer = $ReproductorPreview

var urldonacion = ChiptuneConfig.Donacion_PayPal

# La carpeta donde el usuario guardará sus archivos .tres
@export var ruta_partituras: String = ChiptuneConfig.PARTITURAS_PATH

# Referencia al plugin principal para acceder a la interfaz (Solución definitiva para Godot 4.0 que genera conflictos al intentar usar EditorPlugin)
var editor_plugin_ref: EditorPlugin

# Instancia temporal para usar las matemáticas de horneado (sin agregarlo a la escena)
var motor_temporal: Node

# Llamado cuando los nodos entran al árbol de escenas por primera vez
func _ready():
	# 1. Cargamos el script del motor solo para usar sus fórmulas matemáticas, de esta manera el motor del reproductor de Chiptune Player se reutiliza y el audio que se escucha en ese momento es como se escuchará en el juego al ejecutarse
	var ScriptMotor = preload("res://addons/Reproductor8Bits/Scripts/chiptune_player.gd")
	motor_temporal = ScriptMotor.new()
	
	if btn_recargar and not btn_recargar.pressed.is_connected(actualizar_lista):
		btn_recargar.pressed.connect(actualizar_lista)
	if btn_catalogo and not btn_catalogo.pressed.is_connected(_on_editar_catalogo_pressed):
		btn_catalogo.pressed.connect(_on_editar_catalogo_pressed)
	if btn_play and not btn_play.pressed.is_connected(_on_play_pressed):
		btn_play.pressed.connect(_on_play_pressed)
	if btn_stop and not btn_stop.pressed.is_connected(_on_stop_pressed):
		btn_stop.pressed.connect(_on_stop_pressed)
	if btn_nuevo and not btn_nuevo.pressed.is_connected(_on_nuevo_pressed):
		btn_nuevo.pressed.connect(_on_nuevo_pressed)
	if btn_editar and not btn_editar.pressed.is_connected(_on_editar_pressed):
		btn_editar.pressed.connect(_on_editar_pressed)
	if btn_eliminar and not btn_eliminar.pressed.is_connected(_on_eliminar_pressed):
		btn_eliminar.pressed.connect(_on_eliminar_pressed)
	if btn_donar and not btn_donar.pressed.is_connected(_on_donar_pressed):
		btn_donar.pressed.connect(_on_donar_pressed)
	if lista_partituras and not lista_partituras.item_activated.is_connected(_on_item_doble_click):
		lista_partituras.item_activated.connect(_on_item_doble_click)

	# Llenamos la lista al cargar el plugin
	actualizar_lista()

func actualizar_lista() -> void:
	if not lista_partituras: return
	
	lista_partituras.clear()
	var dir = DirAccess.open("res://")
	if not dir.dir_exists(ruta_partituras):
		dir.make_dir(ruta_partituras)
		return

	dir = DirAccess.open(ruta_partituras)
	if dir:
		dir.list_dir_begin()
		var nombre_archivo = dir.get_next()
		while nombre_archivo != "":
			if not dir.current_is_dir() and nombre_archivo.ends_with(".tres"):
				# Cargamos genéricamente y usamos .get() para evitar bugs de caché del editor
				var recurso = load(ruta_partituras + nombre_archivo)
				if recurso:
					var track_val = recurso.get("track_id")
					var texto_mostrar = track_val if (track_val != null and str(track_val) != "") else nombre_archivo
					var item_index = lista_partituras.item_count
					lista_partituras.add_item(str(texto_mostrar))
					
					# TRUCO: Guardamos la ruta del archivo dentro del item de la lista para leerlo después
					lista_partituras.set_item_metadata(item_index, ruta_partituras + nombre_archivo)
			nombre_archivo = dir.get_next()

# --- FUNCIONES DE PREVISUALIZACIÓN Y HERRAMIENTAS ---
func _on_play_pressed() -> void:
	var items_seleccionados = lista_partituras.get_selected_items()
	
	if items_seleccionados.size() == 0:
		print("⚠️ Selecciona una partitura de la lista primero.")
		return
		
	var indice = items_seleccionados[0]
	var ruta_archivo = lista_partituras.get_item_metadata(indice)
	var recurso = load(ruta_archivo)
	
	var partitura_val = recurso.get("partitura")
	if not recurso or partitura_val == null or partitura_val == "":
		print("❌ La partitura está vacía o es inválida.")
		return
		
	print("🎵 Horneando previsualización para: ", recurso.get("track_id"), "...")
	
	# 1. Parseamos el texto usando el motor temporal
	var data_parseada = motor_temporal._parse_furnace_text(partitura_val)
	
	# 2. Creamos un diccionario falso que imita lo que pide la función generadora
	var config_falsa = {
		"pattern": data_parseada,
		"loop": recurso.get("es_loop"),
		"ticks": recurso.get("ticks"),
		"fps": recurso.get("fps"),
		"octave": recurso.get("octava"),
		"decays": recurso.get("decays")
	}
	
	# 3. ¡Magia! Horneamos el texto directamente a un archivo de audio WAV en RAM
	var stream_wav = motor_temporal._hornear_matematica_a_stream_wav(config_falsa)
	
	# 4. Se lo pasamos al reproductor del panel y le damos play
	reproductor_preview.stream = stream_wav
	reproductor_preview.play()

func _on_stop_pressed() -> void:
	if reproductor_preview.playing:
		reproductor_preview.stop()
		print("⏹ Reproducción detenida.")

func _on_editar_catalogo_pressed() -> void:
	ChiptuneConfig.asegurar_catalogo()
	var ruta_script = ChiptuneConfig.CATALOG_PATH
	if FileAccess.file_exists(ruta_script):
		var recurso = load(ruta_script)
		
		# Usamos la referencia legítima que nos pasó el plugin
		if editor_plugin_ref:
			var interfaz = editor_plugin_ref.get_editor_interface()
			interfaz.edit_resource(recurso)
			interfaz.set_main_screen_editor("Script")
			print("📝 Abriendo catálogo de IDs...")
		else:
			push_error("⚠️ Error: Referencia al plugin no encontrada. Desactiva y activa el plugin de nuevo.")
	else:
		print("⚠️ El catálogo aún no existe. Crea un archivo .tres primero para que se genere de forma automática.")

# --- APARTADO: EDICIÓN Y CREACIÓN ---
func _on_editar_pressed() -> void:
	var items_seleccionados = lista_partituras.get_selected_items()
	
	if items_seleccionados.size() == 0:
		print("⚠️ Selecciona una partitura de la lista primero para editarla.")
		return
		
	var indice = items_seleccionados[0]
	_on_item_doble_click(indice) # Reutilizamos la lógica que ya teníamos en el doble clic

# --- FUNCIÓN PARA ABRIR CON DOBLE CLIC ---
func _on_item_doble_click(index: int) -> void:
	var ruta_archivo = lista_partituras.get_item_metadata(index)
	
	if FileAccess.file_exists(ruta_archivo):
		var recurso = load(ruta_archivo)
		
		if editor_plugin_ref:
			# Extraemos la interfaz y le pedimos a Godot que edite nuestro recurso
			var interfaz = editor_plugin_ref.get_editor_interface()
			interfaz.edit_resource(recurso)
			print("🔍 Abriendo partitura en el Inspector: ", ruta_archivo)
		else:
			push_error("⚠️ Error: Referencia al plugin no encontrada.")


func _on_nuevo_pressed() -> void:
	# Creamos un popup de diálogo al vuelo de forma nativa
	var dialog = ConfirmationDialog.new()
	dialog.title = "Nueva Partitura"
	dialog.dialog_text = "Escribe el nombre del nuevo archivo (ej: musica_nivel_1):"
	
	var input = LineEdit.new()
	input.placeholder_text = "nombre_del_track"
	input.text = "8bits_"
	dialog.add_child(input)
	
	# Usamos bind para pasar los nodos al método de confirmación
	dialog.confirmed.connect(_on_dialog_nuevo_confirmado.bind(input, dialog))
	dialog.canceled.connect(dialog.queue_free)
	
	add_child(dialog)
	dialog.popup_centered(Vector2(350, 120))
	#input.grab_focus() # Pone el cursor directamente en la caja de texto

func _on_dialog_nuevo_confirmado(input_node: LineEdit, dialog_node: ConfirmationDialog) -> void:
	var nombre = input_node.text.strip_edges()
	
	if nombre != "":
		_crear_nuevo_recurso(nombre)
		
	dialog_node.queue_free() # Destruimos el diálogo al terminar

func _crear_nuevo_recurso(nombre: String) -> void:
	if not nombre.ends_with(".tres"):
		nombre += ".tres"
		
	# Nos aseguramos de que el directorio base exista
	var dir = DirAccess.open("res://")
	if not dir.dir_exists(ruta_partituras):
		dir.make_dir_recursive(ruta_partituras)
		
	var ruta_completa = ruta_partituras + nombre
	
	if FileAccess.file_exists(ruta_completa):
		push_error("⚠️ Ya existe un archivo con ese nombre.")
		return
		
	# Creamos e instanciamos la partitura
	var nuevo_score = ChiptuneScore.new()
	var err = ResourceSaver.save(nuevo_score, ruta_completa)
	
	if err == OK:
		print("✅ Nueva partitura creada exitosamente en: ", ruta_completa)
		actualizar_lista()
		
		# Seleccionamos y abrimos automáticamente el nuevo archivo recién creado
		for i in range(lista_partituras.item_count):
			if lista_partituras.get_item_metadata(i) == ruta_completa:
				lista_partituras.select(i)
				_on_item_doble_click(i)
				break
	else:
		push_error("❌ Error interno al guardar la partitura en el disco.")

func _on_eliminar_pressed() -> void:
	var items_seleccionados = lista_partituras.get_selected_items()
	
	if items_seleccionados.size() == 0:
		print("⚠️ Selecciona un track para eliminar.")
		return
		
	var indice = items_seleccionados[0]
	var ruta_archivo = lista_partituras.get_item_metadata(indice)
	
	# Crear ventana de confirmación (siempre es bueno prevenir errores)
	var confirm_dialog = ConfirmationDialog.new()
	confirm_dialog.title = "Confirmar eliminación"
	confirm_dialog.dialog_text = "¿Estás seguro de eliminar el archivo: " + ruta_archivo.get_file() + "?"
	
	confirm_dialog.confirmed.connect(_ejecutar_eliminacion.bind(ruta_archivo, confirm_dialog))
	confirm_dialog.canceled.connect(confirm_dialog.queue_free)
	
	add_child(confirm_dialog)
	confirm_dialog.popup_centered()

func _ejecutar_eliminacion(ruta: String, dialog: ConfirmationDialog) -> void:
	var dir = DirAccess.open(ruta.get_base_dir())
	if dir:
		var err = dir.remove(ruta.get_file())
		if err == OK:
			print("🗑️ Archivo eliminado: ", ruta)
			actualizar_lista()
		else:
			push_error("❌ Error al eliminar el archivo.")
	dialog.queue_free()

# --- APARTADO: DONACION ---
func _on_donar_pressed() -> void:
	OS.shell_open(urldonacion)

