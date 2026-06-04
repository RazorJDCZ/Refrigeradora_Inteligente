from __future__ import annotations

import shutil
from datetime import datetime
from pathlib import Path

from fastapi import Depends, FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware

from .ai_client import FridgeAI
from .camera import capture_frame
from .config import Settings, get_settings
from .database import FridgeDatabase
from .hardware import detect_gpu
from .schemas import (
    AutoScanRequest,
    FamilyGroupCreate,
    FamilyMemberCreate,
    FamilyMemberUpdate,
    GenerateRecipeRequest,
    InventoryReconcileRequest,
    ManualInventoryItemRequest,
    MealLogRequest,
    NutritionDocumentNoteRequest,
    ShoppingListCreate,
    ShoppingListUpdate,
)

app = FastAPI(title="Refrigeradora IA", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def get_db(settings: Settings = Depends(get_settings)) -> FridgeDatabase:
    return FridgeDatabase(settings.db_path)


def get_ai(settings: Settings = Depends(get_settings)) -> FridgeAI:
    return FridgeAI(api_key=settings.openai_api_key, model=settings.openai_model)


@app.get("/health")
def health(settings: Settings = Depends(get_settings)) -> dict:
    return {
        "ok": True,
        "model": settings.openai_model,
        "db_path": str(settings.db_path),
        "image_dir": str(settings.image_dir),
        "auto_scan_interval_minutes": settings.auto_scan_interval_minutes,
        "gpu": detect_gpu(),
    }


@app.get("/inventory")
def inventory(group_id: int | None = None, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.latest_inventory(group_id=group_id)


@app.post("/inventory/manual-item")
def add_manual_item(request: ManualInventoryItemRequest, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.add_manual_inventory_item(request)


@app.post("/inventory/photo-item")
async def add_photo_item(
    image: UploadFile = File(...),
    group_id: int | None = None,
    location: str = "despensa",
    settings: Settings = Depends(get_settings),
    db: FridgeDatabase = Depends(get_db),
    ai: FridgeAI = Depends(get_ai),
) -> dict:
    image_path = _save_upload(image, settings.image_dir)
    analysis = ai.analyze_fridge_image(image_path)
    items = db.add_photo_inventory_items(analysis, group_id=group_id, location=location)
    return {"image_path": str(image_path), "analysis": analysis.model_dump(), "items": items}


@app.post("/inventory/reconcile")
def reconcile_inventory(request: InventoryReconcileRequest, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.reconcile_inventory(
        detected_items=request.detected_items,
        group_id=request.group_id,
        location=request.location,
    )


@app.post("/inventory/auto-scan")
def auto_scan(request: AutoScanRequest, db: FridgeDatabase = Depends(get_db)) -> dict:
    # Real scheduling can call this endpoint every AUTO_SCAN_INTERVAL_MINUTES.
    return db.auto_scan(group_id=request.group_id)


@app.get("/scans")
def scans(limit: int = 20, db: FridgeDatabase = Depends(get_db)) -> list[dict]:
    return db.list_scans(limit=limit)


@app.post("/scan")
async def scan_upload(
    image: UploadFile = File(...),
    group_id: int | None = None,
    settings: Settings = Depends(get_settings),
    db: FridgeDatabase = Depends(get_db),
    ai: FridgeAI = Depends(get_ai),
) -> dict:
    image_path = _save_upload(image, settings.image_dir)
    analysis = ai.analyze_fridge_image(image_path)
    saved = db.save_scan(image_path=image_path, analysis=analysis, group_id=group_id)
    return {
        "scan_id": saved["scan_id"],
        "created_at": saved["created_at"],
        "image_path": str(image_path),
        "analysis": analysis.model_dump(),
        "inventory": db.latest_inventory(group_id=group_id),
    }


@app.post("/scan/camera")
def scan_camera(
    group_id: int | None = None,
    settings: Settings = Depends(get_settings),
    db: FridgeDatabase = Depends(get_db),
    ai: FridgeAI = Depends(get_ai),
) -> dict:
    image_path = capture_frame(settings.camera_index, settings.image_dir)
    analysis = ai.analyze_fridge_image(image_path)
    saved = db.save_scan(image_path=image_path, analysis=analysis, group_id=group_id)
    return {
        "scan_id": saved["scan_id"],
        "created_at": saved["created_at"],
        "image_path": str(image_path),
        "analysis": analysis.model_dump(),
        "inventory": db.latest_inventory(group_id=group_id),
    }


@app.get("/family-groups")
def list_family_groups(db: FridgeDatabase = Depends(get_db)) -> list[dict]:
    return db.list_family_groups()


@app.post("/family-groups")
def create_family_group(request: FamilyGroupCreate, db: FridgeDatabase = Depends(get_db)) -> dict:
    if not request.name.strip():
        raise HTTPException(status_code=400, detail="El nombre del grupo es obligatorio.")
    return db.create_family_group(request.name.strip())


@app.get("/family-groups/{group_id}")
def get_family_group(group_id: int, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.get_family_group(group_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.post("/family-groups/{group_id}/members")
def add_family_member(
    group_id: int,
    member: FamilyMemberCreate,
    db: FridgeDatabase = Depends(get_db),
) -> dict:
    try:
        return db.add_family_member(group_id, member)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.patch("/family-members/{member_id}")
def update_family_member(
    member_id: int,
    update: FamilyMemberUpdate,
    db: FridgeDatabase = Depends(get_db),
) -> dict:
    try:
        return db.update_family_member(member_id, update)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.delete("/family-members/{member_id}")
def delete_family_member(member_id: int, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.delete_family_member(member_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.get("/members/{member_id}/weight-reminder-status")
def weight_reminder_status(member_id: int, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.weight_reminder_status(member_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.post("/recipes/generate")
def generate_recipes(
    request: GenerateRecipeRequest,
    db: FridgeDatabase = Depends(get_db),
    ai: FridgeAI = Depends(get_ai),
) -> dict:
    current = db.latest_inventory(group_id=request.group_id)
    items = [item for item in current["items"] if item.get("status") == "available"]
    if not items:
        raise HTTPException(status_code=409, detail="No hay inventario disponible. Ejecuta un escaneo primero.")

    family_context = None
    if request.group_id is not None:
        try:
            family_context = db.get_family_group(request.group_id)
        except KeyError:
            family_context = None
    nutritionist_notes = [
        doc.get("extracted_text") or doc.get("notes", "")
        for doc in db.list_nutrition_documents(group_id=request.group_id, member_id=request.member_id)
        if doc.get("extracted_text") or doc.get("notes")
    ]

    collection = ai.generate_recipes(
        items,
        request,
        recent_context=db.recent_recipe_context(),
        family_context=family_context,
        nutritionist_notes=nutritionist_notes,
    )
    saved = db.save_recipes(collection.recipes, group_id=request.group_id, member_id=request.member_id)
    for recipe in saved:
        for missing in recipe.get("missing_items", []):
            db.add_shopping_item(
                ShoppingListCreate(
                    group_id=request.group_id,
                    name=missing,
                    reason="Necesario para receta",
                    priority="media",
                )
            )
    return {"recipes": saved}


@app.get("/recipes")
def recipes(limit: int = 30, db: FridgeDatabase = Depends(get_db)) -> list[dict]:
    return db.list_recipes(limit=limit)


@app.patch("/recipes/{recipe_id}/favorite")
def favorite_recipe(recipe_id: int, favorite: bool, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.set_favorite(recipe_id, favorite)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.post("/nutrition-documents/upload")
async def upload_nutrition_document(
    file: UploadFile = File(...),
    member_id: int | None = Form(default=None),
    group_id: int | None = Form(default=None),
    notes: str = Form(default=""),
    settings: Settings = Depends(get_settings),
    db: FridgeDatabase = Depends(get_db),
) -> dict:
    path = _save_upload(file, settings.document_dir, allowed_suffixes={".pdf"})
    extracted_text = extract_pdf_text(path)
    return db.save_nutrition_document(
        file_path=path,
        original_filename=file.filename or path.name,
        notes=notes,
        extracted_text=extracted_text,
        member_id=member_id,
        group_id=group_id,
    )


@app.get("/nutrition-documents")
def list_nutrition_documents(
    group_id: int | None = None,
    member_id: int | None = None,
    db: FridgeDatabase = Depends(get_db),
) -> list[dict]:
    return db.list_nutrition_documents(group_id=group_id, member_id=member_id)


@app.delete("/nutrition-documents/{document_id}")
def delete_nutrition_document(document_id: int, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.delete_nutrition_document(document_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.post("/nutrition-documents/manual-note")
def add_nutrition_note(request: NutritionDocumentNoteRequest, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.add_nutrition_note(request)


@app.post("/meal-logs/manual")
def add_manual_meal_log(request: MealLogRequest, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.add_meal_log(request)


@app.post("/meal-logs/photo")
async def add_photo_meal_log(
    image: UploadFile = File(...),
    member_id: int | None = None,
    group_id: int | None = None,
    settings: Settings = Depends(get_settings),
    db: FridgeDatabase = Depends(get_db),
    ai: FridgeAI = Depends(get_ai),
) -> dict:
    image_path = _save_upload(image, settings.image_dir)
    analyzed = ai.analyze_meal_image(image_path).model_copy(
        update={"member_id": member_id, "group_id": group_id, "source": "photo"}
    )
    return db.add_meal_log(analyzed, image_path=image_path)


@app.get("/meal-logs")
def list_meal_logs(
    group_id: int | None = None,
    member_id: int | None = None,
    db: FridgeDatabase = Depends(get_db),
) -> list[dict]:
    return db.list_meal_logs(group_id=group_id, member_id=member_id)


@app.get("/meal-logs/today")
def todays_meal_logs(
    group_id: int | None = None,
    member_id: int | None = None,
    db: FridgeDatabase = Depends(get_db),
) -> dict:
    logs = db.list_meal_logs(group_id=group_id, member_id=member_id, today_only=True)
    totals = {
        "calories": sum(log["calories"] for log in logs),
        "protein_g": round(sum(log["protein_g"] for log in logs), 1),
        "carbs_g": round(sum(log["carbs_g"] for log in logs), 1),
        "fats_g": round(sum(log["fats_g"] for log in logs), 1),
    }
    return {"logs": logs, "totals": totals}


@app.get("/shopping-list")
def list_shopping_list(group_id: int | None = None, db: FridgeDatabase = Depends(get_db)) -> list[dict]:
    return db.list_shopping_items(group_id=group_id)


@app.post("/shopping-list")
def add_shopping_list_item(request: ShoppingListCreate, db: FridgeDatabase = Depends(get_db)) -> dict:
    return db.add_shopping_item(request)


@app.patch("/shopping-list/{item_id}")
def update_shopping_list_item(
    item_id: int,
    update: ShoppingListUpdate,
    db: FridgeDatabase = Depends(get_db),
) -> dict:
    try:
        return db.update_shopping_item(item_id, update)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.delete("/shopping-list/{item_id}")
def delete_shopping_list_item(item_id: int, db: FridgeDatabase = Depends(get_db)) -> dict:
    try:
        return db.delete_shopping_item(item_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


def extract_pdf_text(path: Path) -> str:
    # TODO: Integrar PyPDF2/pypdf cuando se quiera extraer texto real del PDF.
    return ""


def _save_upload(
    upload: UploadFile,
    target_dir: Path,
    allowed_suffixes: set[str] | None = None,
) -> Path:
    suffix = Path(upload.filename or "upload.jpg").suffix.lower()
    allowed = allowed_suffixes or {".jpg", ".jpeg", ".png", ".webp"}
    if suffix not in allowed:
        raise HTTPException(status_code=400, detail=f"Formato no soportado. Usa: {', '.join(sorted(allowed))}.")

    target_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    path = target_dir / f"upload_{stamp}{suffix}"
    with path.open("wb") as buffer:
        shutil.copyfileobj(upload.file, buffer)
    return path
