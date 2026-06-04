from __future__ import annotations

import json
import sqlite3
import unicodedata
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from .schemas import (
    FamilyMemberCreate,
    FamilyMemberUpdate,
    FoodItemEstimate,
    FridgeAnalysis,
    ManualInventoryItemRequest,
    MealLogRequest,
    NutritionDocumentNoteRequest,
    RecipeIdea,
    ShoppingListCreate,
    ShoppingListUpdate,
)


FRIDGE_LOCATIONS = {"refri", "refrigeradora", "nevera", "congelador", "puerta", "cajon", "cajón"}


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def normalize_food_name(name: str) -> str:
    text = unicodedata.normalize("NFKD", name.lower())
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    replacements = {
        "carton de ": "",
        "botella de ": "",
        "paquete de ": "",
        "milk": "leche",
        "yogurt": "yogur",
        "tomato": "tomate",
        "egg": "huevo",
        "eggs": "huevo",
    }
    for old, new in replacements.items():
        text = text.replace(old, new)
    return " ".join("".join(ch if ch.isalnum() or ch.isspace() else " " for ch in text).split())


def recipe_signature(recipe: RecipeIdea) -> str:
    main = recipe.uses_items or recipe.ingredients[:5]
    base = f"{recipe.title} {' '.join(main)}"
    return normalize_food_name(base)


class FridgeDatabase:
    def __init__(self, db_path: Path):
        self.db_path = db_path
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self.init()

    def connect(self) -> sqlite3.Connection:
        conn = sqlite3.connect(self.db_path)
        conn.row_factory = sqlite3.Row
        return conn

    def init(self) -> None:
        with self.connect() as conn:
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS scans (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    created_at TEXT NOT NULL,
                    image_path TEXT NOT NULL,
                    total_calories INTEGER NOT NULL,
                    total_protein_g REAL NOT NULL,
                    total_carbs_g REAL NOT NULL,
                    total_fats_g REAL NOT NULL,
                    notes TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS food_items (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    scan_id INTEGER NOT NULL,
                    name TEXT NOT NULL,
                    category TEXT NOT NULL,
                    quantity REAL NOT NULL,
                    unit TEXT NOT NULL,
                    calories INTEGER NOT NULL,
                    protein_g REAL NOT NULL,
                    carbs_g REAL NOT NULL,
                    fats_g REAL NOT NULL,
                    freshness TEXT NOT NULL,
                    expires_in_days INTEGER NOT NULL,
                    confidence REAL NOT NULL,
                    FOREIGN KEY(scan_id) REFERENCES scans(id)
                );

                CREATE TABLE IF NOT EXISTS recipes (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    created_at TEXT NOT NULL,
                    title TEXT NOT NULL,
                    description TEXT NOT NULL,
                    ingredients_json TEXT NOT NULL,
                    steps_json TEXT NOT NULL,
                    time_minutes INTEGER NOT NULL,
                    difficulty TEXT NOT NULL,
                    servings INTEGER NOT NULL,
                    estimated_calories INTEGER NOT NULL,
                    protein_g REAL NOT NULL,
                    carbs_g REAL NOT NULL,
                    fats_g REAL NOT NULL,
                    uses_items_json TEXT NOT NULL,
                    favorite INTEGER NOT NULL DEFAULT 0
                );

                CREATE TABLE IF NOT EXISTS family_groups (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    name TEXT NOT NULL,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS family_members (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    group_id INTEGER NOT NULL,
                    name TEXT NOT NULL,
                    email TEXT NOT NULL DEFAULT '',
                    age INTEGER,
                    weight_kg REAL,
                    height_cm REAL,
                    gender TEXT NOT NULL DEFAULT '',
                    activity TEXT NOT NULL DEFAULT '',
                    goal TEXT NOT NULL DEFAULT 'balanced',
                    allergies_json TEXT NOT NULL DEFAULT '[]',
                    conditions_json TEXT NOT NULL DEFAULT '[]',
                    role TEXT NOT NULL DEFAULT 'member',
                    last_weight_update_at TEXT,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    FOREIGN KEY(group_id) REFERENCES family_groups(id)
                );

                CREATE TABLE IF NOT EXISTS inventory_items (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    group_id INTEGER,
                    name TEXT NOT NULL,
                    normalized_name TEXT NOT NULL,
                    category TEXT NOT NULL DEFAULT '',
                    quantity REAL NOT NULL DEFAULT 1,
                    unit TEXT NOT NULL DEFAULT 'unidad',
                    calories INTEGER NOT NULL DEFAULT 0,
                    protein_g REAL NOT NULL DEFAULT 0,
                    carbs_g REAL NOT NULL DEFAULT 0,
                    fats_g REAL NOT NULL DEFAULT 0,
                    freshness TEXT NOT NULL DEFAULT 'unknown',
                    expires_in_days INTEGER NOT NULL DEFAULT 0,
                    confidence REAL NOT NULL DEFAULT 1,
                    source TEXT NOT NULL DEFAULT 'manual',
                    location TEXT NOT NULL DEFAULT 'refri',
                    status TEXT NOT NULL DEFAULT 'available',
                    last_seen_at TEXT,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS nutrition_documents (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    member_id INTEGER,
                    group_id INTEGER,
                    file_path TEXT,
                    original_filename TEXT,
                    notes TEXT NOT NULL DEFAULT '',
                    extracted_text TEXT NOT NULL DEFAULT '',
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS meal_logs (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    member_id INTEGER,
                    group_id INTEGER,
                    source TEXT NOT NULL,
                    image_path TEXT,
                    meal_name TEXT NOT NULL,
                    items_json TEXT NOT NULL DEFAULT '[]',
                    calories INTEGER NOT NULL DEFAULT 0,
                    protein_g REAL NOT NULL DEFAULT 0,
                    carbs_g REAL NOT NULL DEFAULT 0,
                    fats_g REAL NOT NULL DEFAULT 0,
                    consumed_at TEXT NOT NULL,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS shopping_list_items (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    group_id INTEGER,
                    name TEXT NOT NULL,
                    normalized_name TEXT NOT NULL,
                    reason TEXT NOT NULL,
                    priority TEXT NOT NULL DEFAULT 'media',
                    status TEXT NOT NULL DEFAULT 'pending',
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                """
            )
            self._ensure_columns(
                conn,
                "scans",
                {"group_id": "INTEGER"},
            )
            self._ensure_columns(
                conn,
                "recipes",
                {
                    "recipe_signature": "TEXT",
                    "generated_for_group_id": "INTEGER",
                    "generated_for_member_id": "INTEGER",
                    "used_recently": "INTEGER NOT NULL DEFAULT 1",
                    "missing_items_json": "TEXT NOT NULL DEFAULT '[]'",
                    "nutrition_notes": "TEXT NOT NULL DEFAULT ''",
                    "safety_notes": "TEXT NOT NULL DEFAULT ''",
                },
            )

    def _ensure_columns(self, conn: sqlite3.Connection, table: str, columns: dict[str, str]) -> None:
        existing = {row["name"] for row in conn.execute(f"PRAGMA table_info({table})").fetchall()}
        for name, definition in columns.items():
            if name not in existing:
                conn.execute(f"ALTER TABLE {table} ADD COLUMN {name} {definition}")

    def save_scan(self, image_path: Path, analysis: FridgeAnalysis, group_id: int | None = None) -> dict:
        created_at = utc_now()
        with self.connect() as conn:
            cursor = conn.execute(
                """
                INSERT INTO scans (
                    created_at, image_path, total_calories, total_protein_g,
                    total_carbs_g, total_fats_g, notes, group_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    created_at,
                    str(image_path),
                    analysis.total_calories,
                    analysis.total_protein_g,
                    analysis.total_carbs_g,
                    analysis.total_fats_g,
                    analysis.notes,
                    group_id,
                ),
            )
            scan_id = int(cursor.lastrowid)
            conn.executemany(
                """
                INSERT INTO food_items (
                    scan_id, name, category, quantity, unit, calories, protein_g,
                    carbs_g, fats_g, freshness, expires_in_days, confidence
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    (
                        scan_id,
                        item.name,
                        item.category,
                        item.quantity,
                        item.unit,
                        item.calories,
                        item.protein_g,
                        item.carbs_g,
                        item.fats_g,
                        item.freshness,
                        item.expires_in_days,
                        item.confidence,
                    )
                    for item in analysis.items
                ],
            )
            self._reconcile_inventory(conn, analysis.items, group_id, "fridge_scan", "refri", created_at)
            return {"scan_id": scan_id, "created_at": created_at}

    def latest_inventory(self, group_id: int | None = None) -> dict:
        with self.connect() as conn:
            scan = self._latest_scan(conn, group_id)
            items = self._inventory_rows(conn, group_id)
            if not items and scan is not None:
                # Existing installs may only have food_items from older scans. Preserve compatibility by
                # projecting the latest scan into the persistent inventory table once.
                legacy_items = conn.execute(
                    "SELECT * FROM food_items WHERE scan_id = ?",
                    (scan["id"],),
                ).fetchall()
                estimates = [self._food_row_to_estimate(row) for row in legacy_items]
                if estimates:
                    self._reconcile_inventory(conn, estimates, group_id, "fridge_scan", "refri", utc_now())
                    items = self._inventory_rows(conn, group_id)

            totals = self._totals(items)
            return {
                "scan": dict(scan) if scan is not None else None,
                "items": [dict(item) for item in items],
                "totals": totals,
                "updated_at": max((item["updated_at"] for item in items), default=None),
            }

    def list_scans(self, limit: int = 20) -> list[dict]:
        with self.connect() as conn:
            rows = conn.execute(
                "SELECT * FROM scans ORDER BY id DESC LIMIT ?",
                (limit,),
            ).fetchall()
            return [dict(row) for row in rows]

    def add_manual_inventory_item(self, request: ManualInventoryItemRequest, source: str = "manual") -> dict:
        now = utc_now()
        with self.connect() as conn:
            item_id = self._insert_inventory_item(
                conn,
                {
                    "group_id": request.group_id,
                    "name": request.name,
                    "normalized_name": normalize_food_name(request.name),
                    "category": request.category,
                    "quantity": request.quantity,
                    "unit": request.unit,
                    "calories": request.calories,
                    "protein_g": request.protein_g,
                    "carbs_g": request.carbs_g,
                    "fats_g": request.fats_g,
                    "freshness": request.freshness,
                    "expires_in_days": request.expires_in_days,
                    "confidence": 1,
                    "source": source,
                    "location": request.location,
                    "status": "available",
                    "last_seen_at": now,
                    "created_at": now,
                    "updated_at": now,
                },
            )
            return dict(conn.execute("SELECT * FROM inventory_items WHERE id = ?", (item_id,)).fetchone())

    def add_photo_inventory_items(
        self,
        analysis: FridgeAnalysis,
        group_id: int | None,
        location: str,
        source: str = "pantry_photo",
    ) -> list[dict]:
        with self.connect() as conn:
            now = utc_now()
            ids = []
            for item in analysis.items:
                ids.append(self._upsert_detected_item(conn, item, group_id, source, location, now))
            return [dict(row) for row in conn.execute(
                f"SELECT * FROM inventory_items WHERE id IN ({','.join('?' for _ in ids)})",
                ids,
            ).fetchall()] if ids else []

    def reconcile_inventory(
        self,
        detected_items: list[FoodItemEstimate],
        group_id: int | None = None,
        location: str = "refri",
    ) -> dict:
        with self.connect() as conn:
            changed = self._reconcile_inventory(conn, detected_items, group_id, "fridge_scan", location, utc_now())
            return {"ok": True, **changed}

    def auto_scan(self, group_id: int | None = None) -> dict:
        demo_items = [
            FoodItemEstimate(
                name="Leche",
                category="dairy",
                quantity=1,
                unit="carton",
                calories=420,
                protein_g=21,
                carbs_g=30,
                fats_g=22,
                freshness="good",
                expires_in_days=5,
                confidence=0.72,
            ),
            FoodItemEstimate(
                name="Tomate",
                category="vegetable",
                quantity=4,
                unit="unidad",
                calories=88,
                protein_g=4,
                carbs_g=18,
                fats_g=1,
                freshness="use_soon",
                expires_in_days=2,
                confidence=0.8,
            ),
        ]
        return self.reconcile_inventory(demo_items, group_id=group_id, location="refri")

    def create_family_group(self, name: str) -> dict:
        with self.connect() as conn:
            cursor = conn.execute(
                "INSERT INTO family_groups (name, created_at) VALUES (?, ?)",
                (name, utc_now()),
            )
            return self.get_family_group(int(cursor.lastrowid))

    def list_family_groups(self) -> list[dict]:
        with self.connect() as conn:
            groups = conn.execute("SELECT * FROM family_groups ORDER BY id DESC").fetchall()
            return [self._group_with_members(conn, row) for row in groups]

    def get_family_group(self, group_id: int) -> dict:
        with self.connect() as conn:
            row = conn.execute("SELECT * FROM family_groups WHERE id = ?", (group_id,)).fetchone()
            if row is None:
                raise KeyError(f"Grupo familiar {group_id} no encontrado")
            return self._group_with_members(conn, row)

    def add_family_member(self, group_id: int, member: FamilyMemberCreate) -> dict:
        now = utc_now()
        with self.connect() as conn:
            if conn.execute("SELECT id FROM family_groups WHERE id = ?", (group_id,)).fetchone() is None:
                raise KeyError(f"Grupo familiar {group_id} no encontrado")
            cursor = conn.execute(
                """
                INSERT INTO family_members (
                    group_id, name, email, age, weight_kg, height_cm, gender, activity,
                    goal, allergies_json, conditions_json, role, last_weight_update_at,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    group_id,
                    member.name,
                    member.email,
                    member.age,
                    member.weight_kg,
                    member.height_cm,
                    member.gender,
                    member.activity,
                    member.goal,
                    json.dumps(member.allergies, ensure_ascii=False),
                    json.dumps(member.conditions, ensure_ascii=False),
                    member.role,
                    member.last_weight_update_at,
                    now,
                    now,
                ),
            )
            return self._member_row_to_dict(conn.execute("SELECT * FROM family_members WHERE id = ?", (cursor.lastrowid,)).fetchone())

    def update_family_member(self, member_id: int, update: FamilyMemberUpdate) -> dict:
        payload = update.model_dump(exclude_unset=True)
        if not payload:
            with self.connect() as conn:
                row = conn.execute("SELECT * FROM family_members WHERE id = ?", (member_id,)).fetchone()
                if row is None:
                    raise KeyError(f"Miembro {member_id} no encontrado")
                return self._member_row_to_dict(row)

        column_map = {"allergies": "allergies_json", "conditions": "conditions_json"}
        assignments = []
        values: list[Any] = []
        for key, value in payload.items():
            column = column_map.get(key, key)
            assignments.append(f"{column} = ?")
            values.append(json.dumps(value, ensure_ascii=False) if key in column_map else value)
        assignments.append("updated_at = ?")
        values.append(utc_now())
        values.append(member_id)

        with self.connect() as conn:
            conn.execute(f"UPDATE family_members SET {', '.join(assignments)} WHERE id = ?", values)
            row = conn.execute("SELECT * FROM family_members WHERE id = ?", (member_id,)).fetchone()
            if row is None:
                raise KeyError(f"Miembro {member_id} no encontrado")
            return self._member_row_to_dict(row)

    def delete_family_member(self, member_id: int) -> dict:
        with self.connect() as conn:
            row = conn.execute("SELECT * FROM family_members WHERE id = ?", (member_id,)).fetchone()
            if row is None:
                raise KeyError(f"Miembro {member_id} no encontrado")
            conn.execute("DELETE FROM family_members WHERE id = ?", (member_id,))
            return {"deleted": True, "member": self._member_row_to_dict(row)}

    def weight_reminder_status(self, member_id: int) -> dict:
        with self.connect() as conn:
            row = conn.execute("SELECT * FROM family_members WHERE id = ?", (member_id,)).fetchone()
            if row is None:
                raise KeyError(f"Miembro {member_id} no encontrado")
            last = row["last_weight_update_at"]
            return {"member_id": member_id, "last_weight_update_at": last, "needs_update": not bool(last)}

    def save_recipes(
        self,
        recipes: list[RecipeIdea],
        group_id: int | None = None,
        member_id: int | None = None,
    ) -> list[dict]:
        saved: list[dict] = []
        with self.connect() as conn:
            recent = {
                row["recipe_signature"]
                for row in conn.execute(
                    "SELECT recipe_signature FROM recipes WHERE recipe_signature IS NOT NULL ORDER BY id DESC LIMIT 40"
                ).fetchall()
            }
            for recipe in recipes:
                signature = recipe_signature(recipe)
                if signature in recent:
                    continue
                cursor = conn.execute(
                    """
                    INSERT INTO recipes (
                        created_at, title, description, ingredients_json,
                        steps_json, time_minutes, difficulty, servings,
                        estimated_calories, protein_g, carbs_g, fats_g,
                        uses_items_json, recipe_signature, generated_for_group_id,
                        generated_for_member_id, used_recently, missing_items_json,
                        nutrition_notes, safety_notes
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        utc_now(),
                        recipe.title,
                        recipe.description,
                        json.dumps(recipe.ingredients, ensure_ascii=False),
                        json.dumps(recipe.steps, ensure_ascii=False),
                        recipe.time_minutes,
                        recipe.difficulty,
                        recipe.servings,
                        recipe.estimated_calories,
                        recipe.protein_g,
                        recipe.carbs_g,
                        recipe.fats_g,
                        json.dumps(recipe.uses_items, ensure_ascii=False),
                        signature,
                        group_id,
                        member_id,
                        1,
                        json.dumps(recipe.missing_items, ensure_ascii=False),
                        recipe.nutrition_notes,
                        recipe.safety_notes,
                    ),
                )
                saved.append(self._recipe_row_to_dict(conn.execute("SELECT * FROM recipes WHERE id = ?", (cursor.lastrowid,)).fetchone()))
                recent.add(signature)
        return saved

    def recent_recipe_context(self, limit: int = 12) -> dict:
        recipes = self.list_recipes(limit=limit)
        titles = [recipe["title"] for recipe in recipes]
        ingredients = sorted({item for recipe in recipes for item in recipe.get("uses_items", [])})
        return {"titles": titles, "used_ingredients": ingredients}

    def list_recipes(self, limit: int = 30) -> list[dict]:
        with self.connect() as conn:
            rows = conn.execute(
                "SELECT * FROM recipes ORDER BY id DESC LIMIT ?",
                (limit,),
            ).fetchall()
            return [self._recipe_row_to_dict(row) for row in rows]

    def set_favorite(self, recipe_id: int, favorite: bool) -> dict:
        with self.connect() as conn:
            conn.execute(
                "UPDATE recipes SET favorite = ? WHERE id = ?",
                (1 if favorite else 0, recipe_id),
            )
            row = conn.execute("SELECT * FROM recipes WHERE id = ?", (recipe_id,)).fetchone()
            if row is None:
                raise KeyError(f"Recipe {recipe_id} not found")
            return self._recipe_row_to_dict(row)

    def add_nutrition_note(self, request: NutritionDocumentNoteRequest) -> dict:
        with self.connect() as conn:
            cursor = conn.execute(
                """
                INSERT INTO nutrition_documents (
                    member_id, group_id, file_path, original_filename, notes, extracted_text, created_at
                ) VALUES (?, ?, NULL, NULL, ?, ?, ?)
                """,
                (request.member_id, request.group_id, request.notes, request.notes, utc_now()),
            )
            return self._document_row_to_dict(conn.execute("SELECT * FROM nutrition_documents WHERE id = ?", (cursor.lastrowid,)).fetchone())

    def save_nutrition_document(
        self,
        file_path: Path,
        original_filename: str,
        notes: str = "",
        extracted_text: str = "",
        member_id: int | None = None,
        group_id: int | None = None,
    ) -> dict:
        with self.connect() as conn:
            cursor = conn.execute(
                """
                INSERT INTO nutrition_documents (
                    member_id, group_id, file_path, original_filename, notes, extracted_text, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (member_id, group_id, str(file_path), original_filename, notes, extracted_text, utc_now()),
            )
            return self._document_row_to_dict(conn.execute("SELECT * FROM nutrition_documents WHERE id = ?", (cursor.lastrowid,)).fetchone())

    def list_nutrition_documents(self, group_id: int | None = None, member_id: int | None = None) -> list[dict]:
        with self.connect() as conn:
            where, values = self._scope_where(group_id, member_id)
            rows = conn.execute(f"SELECT * FROM nutrition_documents {where} ORDER BY id DESC", values).fetchall()
            return [self._document_row_to_dict(row) for row in rows]

    def delete_nutrition_document(self, document_id: int) -> dict:
        with self.connect() as conn:
            row = conn.execute("SELECT * FROM nutrition_documents WHERE id = ?", (document_id,)).fetchone()
            if row is None:
                raise KeyError(f"Documento {document_id} no encontrado")
            conn.execute("DELETE FROM nutrition_documents WHERE id = ?", (document_id,))
            return {"deleted": True, "document": self._document_row_to_dict(row)}

    def add_meal_log(self, request: MealLogRequest, image_path: Path | None = None) -> dict:
        consumed_at = request.consumed_at or utc_now()
        with self.connect() as conn:
            cursor = conn.execute(
                """
                INSERT INTO meal_logs (
                    member_id, group_id, source, image_path, meal_name, items_json,
                    calories, protein_g, carbs_g, fats_g, consumed_at, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    request.member_id,
                    request.group_id,
                    request.source,
                    str(image_path) if image_path else None,
                    request.meal_name,
                    json.dumps(request.items, ensure_ascii=False),
                    request.calories,
                    request.protein_g,
                    request.carbs_g,
                    request.fats_g,
                    consumed_at,
                    utc_now(),
                ),
            )
            return self._meal_row_to_dict(conn.execute("SELECT * FROM meal_logs WHERE id = ?", (cursor.lastrowid,)).fetchone())

    def list_meal_logs(self, group_id: int | None = None, member_id: int | None = None, today_only: bool = False) -> list[dict]:
        with self.connect() as conn:
            where, values = self._scope_where(group_id, member_id)
            if today_only:
                prefix = datetime.now(timezone.utc).date().isoformat()
                where = f"{where} {'AND' if where else 'WHERE'} consumed_at LIKE ?"
                values.append(f"{prefix}%")
            rows = conn.execute(f"SELECT * FROM meal_logs {where} ORDER BY consumed_at DESC", values).fetchall()
            return [self._meal_row_to_dict(row) for row in rows]

    def list_shopping_items(self, group_id: int | None = None) -> list[dict]:
        with self.connect() as conn:
            if group_id is None:
                rows = conn.execute("SELECT * FROM shopping_list_items ORDER BY status, id DESC").fetchall()
            else:
                rows = conn.execute(
                    "SELECT * FROM shopping_list_items WHERE group_id = ? ORDER BY status, id DESC",
                    (group_id,),
                ).fetchall()
            return [dict(row) for row in rows]

    def add_shopping_item(self, request: ShoppingListCreate) -> dict:
        with self.connect() as conn:
            item_id = self._upsert_shopping_item(
                conn,
                request.group_id,
                request.name,
                request.reason,
                request.priority,
                request.status,
            )
            return dict(conn.execute("SELECT * FROM shopping_list_items WHERE id = ?", (item_id,)).fetchone())

    def update_shopping_item(self, item_id: int, update: ShoppingListUpdate) -> dict:
        payload = update.model_dump(exclude_unset=True)
        if not payload:
            with self.connect() as conn:
                row = conn.execute("SELECT * FROM shopping_list_items WHERE id = ?", (item_id,)).fetchone()
                if row is None:
                    raise KeyError(f"Item {item_id} no encontrado")
                return dict(row)
        assignments = [f"{key} = ?" for key in payload]
        values = list(payload.values())
        if "name" in payload:
            assignments.append("normalized_name = ?")
            values.append(normalize_food_name(payload["name"]))
        assignments.append("updated_at = ?")
        values.append(utc_now())
        values.append(item_id)
        with self.connect() as conn:
            conn.execute(f"UPDATE shopping_list_items SET {', '.join(assignments)} WHERE id = ?", values)
            row = conn.execute("SELECT * FROM shopping_list_items WHERE id = ?", (item_id,)).fetchone()
            if row is None:
                raise KeyError(f"Item {item_id} no encontrado")
            return dict(row)

    def delete_shopping_item(self, item_id: int) -> dict:
        with self.connect() as conn:
            row = conn.execute("SELECT * FROM shopping_list_items WHERE id = ?", (item_id,)).fetchone()
            if row is None:
                raise KeyError(f"Item {item_id} no encontrado")
            conn.execute("DELETE FROM shopping_list_items WHERE id = ?", (item_id,))
            return {"deleted": True, "item": dict(row)}

    def _latest_scan(self, conn: sqlite3.Connection, group_id: int | None) -> sqlite3.Row | None:
        if group_id is None:
            return conn.execute("SELECT * FROM scans ORDER BY id DESC LIMIT 1").fetchone()
        return conn.execute(
            "SELECT * FROM scans WHERE group_id = ? OR group_id IS NULL ORDER BY id DESC LIMIT 1",
            (group_id,),
        ).fetchone()

    def _inventory_rows(self, conn: sqlite3.Connection, group_id: int | None) -> list[sqlite3.Row]:
        if group_id is None:
            return conn.execute(
                "SELECT * FROM inventory_items ORDER BY status, expires_in_days ASC, updated_at DESC"
            ).fetchall()
        return conn.execute(
            """
            SELECT * FROM inventory_items
            WHERE group_id = ? OR group_id IS NULL
            ORDER BY status, expires_in_days ASC, updated_at DESC
            """,
            (group_id,),
        ).fetchall()

    def _reconcile_inventory(
        self,
        conn: sqlite3.Connection,
        detected_items: list[FoodItemEstimate],
        group_id: int | None,
        source: str,
        location: str,
        seen_at: str,
    ) -> dict:
        seen_names = {normalize_food_name(item.name) for item in detected_items}
        updated = 0
        created = 0
        marked_missing = 0

        for item in detected_items:
            item_id = self._upsert_detected_item(conn, item, group_id, source, location, seen_at)
            if item_id:
                row = conn.execute("SELECT created_at = updated_at AS fresh FROM inventory_items WHERE id = ?", (item_id,)).fetchone()
                created += int(bool(row and row["fresh"]))
                updated += 1

        candidates = conn.execute(
            """
            SELECT * FROM inventory_items
            WHERE status = 'available'
              AND source = 'fridge_scan'
              AND location IN ('refri', 'refrigeradora', 'nevera', 'congelador', 'puerta', 'cajon', 'cajón')
              AND (group_id = ? OR (? IS NULL AND group_id IS NULL))
            """,
            (group_id, group_id),
        ).fetchall()

        for row in candidates:
            if row["normalized_name"] in seen_names or row["last_seen_at"] == seen_at:
                continue
            other_active = conn.execute(
                """
                SELECT id FROM inventory_items
                WHERE normalized_name = ?
                  AND status = 'available'
                  AND id <> ?
                  AND (group_id = ? OR (? IS NULL AND group_id IS NULL))
                  AND location NOT IN ('refri', 'refrigeradora', 'nevera', 'congelador', 'puerta', 'cajon', 'cajón')
                LIMIT 1
                """,
                (row["normalized_name"], row["id"], group_id, group_id),
            ).fetchone()
            if other_active:
                continue
            conn.execute(
                "UPDATE inventory_items SET status = 'missing', updated_at = ? WHERE id = ?",
                (seen_at, row["id"]),
            )
            marked_missing += 1
            self._upsert_shopping_item(
                conn,
                row["group_id"],
                row["name"],
                "Se acabó o no apareció en el último escaneo",
                "alta",
                "pending",
            )

        return {"created": created, "updated": updated, "marked_missing": marked_missing}

    def _upsert_detected_item(
        self,
        conn: sqlite3.Connection,
        item: FoodItemEstimate,
        group_id: int | None,
        source: str,
        location: str,
        now: str,
    ) -> int:
        normalized = normalize_food_name(item.name)
        existing = conn.execute(
            """
            SELECT * FROM inventory_items
            WHERE normalized_name = ?
              AND location = ?
              AND source = ?
              AND (group_id = ? OR (? IS NULL AND group_id IS NULL))
            ORDER BY id DESC LIMIT 1
            """,
            (normalized, location, source, group_id, group_id),
        ).fetchone()
        values = {
            "group_id": group_id,
            "name": item.name,
            "normalized_name": normalized,
            "category": item.category,
            "quantity": item.quantity,
            "unit": item.unit,
            "calories": item.calories,
            "protein_g": item.protein_g,
            "carbs_g": item.carbs_g,
            "fats_g": item.fats_g,
            "freshness": item.freshness,
            "expires_in_days": item.expires_in_days,
            "confidence": item.confidence,
            "source": source,
            "location": location,
            "status": "available",
            "last_seen_at": now,
            "created_at": now,
            "updated_at": now,
        }
        if existing:
            conn.execute(
                """
                UPDATE inventory_items
                SET name = ?, category = ?, quantity = ?, unit = ?, calories = ?,
                    protein_g = ?, carbs_g = ?, fats_g = ?, freshness = ?,
                    expires_in_days = ?, confidence = ?, status = 'available',
                    last_seen_at = ?, updated_at = ?
                WHERE id = ?
                """,
                (
                    item.name,
                    item.category,
                    item.quantity,
                    item.unit,
                    item.calories,
                    item.protein_g,
                    item.carbs_g,
                    item.fats_g,
                    item.freshness,
                    item.expires_in_days,
                    item.confidence,
                    now,
                    now,
                    existing["id"],
                ),
            )
            return int(existing["id"])
        return self._insert_inventory_item(conn, values)

    def _insert_inventory_item(self, conn: sqlite3.Connection, values: dict[str, Any]) -> int:
        cursor = conn.execute(
            """
            INSERT INTO inventory_items (
                group_id, name, normalized_name, category, quantity, unit,
                calories, protein_g, carbs_g, fats_g, freshness, expires_in_days,
                confidence, source, location, status, last_seen_at, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                values["group_id"],
                values["name"],
                values["normalized_name"],
                values["category"],
                values["quantity"],
                values["unit"],
                values["calories"],
                values["protein_g"],
                values["carbs_g"],
                values["fats_g"],
                values["freshness"],
                values["expires_in_days"],
                values["confidence"],
                values["source"],
                values["location"],
                values["status"],
                values["last_seen_at"],
                values["created_at"],
                values["updated_at"],
            ),
        )
        return int(cursor.lastrowid)

    def _upsert_shopping_item(
        self,
        conn: sqlite3.Connection,
        group_id: int | None,
        name: str,
        reason: str,
        priority: str,
        status: str,
    ) -> int:
        normalized = normalize_food_name(name)
        now = utc_now()
        existing = conn.execute(
            """
            SELECT id FROM shopping_list_items
            WHERE normalized_name = ?
              AND status = 'pending'
              AND (group_id = ? OR (? IS NULL AND group_id IS NULL))
            ORDER BY id DESC LIMIT 1
            """,
            (normalized, group_id, group_id),
        ).fetchone()
        if existing:
            conn.execute(
                "UPDATE shopping_list_items SET reason = ?, priority = ?, updated_at = ? WHERE id = ?",
                (reason, priority, now, existing["id"]),
            )
            return int(existing["id"])
        cursor = conn.execute(
            """
            INSERT INTO shopping_list_items (
                group_id, name, normalized_name, reason, priority, status, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (group_id, name, normalized, reason, priority, status, now, now),
        )
        return int(cursor.lastrowid)

    def _group_with_members(self, conn: sqlite3.Connection, row: sqlite3.Row) -> dict:
        data = dict(row)
        members = conn.execute(
            "SELECT * FROM family_members WHERE group_id = ? ORDER BY role, id",
            (row["id"],),
        ).fetchall()
        data["members"] = [self._member_row_to_dict(member) for member in members]
        return data

    def _member_row_to_dict(self, row: sqlite3.Row) -> dict:
        data = dict(row)
        data["allergies"] = self._loads(data.pop("allergies_json"), [])
        data["conditions"] = self._loads(data.pop("conditions_json"), [])
        return data

    def _recipe_row_to_dict(self, row: sqlite3.Row) -> dict:
        data = dict(row)
        data["ingredients"] = self._loads(data.pop("ingredients_json"), [])
        data["steps"] = self._loads(data.pop("steps_json"), [])
        data["uses_items"] = self._loads(data.pop("uses_items_json"), [])
        data["missing_items"] = self._loads(data.pop("missing_items_json", "[]"), [])
        data["favorite"] = bool(data["favorite"])
        return data

    def _document_row_to_dict(self, row: sqlite3.Row) -> dict:
        return dict(row)

    def _meal_row_to_dict(self, row: sqlite3.Row) -> dict:
        data = dict(row)
        data["items"] = self._loads(data.pop("items_json"), [])
        return data

    def _food_row_to_estimate(self, row: sqlite3.Row) -> FoodItemEstimate:
        return FoodItemEstimate(
            name=row["name"],
            category=row["category"],
            quantity=row["quantity"],
            unit=row["unit"],
            calories=row["calories"],
            protein_g=row["protein_g"],
            carbs_g=row["carbs_g"],
            fats_g=row["fats_g"],
            freshness=row["freshness"],
            expires_in_days=row["expires_in_days"],
            confidence=row["confidence"],
        )

    def _totals(self, rows: list[sqlite3.Row]) -> dict:
        active = [row for row in rows if row["status"] == "available"]
        return {
            "calories": sum(row["calories"] for row in active),
            "protein_g": round(sum(row["protein_g"] for row in active), 1),
            "carbs_g": round(sum(row["carbs_g"] for row in active), 1),
            "fats_g": round(sum(row["fats_g"] for row in active), 1),
        }

    def _scope_where(self, group_id: int | None, member_id: int | None) -> tuple[str, list[Any]]:
        parts: list[str] = []
        values: list[Any] = []
        if group_id is not None:
            parts.append("group_id = ?")
            values.append(group_id)
        if member_id is not None:
            parts.append("member_id = ?")
            values.append(member_id)
        return (f"WHERE {' AND '.join(parts)}" if parts else "", values)

    def _loads(self, value: str | None, fallback: Any) -> Any:
        if not value:
            return fallback
        try:
            return json.loads(value)
        except json.JSONDecodeError:
            return fallback
