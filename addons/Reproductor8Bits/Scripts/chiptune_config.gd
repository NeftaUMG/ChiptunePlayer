@tool
class_name ChiptuneConfig
extends RefCounted

# --- ÚNICA FUENTE DE LA VERDAD ---
# Cambia esta ruta aquí y se actualizará en todo el plugin.
const CATALOG_PATH: String = "res://ChiptuneTracks.gd"
const PARTITURAS_PATH: String = "res://Partituras/"

# Función global para garantizar que el archivo exista
static func asegurar_catalogo() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		var archivo = FileAccess.open(CATALOG_PATH, FileAccess.WRITE)
		if archivo:
			var plantilla = """class_name ChiptuneTracks

# Catálogo generado automáticamente por ChiptunePlayer.
# Añade tus propias constantes aquí para que aparezcan en el Inspector de las partituras.

const Ejemplo: String = "track_ejemplo"
const Menu: String = "musica_menu"
const Salto: String = "sfx_salto"
"""
			archivo.store_string(plantilla)
			archivo.close()
			print("✨ Catálogo ChiptuneTracks.gd creado automáticamente en: ", CATALOG_PATH)
