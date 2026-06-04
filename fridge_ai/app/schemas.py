from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


class FoodItemEstimate(BaseModel):
    name: str
    category: str = Field(description="Fruit, vegetable, protein, dairy, grain, drink, leftover, other.")
    quantity: float = Field(ge=0)
    unit: str
    calories: int = Field(ge=0)
    protein_g: float = Field(ge=0)
    carbs_g: float = Field(ge=0)
    fats_g: float = Field(ge=0)
    freshness: str = Field(description="fresh, good, use_soon, expired, unknown.")
    expires_in_days: int = Field(ge=0)
    confidence: float = Field(ge=0, le=1)


class FridgeAnalysis(BaseModel):
    items: list[FoodItemEstimate]
    total_calories: int = Field(ge=0)
    total_protein_g: float = Field(ge=0)
    total_carbs_g: float = Field(ge=0)
    total_fats_g: float = Field(ge=0)
    notes: str


class RecipeIdea(BaseModel):
    title: str
    description: str
    ingredients: list[str]
    steps: list[str]
    time_minutes: int = Field(ge=1)
    difficulty: str
    servings: int = Field(ge=1)
    estimated_calories: int = Field(ge=0)
    protein_g: float = Field(ge=0)
    carbs_g: float = Field(ge=0)
    fats_g: float = Field(ge=0)
    uses_items: list[str]
    missing_items: list[str] = []
    nutrition_notes: str = ""
    safety_notes: str = ""


class RecipeCollection(BaseModel):
    recipes: list[RecipeIdea]


class ScanResponse(BaseModel):
    scan_id: int
    created_at: datetime
    image_path: str
    analysis: FridgeAnalysis


class GenerateRecipeRequest(BaseModel):
    servings: int = 2
    dietary_goal: str = "balanced"
    avoid: list[str] = []
    allergies: list[str] = []
    conditions: list[str] = []
    calorie_target: int | None = None
    user_profile: dict[str, Any] = {}
    max_minutes: int = 35
    count: int = 4
    group_id: int | None = None
    member_id: int | None = None


class FamilyMemberBase(BaseModel):
    name: str
    email: str = ""
    age: int | None = None
    weight_kg: float | None = None
    height_cm: float | None = None
    gender: str = ""
    activity: str = ""
    goal: str = "balanced"
    allergies: list[str] = []
    conditions: list[str] = []
    role: str = "member"
    last_weight_update_at: str | None = None


class FamilyMemberCreate(FamilyMemberBase):
    pass


class FamilyMemberUpdate(BaseModel):
    name: str | None = None
    email: str | None = None
    age: int | None = None
    weight_kg: float | None = None
    height_cm: float | None = None
    gender: str | None = None
    activity: str | None = None
    goal: str | None = None
    allergies: list[str] | None = None
    conditions: list[str] | None = None
    role: str | None = None
    last_weight_update_at: str | None = None


class FamilyMember(FamilyMemberBase):
    id: int
    group_id: int
    created_at: str | None = None
    updated_at: str | None = None


class FamilyGroupCreate(BaseModel):
    name: str


class FamilyGroup(BaseModel):
    id: int
    name: str
    created_at: str
    members: list[FamilyMember] = []


class InventoryItem(BaseModel):
    id: int
    group_id: int | None = None
    name: str
    normalized_name: str
    category: str = ""
    quantity: float = 1
    unit: str = "unidad"
    calories: int = 0
    protein_g: float = 0
    carbs_g: float = 0
    fats_g: float = 0
    freshness: str = "unknown"
    expires_in_days: int = 0
    confidence: float = 1
    source: str = "manual"
    location: str = "refri"
    status: str = "available"
    last_seen_at: str | None = None
    created_at: str
    updated_at: str


class ManualInventoryItemRequest(BaseModel):
    group_id: int | None = None
    name: str
    quantity: float = Field(default=1, ge=0)
    unit: str = "unidad"
    category: str = "other"
    location: str = "despensa"
    calories: int = Field(default=0, ge=0)
    protein_g: float = Field(default=0, ge=0)
    carbs_g: float = Field(default=0, ge=0)
    fats_g: float = Field(default=0, ge=0)
    freshness: str = "unknown"
    expires_in_days: int = Field(default=0, ge=0)


class InventoryReconcileRequest(BaseModel):
    group_id: int | None = None
    location: str = "refri"
    detected_items: list[FoodItemEstimate] = []


class AutoScanRequest(BaseModel):
    group_id: int | None = None
    simulate: bool = True


class NutritionDocumentNoteRequest(BaseModel):
    member_id: int | None = None
    group_id: int | None = None
    notes: str


class NutritionDocument(BaseModel):
    id: int
    member_id: int | None = None
    group_id: int | None = None
    file_path: str | None = None
    original_filename: str | None = None
    notes: str = ""
    extracted_text: str = ""
    created_at: str


class MealLogRequest(BaseModel):
    member_id: int | None = None
    group_id: int | None = None
    source: str = "manual"
    meal_name: str
    items: list[str] = []
    calories: int = Field(default=0, ge=0)
    protein_g: float = Field(default=0, ge=0)
    carbs_g: float = Field(default=0, ge=0)
    fats_g: float = Field(default=0, ge=0)
    consumed_at: str | None = None


class MealLog(BaseModel):
    id: int
    member_id: int | None = None
    group_id: int | None = None
    source: str
    image_path: str | None = None
    meal_name: str
    items: list[str] = []
    calories: int = 0
    protein_g: float = 0
    carbs_g: float = 0
    fats_g: float = 0
    consumed_at: str
    created_at: str


class ShoppingListCreate(BaseModel):
    group_id: int | None = None
    name: str
    reason: str = "Agregado manualmente"
    priority: str = "media"
    status: str = "pending"


class ShoppingListUpdate(BaseModel):
    name: str | None = None
    reason: str | None = None
    priority: str | None = None
    status: str | None = None


class ShoppingListItem(BaseModel):
    id: int
    group_id: int | None = None
    name: str
    normalized_name: str
    reason: str
    priority: str
    status: str
    created_at: str
    updated_at: str
