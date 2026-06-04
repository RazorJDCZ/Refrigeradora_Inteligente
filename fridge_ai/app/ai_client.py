from __future__ import annotations

import base64
import mimetypes
from pathlib import Path

from openai import OpenAI

from .database import normalize_food_name
from .schemas import (
    FoodItemEstimate,
    FridgeAnalysis,
    GenerateRecipeRequest,
    MealLogRequest,
    RecipeCollection,
    RecipeIdea,
)


class FridgeAI:
    def __init__(self, api_key: str, model: str):
        self.client = OpenAI(api_key=api_key) if api_key else None
        self.model = model

    def normalize_food_name(self, name: str) -> str:
        return normalize_food_name(name)

    def analyze_fridge_image(self, image_path: Path) -> FridgeAnalysis:
        if self.client is None:
            return self._mock_fridge_analysis()

        image_url = self._image_as_data_url(image_path)
        try:
            response = self.client.responses.parse(
                model=self.model,
                instructions=(
                    "You are the vision system of a smart refrigerator. "
                    "Identify visible foods, estimate edible quantity, calories, macros, "
                    "freshness and expiry risk. Return conservative estimates. "
                    "If something is unclear, keep confidence low and avoid inventing."
                ),
                input=[
                    {
                        "role": "user",
                        "content": [
                            {
                                "type": "input_text",
                                "text": (
                                    "Analyze this fridge photo. Return structured data in Spanish-friendly "
                                    "names, but use numeric calories and grams. Include all visible foods."
                                ),
                            },
                            {"type": "input_image", "image_url": image_url},
                        ],
                    }
                ],
                text_format=FridgeAnalysis,
            )
            return response.output_parsed
        except Exception:
            return self._mock_fridge_analysis()

    def analyze_meal_image(self, image_path: Path) -> MealLogRequest:
        if self.client is None:
            return MealLogRequest(
                source="photo",
                meal_name="Comida fuera de casa",
                items=["arroz", "pollo", "ensalada"],
                calories=620,
                protein_g=35,
                carbs_g=72,
                fats_g=18,
            )

        image_url = self._image_as_data_url(image_path)
        try:
            response = self.client.responses.parse(
                model=self.model,
                instructions=(
                    "You estimate nutrition from meal photos for a food diary. "
                    "Be conservative, mention visible foods only, and avoid medical claims."
                ),
                input=[
                    {
                        "role": "user",
                        "content": [
                            {
                                "type": "input_text",
                                "text": (
                                    "Analyze this outside-home meal. Return a concise meal name, visible "
                                    "food items, and estimated calories/macros."
                                ),
                            },
                            {"type": "input_image", "image_url": image_url},
                        ],
                    }
                ],
                text_format=MealLogRequest,
            )
            parsed = response.output_parsed
            parsed.source = "photo"
            return parsed
        except Exception:
            return MealLogRequest(
                source="photo",
                meal_name="Comida fuera de casa",
                items=["arroz", "pollo", "ensalada"],
                calories=620,
                protein_g=35,
                carbs_g=72,
                fats_g=18,
            )

    def generate_recipes(
        self,
        inventory_items: list[dict],
        request: GenerateRecipeRequest,
        recent_context: dict | None = None,
        family_context: dict | None = None,
        nutritionist_notes: list[str] | None = None,
    ) -> RecipeCollection:
        if self.client is None:
            return self._mock_recipes(inventory_items, request)

        ingredients = [
            {
                "name": item["name"],
                "quantity": item["quantity"],
                "unit": item["unit"],
                "calories": item["calories"],
                "freshness": item["freshness"],
                "expires_in_days": item.get("expires_in_days", 0),
                "location": item.get("location", "refri"),
                "status": item.get("status", "available"),
            }
            for item in inventory_items
            if item.get("status", "available") == "available"
        ]

        try:
            response = self.client.responses.parse(
                model=self.model,
                instructions=(
                    "You are a creative nutrition chef for a smart fridge family app. "
                    "Generate practical, non-repetitive recipes from the available inventory. "
                    "Prioritize items expiring soon, avoid forbidden ingredients, respect allergies "
                    "and restrictions, and do not diagnose or replace professional medical advice. "
                    "Vary techniques such as salad, saute, bowl, soup, wrap, tortilla, oven dish, and stew. "
                    "Each recipe must include clear ingredients with quantities, beginner-friendly short steps, "
                    "nutrition estimates, used fridge items, missing items if any, and safety notes when relevant."
                ),
                input=[
                    {
                        "role": "user",
                        "content": (
                            f"Inventory: {ingredients}\n"
                            f"Generate {request.count} recipes for {request.servings} servings. "
                            f"Goal: {request.dietary_goal}. Avoid: {request.avoid}. "
                            f"Allergies: {request.allergies}. Conditions: {request.conditions}. "
                            f"Daily calorie target: {request.calorie_target}. "
                            f"User profile: {request.user_profile}. "
                            f"Family context: {family_context or {}}. "
                            f"Nutritionist notes: {nutritionist_notes or []}. "
                            f"Recent recipe titles and used ingredients: {recent_context or {}}. "
                            f"Maximum time: {request.max_minutes} minutes. "
                            "Do not repeat recent titles or near-identical ingredient combinations."
                        ),
                    }
                ],
                text_format=RecipeCollection,
            )
            return response.output_parsed
        except Exception:
            return self._mock_recipes(inventory_items, request)

    def _mock_fridge_analysis(self) -> FridgeAnalysis:
        items = [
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
                confidence=0.75,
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
            FoodItemEstimate(
                name="Huevos",
                category="protein",
                quantity=6,
                unit="unidad",
                calories=420,
                protein_g=36,
                carbs_g=3,
                fats_g=30,
                freshness="fresh",
                expires_in_days=12,
                confidence=0.78,
            ),
        ]
        return FridgeAnalysis(
            items=items,
            total_calories=sum(item.calories for item in items),
            total_protein_g=sum(item.protein_g for item in items),
            total_carbs_g=sum(item.carbs_g for item in items),
            total_fats_g=sum(item.fats_g for item in items),
            notes="Analisis demo generado sin OPENAI_API_KEY.",
        )

    def _mock_recipes(self, inventory_items: list[dict], request: GenerateRecipeRequest) -> RecipeCollection:
        available = [item["name"] for item in inventory_items if item.get("status", "available") == "available"]
        base_items = available[:4] or ["tomate", "huevo", "arroz"]
        recipes = [
            RecipeIdea(
                title="Bowl rapido de refri",
                description="Un plato balanceado usando alimentos visibles y faciles de combinar.",
                ingredients=[f"{name}: cantidad disponible" for name in base_items],
                steps=[
                    "Lava y corta los vegetales disponibles.",
                    "Calienta la proteina o base principal.",
                    "Combina todo en un bowl y ajusta sal con moderacion.",
                ],
                time_minutes=min(request.max_minutes, 20),
                difficulty="facil",
                servings=request.servings,
                estimated_calories=480,
                protein_g=28,
                carbs_g=45,
                fats_g=18,
                uses_items=base_items,
                missing_items=[],
                nutrition_notes="Demo: ajusta porciones segun el objetivo del grupo.",
                safety_notes="Estas recomendaciones no reemplazan indicaciones profesionales.",
            ),
            RecipeIdea(
                title="Salteado distinto de vegetales",
                description="Una opcion rapida para rotar tecnica y evitar recetas repetidas.",
                ingredients=[f"{name}: cantidad disponible" for name in base_items[:3]],
                steps=[
                    "Corta los ingredientes en tamanos parecidos.",
                    "Saltea primero los ingredientes mas firmes.",
                    "Sirve caliente y guarda sobrantes en un recipiente limpio.",
                ],
                time_minutes=min(request.max_minutes, 18),
                difficulty="facil",
                servings=request.servings,
                estimated_calories=390,
                protein_g=18,
                carbs_g=38,
                fats_g=14,
                uses_items=base_items[:3],
                missing_items=["aceite de oliva"],
                nutrition_notes="Prioriza alimentos proximos a vencer.",
                safety_notes="Evita ingredientes marcados como alergias o restricciones.",
            ),
        ]
        return RecipeCollection(recipes=recipes[: request.count])

    def _image_as_data_url(self, image_path: Path) -> str:
        mime_type = mimetypes.guess_type(image_path.name)[0] or "image/jpeg"
        encoded = base64.b64encode(image_path.read_bytes()).decode("ascii")
        return f"data:{mime_type};base64,{encoded}"
