# Refrigeradora_IA

Sistema separado en dos proyectos:

- `fridge_ai`: programa Python para la refrigeradora. Corre la API local, captura camara, analiza alimentos con OpenAI, guarda SQLite y genera recetas.
- `mobile_app`: aplicacion Flutter que consume esa API local y muestra inventario, calorias, macros y recetas.

## Que se migro

De `dragon_nutrition` se tomo la idea de analizar una imagen con OpenAI y devolver calorias/macros. En esta version la logica ya no vive en Flutter ni expone la API key: esta en `fridge_ai/app/ai_client.py`.

De `recipe_buddy_v2` se tomo la generacion de recetas desde ingredientes disponibles. En esta version se generan recetas estructuradas desde el inventario real de la refrigeradora y se guardan localmente en SQLite.

## Ejecutar backend

```powershell
cd d:\Proyecto_Refri\Refrigeradora_IA\fridge_ai
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
```

Edita `.env`:

```env
OPENAI_API_KEY=tu_api_key
OPENAI_MODEL=gpt-5.5
```

Luego:

```powershell
python -m app.cli server
```

## Ejecutar app movil desde terminal

Primero confirma el ID del emulador:

```powershell
cd d:\Proyecto_Refri\Refrigeradora_IA\mobile_app
flutter pub get
flutter devices
```

Luego ejecuta la app. Si estas usando el emulador de Android Studio que hemos usado, el ID normalmente es `emulator-5554`:

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8001
```

Para Android emulator usa `http://10.0.2.2:8001` si el backend esta corriendo en el puerto `8001`. Para celular fisico usa la IP de la maquina que corre `fridge_ai`, por ejemplo `http://192.168.1.30:8001`, desde la pestana `Perfil`.

Si quieres levantar todo como lo hemos probado:

Terminal 1:

```powershell
cd d:\Proyecto_Refri\Refrigeradora_IA\fridge_ai
$env:FRIDGE_PORT=8001
python -m app.cli server
```

Terminal 2:

```powershell
cd d:\Proyecto_Refri\Refrigeradora_IA\mobile_app
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8001
```

## Verificacion realizada

```powershell
python -m compileall app
flutter analyze
flutter test
```

## Nota de seguridad

El proyecto original de calorias tenia una API key hardcodeada en el codigo Flutter. Esta nueva version no la copia: usa `.env` en el backend. Si esa key era real, conviene rotarla en el panel de OpenAI.
