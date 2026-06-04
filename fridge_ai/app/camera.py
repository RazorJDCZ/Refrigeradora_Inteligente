from datetime import datetime
from pathlib import Path


def capture_frame(camera_index: int, image_dir: Path) -> Path:
    import cv2

    image_dir.mkdir(parents=True, exist_ok=True)
    camera = cv2.VideoCapture(camera_index)
    if not camera.isOpened():
        raise RuntimeError(f"No se pudo abrir la camara index {camera_index}")

    try:
        ok, frame = camera.read()
        if not ok or frame is None:
            raise RuntimeError("La camara no entrego una imagen valida")

        path = image_dir / f"camera_{datetime.now().strftime('%Y%m%d_%H%M%S')}.jpg"
        if not cv2.imwrite(str(path), frame):
            raise RuntimeError(f"No se pudo guardar la imagen en {path}")
        return path
    finally:
        camera.release()
