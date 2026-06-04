from __future__ import annotations

import argparse
import json
from pathlib import Path

import uvicorn

from .ai_client import FridgeAI
from .camera import capture_frame
from .config import get_settings
from .database import FridgeDatabase


def main() -> None:
    parser = argparse.ArgumentParser(description="Refrigeradora IA")
    subparsers = parser.add_subparsers(dest="command", required=True)

    subparsers.add_parser("server", help="Run the local FastAPI server")

    scan_parser = subparsers.add_parser("scan", help="Analyze a fridge image")
    scan_parser.add_argument("--image", type=Path, help="Path to a fridge photo")
    scan_parser.add_argument("--camera", action="store_true", help="Capture from configured camera")

    args = parser.parse_args()
    settings = get_settings()

    if args.command == "server":
        uvicorn.run("app.main:app", host=settings.host, port=settings.port, reload=False)
        return

    if args.command == "scan":
        image_path = args.image
        if args.camera:
            image_path = capture_frame(settings.camera_index, settings.image_dir)
        if image_path is None:
            raise SystemExit("Usa --image ruta.jpg o --camera")
        if not image_path.exists():
            raise SystemExit(f"No existe la imagen: {image_path}")

        ai = FridgeAI(api_key=settings.openai_api_key, model=settings.openai_model)
        db = FridgeDatabase(settings.db_path)
        analysis = ai.analyze_fridge_image(image_path)
        saved = db.save_scan(image_path=image_path, analysis=analysis)
        print(json.dumps({"scan": saved, "analysis": analysis.model_dump()}, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
