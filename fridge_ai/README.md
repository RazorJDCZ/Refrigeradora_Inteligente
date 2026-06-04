# Refrigeradora IA - programa del refri

Backend local para una refrigeradora inteligente. Recibe fotos de la camara interna, analiza alimentos con OpenAI Vision, guarda el inventario en SQLite y genera recetas con los ingredientes disponibles.

## Estructura

- `app/main.py`: API local con FastAPI.
- `app/ai_client.py`: migracion de la logica Flutter a Python usando OpenAI.
- `app/database.py`: almacenamiento local SQLite.
- `app/camera.py`: captura de imagen desde camara USB/interna con OpenCV.
- `app/cli.py`: comandos para correr servidor o analizar una foto.

## Instalacion

```powershell
cd d:\Proyecto_Refri\Refrigeradora_IA\fridge_ai
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
```

Edita `.env` y coloca `OPENAI_API_KEY`.

## Ejecutar API

```powershell
python -m app.cli server
```

La API queda en `http://localhost:8000`. En un celular real usa la IP de la computadora/GPU en la red local, por ejemplo `http://192.168.1.30:8000`.

## Probar con una imagen

```powershell
python -m app.cli scan --image ruta\a\foto.jpg
```

## Endpoints principales

- `GET /health`: estado, base de datos y deteccion basica de GPU/CUDA.
- `GET /inventory`: inventario del ultimo escaneo.
- `POST /scan`: sube una imagen (`multipart/form-data`, campo `image`) y analiza.
- `POST /scan/camera`: captura desde la camara configurada y analiza.
- `POST /recipes/generate`: genera recetas con el inventario actual.
- `GET /recipes`: lista recetas guardadas.

## GPU

La IA principal corre en OpenAI, asi que la GPU local no es obligatoria para el conteo por imagen. Este programa si es compatible con una maquina GPU: expone deteccion de CUDA cuando `torch` o OpenCV con CUDA estan disponibles, y deja el camino listo para agregar deteccion local de objetos si luego quieres usar YOLO u otro modelo.
