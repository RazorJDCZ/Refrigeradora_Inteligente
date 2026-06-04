class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    required this.age,
    required this.weightKg,
    required this.heightCm,
    required this.gender,
    required this.activity,
    required this.goal,
    required this.allergies,
    required this.conditions,
    required this.lastWeightUpdate,
  });

  factory UserProfile.demo() {
    return UserProfile(
      name: 'Juan Diego',
      email: 'demo@usfq.edu.ec',
      age: 24,
      weightKg: 72,
      heightCm: 174,
      gender: 'Masculino',
      activity: 'Moderada',
      goal: 'Balanceado',
      allergies: const [],
      conditions: const [],
      lastWeightUpdate: DateTime.now().subtract(const Duration(days: 35)),
    );
  }

  final String name;
  final String email;
  final int age;
  final double weightKg;
  final double heightCm;
  final String gender;
  final String activity;
  final String goal;
  final List<String> allergies;
  final List<String> conditions;
  final DateTime lastWeightUpdate;

  bool get needsWeightUpdate =>
      DateTime.now().difference(lastWeightUpdate).inDays >= 30;

  UserProfile copyWith({
    String? name,
    String? email,
    int? age,
    double? weightKg,
    double? heightCm,
    String? gender,
    String? activity,
    String? goal,
    List<String>? allergies,
    List<String>? conditions,
    DateTime? lastWeightUpdate,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      age: age ?? this.age,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      gender: gender ?? this.gender,
      activity: activity ?? this.activity,
      goal: goal ?? this.goal,
      allergies: allergies ?? this.allergies,
      conditions: conditions ?? this.conditions,
      lastWeightUpdate: lastWeightUpdate ?? this.lastWeightUpdate,
    );
  }

  Map<String, dynamic> toRecipeProfile() {
    return {
      'name': name,
      'age': age,
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'gender': gender,
      'activity': activity,
      'goal': goal,
      'allergies': allergies,
      'conditions': conditions,
      'last_weight_update': lastWeightUpdate.toIso8601String(),
    };
  }
}

class FamilyGroup {
  const FamilyGroup({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.members,
  });

  factory FamilyGroup.fromJson(Map<String, dynamic> json) {
    return FamilyGroup(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? 'Familia',
      createdAt: json['created_at']?.toString() ?? '',
      members: _asList(json['members']).map(FamilyMember.fromJson).toList(),
    );
  }

  factory FamilyGroup.demo() {
    return FamilyGroup(
      id: 1,
      name: 'Familia Demo',
      createdAt: DateTime.now().toIso8601String(),
      members: const [
        FamilyMember(
          id: 1,
          groupId: 1,
          name: 'Juan Diego',
          email: 'demo@usfq.edu.ec',
          age: 24,
          weightKg: 72,
          heightCm: 174,
          gender: 'Masculino',
          activity: 'Moderada',
          goal: 'Balanceado',
          allergies: [],
          conditions: [],
          role: 'admin',
          lastWeightUpdateAt: null,
        ),
      ],
    );
  }

  final int id;
  final String name;
  final String createdAt;
  final List<FamilyMember> members;
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.groupId,
    required this.name,
    required this.email,
    required this.age,
    required this.weightKg,
    required this.heightCm,
    required this.gender,
    required this.activity,
    required this.goal,
    required this.allergies,
    required this.conditions,
    required this.role,
    required this.lastWeightUpdateAt,
  });

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: _asInt(json['id']),
      groupId: _asInt(json['group_id']),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      age: _asInt(json['age']),
      weightKg: _asDouble(json['weight_kg']),
      heightCm: _asDouble(json['height_cm']),
      gender: json['gender']?.toString() ?? '',
      activity: json['activity']?.toString() ?? '',
      goal: json['goal']?.toString() ?? 'Balanceado',
      allergies: _asStringList(json['allergies']),
      conditions: _asStringList(json['conditions']),
      role: json['role']?.toString() ?? 'member',
      lastWeightUpdateAt: json['last_weight_update_at']?.toString(),
    );
  }

  final int id;
  final int groupId;
  final String name;
  final String email;
  final int age;
  final double weightKg;
  final double heightCm;
  final String gender;
  final String activity;
  final String goal;
  final List<String> allergies;
  final List<String> conditions;
  final String role;
  final String? lastWeightUpdateAt;
}

class InventorySnapshot {
  const InventorySnapshot({
    required this.scan,
    required this.items,
    required this.totals,
    required this.updatedAt,
  });

  factory InventorySnapshot.empty() {
    return const InventorySnapshot(
      scan: null,
      items: [],
      totals: NutritionTotals.empty,
      updatedAt: null,
    );
  }

  factory InventorySnapshot.demo() {
    return InventorySnapshot(
      scan: {'created_at': DateTime.now().toIso8601String()},
      updatedAt: DateTime.now()
          .subtract(const Duration(minutes: 14))
          .toIso8601String(),
      totals: const NutritionTotals(
        calories: 908,
        proteinG: 61,
        carbsG: 51,
        fatsG: 53,
      ),
      items: const [
        FoodItem(
          id: 1,
          name: 'Huevos',
          category: 'protein',
          quantity: 6,
          unit: 'unidad',
          calories: 420,
          proteinG: 36,
          carbsG: 3,
          fatsG: 30,
          freshness: 'fresh',
          expiresInDays: 12,
          confidence: .78,
          source: 'fridge_scan',
          location: 'refri',
          status: 'available',
        ),
        FoodItem(
          id: 2,
          name: 'Tomate',
          category: 'vegetable',
          quantity: 4,
          unit: 'unidad',
          calories: 88,
          proteinG: 4,
          carbsG: 18,
          fatsG: 1,
          freshness: 'use_soon',
          expiresInDays: 2,
          confidence: .8,
          source: 'fridge_scan',
          location: 'cajon',
          status: 'available',
        ),
        FoodItem(
          id: 3,
          name: 'Leche',
          category: 'dairy',
          quantity: 1,
          unit: 'carton',
          calories: 400,
          proteinG: 21,
          carbsG: 30,
          fatsG: 22,
          freshness: 'good',
          expiresInDays: 5,
          confidence: .75,
          source: 'fridge_scan',
          location: 'puerta',
          status: 'missing',
        ),
      ],
    );
  }

  factory InventorySnapshot.fromJson(Map<String, dynamic> json) {
    return InventorySnapshot(
      scan: json['scan'] is Map<String, dynamic>
          ? json['scan'] as Map<String, dynamic>
          : null,
      items: _asList(json['items']).map(FoodItem.fromJson).toList(),
      totals: NutritionTotals.fromJson(
        json['totals'] as Map<String, dynamic>? ?? const {},
      ),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  final Map<String, dynamic>? scan;
  final List<FoodItem> items;
  final NutritionTotals totals;
  final String? updatedAt;

  List<FoodItem> get available =>
      items.where((item) => item.status == 'available').toList();
  List<FoodItem> get missing =>
      items.where((item) => item.status != 'available').toList();
}

class NutritionTotals {
  const NutritionTotals({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
  });

  static const empty = NutritionTotals(
    calories: 0,
    proteinG: 0,
    carbsG: 0,
    fatsG: 0,
  );

  factory NutritionTotals.fromJson(Map<String, dynamic> json) {
    return NutritionTotals(
      calories: _asInt(json['calories']),
      proteinG: _asDouble(json['protein_g']),
      carbsG: _asDouble(json['carbs_g']),
      fatsG: _asDouble(json['fats_g']),
    );
  }

  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.freshness,
    required this.expiresInDays,
    required this.confidence,
    required this.source,
    required this.location,
    required this.status,
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    return FoodItem(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      quantity: _asDouble(json['quantity']),
      unit: json['unit']?.toString() ?? 'unidad',
      calories: _asInt(json['calories']),
      proteinG: _asDouble(json['protein_g']),
      carbsG: _asDouble(json['carbs_g']),
      fatsG: _asDouble(json['fats_g']),
      freshness: json['freshness']?.toString() ?? 'unknown',
      expiresInDays: _asInt(json['expires_in_days']),
      confidence: _asDouble(json['confidence']),
      source: json['source']?.toString() ?? 'manual',
      location: json['location']?.toString() ?? 'refri',
      status: json['status']?.toString() ?? 'available',
    );
  }

  final int id;
  final String name;
  final String category;
  final double quantity;
  final String unit;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String freshness;
  final int expiresInDays;
  final double confidence;
  final String source;
  final String location;
  final String status;
}

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.ingredients,
    required this.steps,
    required this.timeMinutes,
    required this.difficulty,
    required this.servings,
    required this.estimatedCalories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.usesItems,
    required this.missingItems,
    required this.nutritionNotes,
    required this.safetyNotes,
    required this.favorite,
    required this.usedRecently,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: _asInt(json['id']),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      ingredients: _asStringList(json['ingredients']),
      steps: _asStringList(json['steps']),
      timeMinutes: _asInt(json['time_minutes']),
      difficulty: json['difficulty']?.toString() ?? 'facil',
      servings: _asInt(json['servings']),
      estimatedCalories: _asInt(json['estimated_calories']),
      proteinG: _asDouble(json['protein_g']),
      carbsG: _asDouble(json['carbs_g']),
      fatsG: _asDouble(json['fats_g']),
      usesItems: _asStringList(json['uses_items']),
      missingItems: _asStringList(json['missing_items']),
      nutritionNotes: json['nutrition_notes']?.toString() ?? '',
      safetyNotes: json['safety_notes']?.toString() ?? '',
      favorite: json['favorite'] == true || json['favorite'] == 1,
      usedRecently: json['used_recently'] == null || json['used_recently'] == 1,
    );
  }

  final int id;
  final String title;
  final String description;
  final List<String> ingredients;
  final List<String> steps;
  final int timeMinutes;
  final String difficulty;
  final int servings;
  final int estimatedCalories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final List<String> usesItems;
  final List<String> missingItems;
  final String nutritionNotes;
  final String safetyNotes;
  final bool favorite;
  final bool usedRecently;
}

class MealLog {
  const MealLog({
    required this.id,
    required this.mealName,
    required this.items,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.source,
    required this.consumedAt,
  });

  factory MealLog.fromJson(Map<String, dynamic> json) {
    return MealLog(
      id: _asInt(json['id']),
      mealName: json['meal_name']?.toString() ?? '',
      items: _asStringList(json['items']),
      calories: _asInt(json['calories']),
      proteinG: _asDouble(json['protein_g']),
      carbsG: _asDouble(json['carbs_g']),
      fatsG: _asDouble(json['fats_g']),
      source: json['source']?.toString() ?? 'manual',
      consumedAt: json['consumed_at']?.toString() ?? '',
    );
  }

  final int id;
  final String mealName;
  final List<String> items;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String source;
  final String consumedAt;
}

class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.reason,
    required this.priority,
    required this.status,
  });

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      priority: json['priority']?.toString() ?? 'media',
      status: json['status']?.toString() ?? 'pending',
    );
  }

  final int id;
  final String name;
  final String reason;
  final String priority;
  final String status;
}

class NutritionDocument {
  const NutritionDocument({
    required this.id,
    required this.notes,
    required this.originalFilename,
    required this.createdAt,
  });

  factory NutritionDocument.fromJson(Map<String, dynamic> json) {
    return NutritionDocument(
      id: _asInt(json['id']),
      notes:
          json['notes']?.toString() ?? json['extracted_text']?.toString() ?? '',
      originalFilename: json['original_filename']?.toString() ?? 'Nota manual',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  final int id;
  final String notes;
  final String originalFilename;
  final String createdAt;
}

List<Map<String, dynamic>> _asList(Object? value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
  return const [];
}

List<String> _asStringList(Object? value) {
  if (value is List) {
    return value
        .map((item) => item.toString())
        .where((item) => item.isNotEmpty)
        .toList();
  }
  return const [];
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(Object? value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
