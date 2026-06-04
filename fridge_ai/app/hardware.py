from __future__ import annotations


def detect_gpu() -> dict:
    result = {
        "cuda_available": False,
        "torch": None,
        "opencv_cuda_devices": 0,
        "notes": "OpenAI runs the AI remotely; local GPU is optional.",
    }

    try:
        import torch

        result["torch"] = torch.__version__
        result["cuda_available"] = bool(torch.cuda.is_available())
        if result["cuda_available"]:
            result["cuda_device"] = torch.cuda.get_device_name(0)
    except Exception:
        result["torch"] = "not installed"

    try:
        import cv2

        result["opencv_cuda_devices"] = int(cv2.cuda.getCudaEnabledDeviceCount())
    except Exception:
        result["opencv_cuda_devices"] = 0

    return result
