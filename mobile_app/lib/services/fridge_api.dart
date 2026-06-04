import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/app_models.dart';

class FridgeApi {
  FridgeApi(String baseUrl) : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final String baseUrl;

  Future<InventorySnapshot> getInventory({int? groupId}) async {
    final data = await _get('/inventory', query: _scope(groupId));
    return InventorySnapshot.fromJson(data as Map<String, dynamic>);
  }

  Future<InventorySnapshot> inventory({int? groupId}) =>
      getInventory(groupId: groupId);

  Future<Map<String, dynamic>> autoScan({int? groupId}) {
    return _post('/inventory/auto-scan', {
      'group_id': groupId,
      'simulate': true,
    });
  }

  Future<Map<String, dynamic>> reconcileInventory({int? groupId}) {
    return _post('/inventory/reconcile', {
      'group_id': groupId,
      'location': 'refri',
      'detected_items': <Map<String, dynamic>>[],
    });
  }

  Future<FoodItem> addManualItem({
    int? groupId,
    required String name,
    required double quantity,
    required String unit,
    required String location,
    String category = 'other',
  }) async {
    final data = await _post('/inventory/manual-item', {
      'group_id': groupId,
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'location': location,
      'category': category,
    });
    return FoodItem.fromJson(data);
  }

  Future<void> addItemFromPhoto({
    int? groupId,
    required Uint8List bytes,
    required String filename,
    String location = 'despensa',
  }) async {
    await _multipart(
      '/inventory/photo-item',
      fieldName: 'image',
      bytes: bytes,
      filename: filename,
      query: {'group_id': groupId?.toString(), 'location': location},
    );
  }

  Future<List<FamilyGroup>> getFamilyGroups() async {
    final data = await _get('/family-groups');
    return (data as List)
        .whereType<Map>()
        .map((item) => FamilyGroup.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<FamilyGroup> createFamilyGroup(String name) async {
    final data = await _post('/family-groups', {'name': name});
    return FamilyGroup.fromJson(data);
  }

  Future<FamilyMember> addFamilyMember(
    int groupId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _post('/family-groups/$groupId/members', payload);
    return FamilyMember.fromJson(data);
  }

  Future<FamilyMember> updateFamilyMember(
    int memberId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _patch('/family-members/$memberId', payload);
    return FamilyMember.fromJson(data);
  }

  Future<List<Recipe>> recipes() async {
    final data = await _get('/recipes');
    return (data as List)
        .whereType<Map>()
        .map((item) => Recipe.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<Recipe>> generateRecipes({
    int? groupId,
    int? memberId,
    required UserProfile profile,
    int count = 4,
  }) async {
    final data = await _post('/recipes/generate', {
      'group_id': groupId,
      'member_id': memberId,
      'servings': 2,
      'dietary_goal': profile.goal,
      'avoid': <String>[],
      'allergies': profile.allergies,
      'conditions': profile.conditions,
      'user_profile': profile.toRecipeProfile(),
      'max_minutes': 35,
      'count': count,
    });
    final recipes = data['recipes'] as List? ?? const [];
    return recipes
        .whereType<Map>()
        .map((item) => Recipe.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<ShoppingItem>> getShoppingList({int? groupId}) async {
    final data = await _get('/shopping-list', query: _scope(groupId));
    return (data as List)
        .whereType<Map>()
        .map((item) => ShoppingItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<ShoppingItem> addShoppingListItem({
    int? groupId,
    required String name,
    String reason = 'Agregado manualmente',
    String priority = 'media',
  }) async {
    final data = await _post('/shopping-list', {
      'group_id': groupId,
      'name': name,
      'reason': reason,
      'priority': priority,
    });
    return ShoppingItem.fromJson(data);
  }

  Future<ShoppingItem> updateShoppingListItem(
    int itemId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _patch('/shopping-list/$itemId', payload);
    return ShoppingItem.fromJson(data);
  }

  Future<MealLog> addManualMealLog({
    int? groupId,
    int? memberId,
    required String mealName,
    required List<String> items,
    required int calories,
    double proteinG = 0,
    double carbsG = 0,
    double fatsG = 0,
  }) async {
    final data = await _post('/meal-logs/manual', {
      'group_id': groupId,
      'member_id': memberId,
      'source': 'manual',
      'meal_name': mealName,
      'items': items,
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fats_g': fatsG,
    });
    return MealLog.fromJson(data);
  }

  Future<void> addMealLogFromPhoto({
    int? groupId,
    int? memberId,
    required Uint8List bytes,
    required String filename,
  }) async {
    await _multipart(
      '/meal-logs/photo',
      fieldName: 'image',
      bytes: bytes,
      filename: filename,
      query: {
        'group_id': groupId?.toString(),
        'member_id': memberId?.toString(),
      },
    );
  }

  Future<List<MealLog>> getMealLogs({int? groupId, int? memberId}) async {
    final data = await _get('/meal-logs', query: _scope(groupId, memberId));
    return (data as List)
        .whereType<Map>()
        .map((item) => MealLog.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<Map<String, dynamic>> getTodaysMealLogs({
    int? groupId,
    int? memberId,
  }) async {
    return await _get('/meal-logs/today', query: _scope(groupId, memberId))
        as Map<String, dynamic>;
  }

  Future<void> uploadNutritionDocument({
    int? groupId,
    int? memberId,
    required Uint8List bytes,
    required String filename,
    String notes = '',
  }) async {
    await _multipart(
      '/nutrition-documents/upload',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      fields: {
        if (groupId != null) 'group_id': groupId.toString(),
        if (memberId != null) 'member_id': memberId.toString(),
        'notes': notes,
      },
    );
  }

  Future<NutritionDocument> addNutritionNote({
    int? groupId,
    int? memberId,
    required String notes,
  }) async {
    final data = await _post('/nutrition-documents/manual-note', {
      'group_id': groupId,
      'member_id': memberId,
      'notes': notes,
    });
    return NutritionDocument.fromJson(data);
  }

  Future<List<NutritionDocument>> getNutritionDocuments({
    int? groupId,
    int? memberId,
  }) async {
    final data = await _get(
      '/nutrition-documents',
      query: _scope(groupId, memberId),
    );
    return (data as List)
        .whereType<Map>()
        .map(
          (item) => NutritionDocument.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<dynamic> _get(
    String path, {
    Map<String, String?> query = const {},
  }) async {
    final response = await http.get(_uri(path, query: query));
    return _decode(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await http.post(
      _uri(path),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> _patch(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await http.patch(
      _uri(path),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<dynamic> _multipart(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    Map<String, String?> query = const {},
    Map<String, String> fields = const {},
  }) async {
    final request = http.MultipartRequest('POST', _uri(path, query: query));
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
    );
    final response = await http.Response.fromStream(await request.send());
    return _decode(response);
  }

  Uri _uri(String path, {Map<String, String?> query = const {}}) {
    final filtered = <String, String>{};
    query.forEach((key, value) {
      if (value != null && value.isNotEmpty) filtered[key] = value;
    });
    return Uri.parse(
      '$baseUrl$path',
    ).replace(queryParameters: filtered.isEmpty ? null : filtered);
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }
    if (response.body.isEmpty) return null;
    return jsonDecode(response.body);
  }

  Map<String, String?> _scope(int? groupId, [int? memberId]) {
    return {'group_id': groupId?.toString(), 'member_id': memberId?.toString()};
  }
}
