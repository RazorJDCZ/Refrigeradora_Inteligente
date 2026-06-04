import 'package:flutter/material.dart';

import 'models/app_models.dart';
import 'services/fridge_api.dart';
import 'services/notification_service.dart';

void main() {
  runApp(const RefrigeradoraApp());
}

class AppColors {
  static const bg = Color(0xFF0D0D0F);
  static const panel = Color(0xFF19191D);
  static const panelSoft = Color(0xFF232329);
  static const gold = Color(0xFFE5B84B);
  static const red = Color(0xFFB31D2A);
  static const cream = Color(0xFFF6E8C8);
  static const muted = Color(0xFFB7B1A4);
  static const ok = Color(0xFF5DBB88);
}

class RefrigeradoraApp extends StatelessWidget {
  const RefrigeradoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'USFQ Refrigeradora IA',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.gold,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: AppColors.bg,
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _authenticated = false;
  UserProfile _profile = UserProfile.demo();

  @override
  Widget build(BuildContext context) {
    if (!_authenticated) {
      return AuthScreen(
        defaultProfile: _profile,
        onAuthenticated: (profile) {
          setState(() {
            _profile = profile;
            _authenticated = true;
          });
        },
      );
    }
    return FridgeHome(
      profile: _profile,
      onProfileChanged: (profile) => setState(() => _profile = profile),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.defaultProfile,
    required this.onAuthenticated,
  });

  final UserProfile defaultProfile;
  final ValueChanged<UserProfile> onAuthenticated;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.defaultProfile.name,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.defaultProfile.email,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const UsfqLogo(size: 74),
                  const SizedBox(height: 24),
                  Text(
                    'Refrigeradora inteligente USFQ',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppColors.cream,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Demo familiar para inventario, recetas, nutricion y compras.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 28),
                  PanelCard(
                    child: Column(
                      children: [
                        AppTextField(label: 'Nombre', controller: _name),
                        const SizedBox(height: 12),
                        AppTextField(label: 'Correo', controller: _email),
                        const SizedBox(height: 18),
                        PrimaryButton(
                          icon: Icons.login,
                          label: 'Iniciar sesion',
                          onPressed: () {
                            widget.onAuthenticated(
                              widget.defaultProfile.copyWith(
                                name: _name.text.trim().isEmpty
                                    ? widget.defaultProfile.name
                                    : _name.text.trim(),
                                email: _email.text.trim().isEmpty
                                    ? widget.defaultProfile.email
                                    : _email.text.trim(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FridgeHome extends StatefulWidget {
  const FridgeHome({
    super.key,
    required this.profile,
    required this.onProfileChanged,
  });

  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileChanged;

  @override
  State<FridgeHome> createState() => _FridgeHomeState();
}

class _FridgeHomeState extends State<FridgeHome> {
  final _urlController = TextEditingController(text: 'http://10.0.2.2:8001');
  final _notifications = NotificationService();
  late FridgeApi _api = FridgeApi(_urlController.text);
  InventorySnapshot _inventory = InventorySnapshot.demo();
  List<Recipe> _recipes = const [];
  List<FamilyGroup> _groups = [FamilyGroup.demo()];
  List<MealLog> _mealLogs = const [];
  NutritionTotals _todayTotals = NutritionTotals.empty;
  List<ShoppingItem> _shopping = const [];
  List<NutritionDocument> _documents = const [];
  int _tab = 0;
  int? _selectedGroupId = 1;
  bool _loading = false;
  String _message = 'Modo demo listo.';

  int? get _groupId => _selectedGroupId;

  @override
  void initState() {
    super.initState();
    _notifications.initialize();
    Future.microtask(_refreshAll);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      InventoryPanel(
        inventory: _inventory,
        loading: _loading,
        onRefresh: _refreshInventory,
        onReconcile: _reconcile,
        onManualItem: _addManualInventoryItem,
        onPhotoItem: _photoTodo,
      ),
      RecipesPanel(
        recipes: _recipes,
        profile: widget.profile,
        loading: _loading,
        onGenerate: _generateRecipes,
        onAddMissing: _addMissingToShopping,
      ),
      LogPanel(
        logs: _mealLogs,
        totals: _todayTotals,
        loading: _loading,
        onManualMeal: _addManualMeal,
        onPhotoMeal: _photoTodo,
      ),
      ShoppingPanel(
        items: _shopping,
        onAdd: _addShoppingItem,
        onToggle: _toggleShopping,
      ),
      ProfilePanel(
        profile: widget.profile,
        groups: _groups,
        selectedGroupId: _selectedGroupId,
        documents: _documents,
        onProfileChanged: widget.onProfileChanged,
        onSelectGroup: (id) {
          setState(() => _selectedGroupId = id);
          _refreshAll();
        },
        onCreateGroup: _createGroup,
        onAddMember: _addMember,
        onAddNutritionNote: _addNutritionNote,
        onUploadPdf: _pdfTodo,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        surfaceTintColor: AppColors.bg,
        title: const Text('Refrigeradora IA'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            HeaderBar(
              profile: widget.profile,
              message: _message,
              urlController: _urlController,
              onApplyUrl: () {
                setState(() {
                  _api = FridgeApi(_urlController.text.trim());
                  _message = 'Backend actualizado.';
                });
                _refreshAll();
              },
            ),
            Expanded(child: pages[_tab]),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: AppColors.panel,
        indicatorColor: AppColors.red.withValues(alpha: .38),
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.kitchen), label: 'Refri'),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu),
            label: 'Recetas',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check),
            label: 'Registro',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_basket),
            label: 'Compras',
          ),
          NavigationDestination(icon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _refreshInventory(),
      _refreshRecipes(),
      _refreshGroups(),
      _refreshMeals(),
      _refreshShopping(),
      _refreshDocuments(),
    ]);
  }

  Future<void> _run(
    String fallbackMessage,
    Future<void> Function() task,
  ) async {
    setState(() => _loading = true);
    try {
      await task();
    } catch (error) {
      setState(() => _message = fallbackMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshInventory() =>
      _run('Sin backend: usando inventario demo.', () async {
        _inventory = await _api.getInventory(groupId: _groupId);
        _message = 'Inventario actualizado.';
      });

  Future<void> _refreshRecipes() =>
      _run('Recetas demo pendientes de backend.', () async {
        _recipes = await _api.recipes();
      });

  Future<void> _refreshGroups() =>
      _run('Grupo familiar demo activo.', () async {
        final groups = await _api.getFamilyGroups();
        if (groups.isNotEmpty) {
          _groups = groups;
          _selectedGroupId ??= groups.first.id;
        }
      });

  Future<void> _refreshMeals() =>
      _run('Registro nutricional demo activo.', () async {
        final today = await _api.getTodaysMealLogs(groupId: _groupId);
        final logs = today['logs'] as List? ?? const [];
        _mealLogs = logs
            .whereType<Map>()
            .map((item) => MealLog.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        _todayTotals = NutritionTotals.fromJson(
          today['totals'] as Map<String, dynamic>? ?? const {},
        );
      });

  Future<void> _refreshShopping() =>
      _run('Lista de compras local demo activa.', () async {
        _shopping = await _api.getShoppingList(groupId: _groupId);
      });

  Future<void> _refreshDocuments() =>
      _run('Notas de nutricionista demo listas.', () async {
        _documents = await _api.getNutritionDocuments(groupId: _groupId);
      });

  Future<void> _reconcile() =>
      _run('No se pudo comparar; se mantiene demo.', () async {
        await _api.autoScan(groupId: _groupId);
        _inventory = await _api.getInventory(groupId: _groupId);
        _shopping = await _api.getShoppingList(groupId: _groupId);
        _message = 'Comparacion con ultimo escaneo completada.';
      });

  Future<void> _generateRecipes() =>
      _run('No se pudieron generar recetas.', () async {
        final generated = await _api.generateRecipes(
          groupId: _groupId,
          profile: widget.profile,
          count: 4,
        );
        _recipes = generated.isEmpty ? _recipes : generated;
        _shopping = await _api.getShoppingList(groupId: _groupId);
        _message = 'Recetas diferentes generadas.';
      });

  Future<void> _addManualInventoryItem() async {
    final result = await showDialog<ManualItemDraft>(
      context: context,
      builder: (_) => const ManualItemDialog(),
    );
    if (result == null) return;
    await _run('No se pudo agregar alimento.', () async {
      await _api.addManualItem(
        groupId: _groupId,
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
        location: result.location,
        category: result.category,
      );
      _inventory = await _api.getInventory(groupId: _groupId);
      _message = 'Alimento agregado.';
    });
  }

  Future<void> _addManualMeal() async {
    final result = await showDialog<MealDraft>(
      context: context,
      builder: (_) => const MealDialog(),
    );
    if (result == null) return;
    await _run('No se pudo registrar comida.', () async {
      await _api.addManualMealLog(
        groupId: _groupId,
        mealName: result.name,
        items: result.items,
        calories: result.calories,
      );
      await _refreshMeals();
      _message = 'Comida registrada.';
    });
  }

  Future<void> _addShoppingItem() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) =>
          const SingleTextDialog(title: 'Agregar compra', label: 'Producto'),
    );
    if (result == null || result.trim().isEmpty) return;
    await _run('No se pudo agregar compra.', () async {
      await _api.addShoppingListItem(groupId: _groupId, name: result.trim());
      _shopping = await _api.getShoppingList(groupId: _groupId);
    });
  }

  Future<void> _toggleShopping(ShoppingItem item, bool bought) async {
    await _run('No se pudo actualizar compra.', () async {
      await _api.updateShoppingListItem(item.id, {
        'status': bought ? 'bought' : 'pending',
      });
      _shopping = await _api.getShoppingList(groupId: _groupId);
    });
  }

  Future<void> _addMissingToShopping(Recipe recipe) async {
    await _run('No se pudieron agregar faltantes.', () async {
      for (final item in recipe.missingItems) {
        await _api.addShoppingListItem(
          groupId: _groupId,
          name: item,
          reason: 'Necesario para receta',
        );
      }
      _shopping = await _api.getShoppingList(groupId: _groupId);
      _message = 'Faltantes agregados a compras.';
    });
  }

  Future<void> _createGroup() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const SingleTextDialog(
        title: 'Crear grupo familiar',
        label: 'Nombre del grupo',
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    await _run('No se pudo crear grupo.', () async {
      final group = await _api.createFamilyGroup(result.trim());
      _groups = await _api.getFamilyGroups();
      _selectedGroupId = group.id;
    });
  }

  Future<void> _addMember() async {
    final result = await showDialog<MemberDraft>(
      context: context,
      builder: (_) => const MemberDialog(),
    );
    if (result == null || _groupId == null) return;
    await _run('No se pudo agregar miembro.', () async {
      await _api.addFamilyMember(_groupId!, result.toJson());
      _groups = await _api.getFamilyGroups();
    });
  }

  Future<void> _addNutritionNote() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const SingleTextDialog(
        title: 'Indicacion del nutricionista',
        label: 'Nota',
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    await _run('No se pudo guardar indicacion.', () async {
      await _api.addNutritionNote(groupId: _groupId, notes: result.trim());
      _documents = await _api.getNutritionDocuments(groupId: _groupId);
    });
  }

  void _photoTodo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'TODO: conectar image_picker para seleccionar o tomar foto.',
        ),
      ),
    );
  }

  void _pdfTodo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'TODO: conectar file_picker para subir PDF sin romper la demo.',
        ),
      ),
    );
  }
}

class HeaderBar extends StatelessWidget {
  const HeaderBar({
    super.key,
    required this.profile,
    required this.message,
    required this.urlController,
    required this.onApplyUrl,
  });

  final UserProfile profile;
  final String message;
  final TextEditingController urlController;
  final VoidCallback onApplyUrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const UsfqLogo(size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, ${profile.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.cream,
                        ),
                      ),
                      Text(
                        message,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Backend',
                    controller: urlController,
                    compact: true,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Usar backend',
                  onPressed: onApplyUrl,
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class InventoryPanel extends StatelessWidget {
  const InventoryPanel({
    super.key,
    required this.inventory,
    required this.loading,
    required this.onRefresh,
    required this.onReconcile,
    required this.onManualItem,
    required this.onPhotoItem,
  });

  final InventorySnapshot inventory;
  final bool loading;
  final VoidCallback onRefresh;
  final VoidCallback onReconcile;
  final VoidCallback onManualItem;
  final VoidCallback onPhotoItem;

  @override
  Widget build(BuildContext context) {
    return AppScroll(
      children: [
        SectionTitle(
          title: 'Inventario actual',
          action: Row(
            children: [
              IconButton(
                tooltip: 'Actualizar refri',
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Comparar con ultimo escaneo',
                onPressed: onReconcile,
                icon: const Icon(Icons.compare_arrows),
              ),
            ],
          ),
        ),
        NutritionBoard(
          totals: inventory.totals,
          updatedAt: inventory.updatedAt,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrimaryButton(
                icon: Icons.add,
                label: 'Agregar alimento',
                onPressed: onManualItem,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SecondaryButton(
                icon: Icons.photo_camera,
                label: 'Agregar con foto',
                onPressed: onPhotoItem,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SectionTitle(title: 'Disponibles'),
        ...inventory.available.map(FoodItemTile.new),
        if (inventory.available.isEmpty)
          const EmptyState(text: 'No hay alimentos disponibles.'),
        const SizedBox(height: 18),
        const SectionTitle(title: 'Posiblemente agotados'),
        ...inventory.missing.map(FoodItemTile.new),
        if (inventory.missing.isEmpty)
          const EmptyState(text: 'No hay productos marcados como agotados.'),
        if (loading) const LinearProgressIndicator(color: AppColors.gold),
      ],
    );
  }
}

class NutritionBoard extends StatelessWidget {
  const NutritionBoard({
    super.key,
    required this.totals,
    required this.updatedAt,
  });

  final NutritionTotals totals;
  final String? updatedAt;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Actualizado ${relativeTime(updatedAt)}',
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MacroPill(label: 'kcal', value: totals.calories.toString()),
              MacroPill(
                label: 'proteina',
                value: '${totals.proteinG.toStringAsFixed(0)} g',
              ),
              MacroPill(
                label: 'carbs',
                value: '${totals.carbsG.toStringAsFixed(0)} g',
              ),
              MacroPill(
                label: 'grasas',
                value: '${totals.fatsG.toStringAsFixed(0)} g',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FoodItemTile extends StatelessWidget {
  const FoodItemTile(this.item, {super.key});

  final FoodItem item;

  @override
  Widget build(BuildContext context) {
    final active = item.status == 'available';
    return PanelCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: active
                ? AppColors.ok.withValues(alpha: .18)
                : AppColors.red.withValues(alpha: .2),
            child: Icon(
              active ? Icons.check : Icons.priority_high,
              color: active ? AppColors.ok : AppColors.red,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 1)} ${item.unit} · ${item.location} · ${item.source}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          AppChip(
            text: statusLabel(item.status),
            color: active ? AppColors.ok : AppColors.red,
          ),
        ],
      ),
    );
  }
}

class RecipesPanel extends StatelessWidget {
  const RecipesPanel({
    super.key,
    required this.recipes,
    required this.profile,
    required this.loading,
    required this.onGenerate,
    required this.onAddMissing,
  });

  final List<Recipe> recipes;
  final UserProfile profile;
  final bool loading;
  final VoidCallback onGenerate;
  final ValueChanged<Recipe> onAddMissing;

  @override
  Widget build(BuildContext context) {
    return AppScroll(
      children: [
        SectionTitle(
          title: 'Recetas',
          action: IconButton(
            tooltip: 'Generar recetas diferentes',
            onPressed: onGenerate,
            icon: const Icon(Icons.auto_awesome),
          ),
        ),
        PanelCard(
          child: Row(
            children: [
              const Icon(Icons.health_and_safety, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Objetivo: ${profile.goal}. Evitar alergias y restricciones seleccionadas.',
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          icon: Icons.restaurant_menu,
          label: 'Generar recetas diferentes',
          onPressed: onGenerate,
        ),
        const SizedBox(height: 16),
        if (recipes.isEmpty)
          const EmptyState(
            text: 'Genera recetas cuando tengas inventario disponible.',
          ),
        ...recipes.map(
          (recipe) => RecipeCard(
            recipe: recipe,
            onAddMissing: () => onAddMissing(recipe),
          ),
        ),
        if (loading) const LinearProgressIndicator(color: AppColors.gold),
      ],
    );
  }
}

class RecipeCard extends StatelessWidget {
  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onAddMissing,
  });

  final Recipe recipe;
  final VoidCallback onAddMissing;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          backgroundColor: AppColors.panel,
          isScrollControlled: true,
          builder: (_) =>
              RecipeDetails(recipe: recipe, onAddMissing: onAddMissing),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    recipe.title,
                    style: const TextStyle(
                      color: AppColors.cream,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
                AppChip(
                  text: recipe.usedRecently ? 'Reciente' : 'Nueva',
                  color: recipe.usedRecently ? AppColors.gold : AppColors.ok,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              recipe.description,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppChip(
                  text: '${recipe.timeMinutes} min',
                  color: AppColors.gold,
                ),
                AppChip(text: recipe.difficulty, color: AppColors.cream),
                AppChip(
                  text: '${recipe.estimatedCalories} kcal',
                  color: AppColors.red,
                ),
                AppChip(
                  text: '${recipe.proteinG.toStringAsFixed(0)} g prot',
                  color: AppColors.ok,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: recipe.usesItems
                  .take(5)
                  .map(
                    (item) => AppChip(text: item, color: AppColors.panelSoft),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class RecipeDetails extends StatelessWidget {
  const RecipeDetails({
    super.key,
    required this.recipe,
    required this.onAddMissing,
  });

  final Recipe recipe;
  final VoidCallback onAddMissing;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AppScroll(
        children: [
          Text(
            recipe.title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            recipe.description,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MacroPill(label: 'tiempo', value: '${recipe.timeMinutes} min'),
              MacroPill(label: 'porciones', value: '${recipe.servings}'),
              MacroPill(label: 'kcal', value: '${recipe.estimatedCalories}'),
              MacroPill(
                label: 'proteina',
                value: '${recipe.proteinG.toStringAsFixed(0)} g',
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle(title: 'Ingredientes'),
          ...recipe.ingredients.map((item) => ChecklistLine(text: item)),
          const SizedBox(height: 18),
          const SectionTitle(title: 'Pasos'),
          ...recipe.steps.asMap().entries.map(
            (entry) => NumberedStep(index: entry.key + 1, text: entry.value),
          ),
          const SizedBox(height: 18),
          const SectionTitle(title: 'Usa de tu refri'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recipe.usesItems
                .map((item) => AppChip(text: item, color: AppColors.ok))
                .toList(),
          ),
          if (recipe.missingItems.isNotEmpty) ...[
            const SizedBox(height: 18),
            const SectionTitle(title: 'Te falta comprar'),
            ...recipe.missingItems.map((item) => ChecklistLine(text: item)),
            const SizedBox(height: 8),
            SecondaryButton(
              icon: Icons.add_shopping_cart,
              label: 'Agregar faltantes a lista',
              onPressed: onAddMissing,
            ),
          ],
          if (recipe.nutritionNotes.isNotEmpty ||
              recipe.safetyNotes.isNotEmpty) ...[
            const SizedBox(height: 18),
            PanelCard(
              child: Text(
                '${recipe.nutritionNotes}\n${recipe.safetyNotes}',
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LogPanel extends StatelessWidget {
  const LogPanel({
    super.key,
    required this.logs,
    required this.totals,
    required this.loading,
    required this.onManualMeal,
    required this.onPhotoMeal,
  });

  final List<MealLog> logs;
  final NutritionTotals totals;
  final bool loading;
  final VoidCallback onManualMeal;
  final VoidCallback onPhotoMeal;

  @override
  Widget build(BuildContext context) {
    return AppScroll(
      children: [
        const SectionTitle(title: 'Registro de hoy'),
        NutritionBoard(
          totals: totals,
          updatedAt: DateTime.now().toIso8601String(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrimaryButton(
                icon: Icons.edit,
                label: 'Comida manual',
                onPressed: onManualMeal,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SecondaryButton(
                icon: Icons.photo_camera,
                label: 'Comida con foto',
                onPressed: onPhotoMeal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (logs.isEmpty)
          const EmptyState(
            text: 'Registra comidas fuera de casa para completar tu dia.',
          ),
        ...logs.map(
          (log) => PanelCard(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.local_dining, color: AppColors.gold),
              title: Text(
                log.mealName,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                log.items.join(', '),
                style: const TextStyle(color: AppColors.muted),
              ),
              trailing: Text(
                '${log.calories} kcal',
                style: const TextStyle(color: AppColors.gold),
              ),
            ),
          ),
        ),
        if (loading) const LinearProgressIndicator(color: AppColors.gold),
      ],
    );
  }
}

class ShoppingPanel extends StatelessWidget {
  const ShoppingPanel({
    super.key,
    required this.items,
    required this.onAdd,
    required this.onToggle,
  });

  final List<ShoppingItem> items;
  final VoidCallback onAdd;
  final void Function(ShoppingItem item, bool bought) onToggle;

  @override
  Widget build(BuildContext context) {
    return AppScroll(
      children: [
        SectionTitle(
          title: 'Lista de compras',
          action: IconButton(
            tooltip: 'Agregar producto',
            onPressed: onAdd,
            icon: const Icon(Icons.add),
          ),
        ),
        if (items.isEmpty)
          const EmptyState(
            text: 'Los faltantes del inventario y recetas apareceran aqui.',
          ),
        ...items.map((item) {
          final bought = item.status == 'bought';
          return PanelCard(
            margin: const EdgeInsets.only(bottom: 8),
            child: CheckboxListTile(
              value: bought,
              onChanged: (value) => onToggle(item, value ?? false),
              checkboxShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.ok,
              title: Text(
                item.name,
                style: TextStyle(
                  color: bought ? AppColors.muted : AppColors.cream,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                '${item.reason} · prioridad ${item.priority}',
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class ProfilePanel extends StatefulWidget {
  const ProfilePanel({
    super.key,
    required this.profile,
    required this.groups,
    required this.selectedGroupId,
    required this.documents,
    required this.onProfileChanged,
    required this.onSelectGroup,
    required this.onCreateGroup,
    required this.onAddMember,
    required this.onAddNutritionNote,
    required this.onUploadPdf,
  });

  final UserProfile profile;
  final List<FamilyGroup> groups;
  final int? selectedGroupId;
  final List<NutritionDocument> documents;
  final ValueChanged<UserProfile> onProfileChanged;
  final ValueChanged<int?> onSelectGroup;
  final VoidCallback onCreateGroup;
  final VoidCallback onAddMember;
  final VoidCallback onAddNutritionNote;
  final VoidCallback onUploadPdf;

  @override
  State<ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends State<ProfilePanel> {
  static const allergies = [
    'Lactosa',
    'Gluten',
    'Mani',
    'Nueces',
    'Mariscos',
    'Huevo',
    'Soya',
    'Pescado',
  ];
  static const conditions = [
    'Diabetes',
    'Hipertension',
    'Resistencia a la insulina',
    'Enfermedad renal',
    'Gastritis',
    'Colesterol alto',
    'Anemia',
    'Dieta vegetariana',
    'Dieta vegana',
  ];
  late final TextEditingController _weight = TextEditingController(
    text: widget.profile.weightKg.toStringAsFixed(0),
  );

  @override
  Widget build(BuildContext context) {
    FamilyGroup? selected;
    for (final group in widget.groups) {
      if (group.id == widget.selectedGroupId) {
        selected = group;
        break;
      }
    }
    return AppScroll(
      children: [
        const SectionTitle(title: 'Cuenta'),
        if (widget.profile.needsWeightUpdate)
          PanelCard(
            child: Row(
              children: [
                const Icon(Icons.monitor_weight, color: AppColors.gold),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Han pasado mas de 30 dias desde la ultima actualizacion de peso.',
                    style: TextStyle(color: AppColors.cream),
                  ),
                ),
                IconButton(
                  tooltip: 'Guardar peso',
                  onPressed: _saveWeight,
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        PanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.profile.name,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 10),
              AppTextField(
                label: 'Peso kg',
                controller: _weight,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              SecondaryButton(
                icon: Icons.save,
                label: 'Guardar peso',
                onPressed: _saveWeight,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle(title: 'Alergias'),
        ChipSelector(
          options: allergies,
          selected: widget.profile.allergies,
          onChanged: (values) => widget.onProfileChanged(
            widget.profile.copyWith(allergies: values),
          ),
        ),
        const SizedBox(height: 18),
        const SectionTitle(title: 'Restricciones'),
        ChipSelector(
          options: conditions,
          selected: widget.profile.conditions,
          onChanged: (values) => widget.onProfileChanged(
            widget.profile.copyWith(conditions: values),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Estas recomendaciones no reemplazan la indicacion de un profesional de salud.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 18),
        SectionTitle(
          title: 'Grupo familiar',
          action: Row(
            children: [
              IconButton(
                tooltip: 'Crear grupo',
                onPressed: widget.onCreateGroup,
                icon: const Icon(Icons.group_add),
              ),
              IconButton(
                tooltip: 'Agregar miembro',
                onPressed: widget.onAddMember,
                icon: const Icon(Icons.person_add),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.groups.map((group) {
            final active = group.id == widget.selectedGroupId;
            return ChoiceChip(
              label: Text(group.name),
              selected: active,
              onSelected: (_) => widget.onSelectGroup(group.id),
              selectedColor: AppColors.gold.withValues(alpha: .28),
              backgroundColor: AppColors.panel,
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        if (selected == null)
          const EmptyState(text: 'Crea o selecciona un grupo familiar.'),
        if (selected != null)
          ...selected.members.map((member) => MemberCard(member: member)),
        const SizedBox(height: 18),
        SectionTitle(
          title: 'Indicaciones',
          action: Row(
            children: [
              IconButton(
                tooltip: 'Escribir nota',
                onPressed: widget.onAddNutritionNote,
                icon: const Icon(Icons.note_add),
              ),
              IconButton(
                tooltip: 'Subir PDF',
                onPressed: widget.onUploadPdf,
                icon: const Icon(Icons.picture_as_pdf),
              ),
            ],
          ),
        ),
        if (widget.documents.isEmpty)
          const EmptyState(text: 'Agrega notas o sube PDF del nutricionista.'),
        ...widget.documents.map(
          (doc) => PanelCard(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description, color: AppColors.gold),
              title: Text(
                doc.originalFilename,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                doc.notes,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _saveWeight() {
    final value =
        double.tryParse(_weight.text.replaceAll(',', '.')) ??
        widget.profile.weightKg;
    widget.onProfileChanged(
      widget.profile.copyWith(
        weightKg: value,
        lastWeightUpdate: DateTime.now(),
      ),
    );
  }
}

class MemberCard extends StatelessWidget {
  const MemberCard({super.key, required this.member});

  final FamilyMember member;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  member.name,
                  style: const TextStyle(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              AppChip(text: member.role, color: AppColors.gold),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Objetivo: ${member.goal}',
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ...member.allergies.map(
                (item) => AppChip(text: item, color: AppColors.red),
              ),
              ...member.conditions.map(
                (item) => AppChip(text: item, color: AppColors.gold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ChipSelector extends StatelessWidget {
  const ChipSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final active = selected.contains(option);
        return FilterChip(
          label: Text(option),
          selected: active,
          selectedColor: AppColors.red.withValues(alpha: .34),
          backgroundColor: AppColors.panel,
          onSelected: (value) {
            final next = [...selected];
            value ? next.add(option) : next.remove(option);
            onChanged(next);
          },
        );
      }).toList(),
    );
  }
}

class ManualItemDialog extends StatefulWidget {
  const ManualItemDialog({super.key});

  @override
  State<ManualItemDialog> createState() => _ManualItemDialogState();
}

class _ManualItemDialogState extends State<ManualItemDialog> {
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _unit = TextEditingController(text: 'unidad');
  final _category = TextEditingController(text: 'other');
  String _location = 'despensa';

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Agregar alimento',
      child: Column(
        children: [
          AppTextField(label: 'Nombre', controller: _name),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Cantidad',
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppTextField(label: 'Unidad', controller: _unit),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppTextField(label: 'Categoria', controller: _category),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _location,
            items:
                const [
                      'despensa',
                      'mesa',
                      'congelador',
                      'fuera_de_refri',
                      'fuera_de_casa',
                      'refri',
                    ]
                    .map(
                      (item) =>
                          DropdownMenuItem(value: item, child: Text(item)),
                    )
                    .toList(),
            onChanged: (value) =>
                setState(() => _location = value ?? _location),
            decoration: inputDecoration('Ubicacion'),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            icon: Icons.check,
            label: 'Guardar',
            onPressed: () => Navigator.pop(
              context,
              ManualItemDraft(
                name: _name.text.trim(),
                quantity:
                    double.tryParse(_quantity.text.replaceAll(',', '.')) ?? 1,
                unit: _unit.text.trim().isEmpty ? 'unidad' : _unit.text.trim(),
                category: _category.text.trim().isEmpty
                    ? 'other'
                    : _category.text.trim(),
                location: _location,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MealDialog extends StatefulWidget {
  const MealDialog({super.key});

  @override
  State<MealDialog> createState() => _MealDialogState();
}

class _MealDialogState extends State<MealDialog> {
  final _name = TextEditingController();
  final _items = TextEditingController();
  final _calories = TextEditingController(text: '0');

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Registrar comida',
      child: Column(
        children: [
          AppTextField(label: 'Nombre de comida', controller: _name),
          const SizedBox(height: 10),
          AppTextField(
            label: 'Alimentos separados por coma',
            controller: _items,
          ),
          const SizedBox(height: 10),
          AppTextField(
            label: 'Calorias estimadas',
            controller: _calories,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            icon: Icons.check,
            label: 'Guardar',
            onPressed: () => Navigator.pop(
              context,
              MealDraft(
                name: _name.text.trim().isEmpty
                    ? 'Comida manual'
                    : _name.text.trim(),
                items: _items.text
                    .split(',')
                    .map((item) => item.trim())
                    .where((item) => item.isNotEmpty)
                    .toList(),
                calories: int.tryParse(_calories.text) ?? 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MemberDialog extends StatefulWidget {
  const MemberDialog({super.key});

  @override
  State<MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<MemberDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _goal = TextEditingController(text: 'Balanceado');

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Agregar miembro',
      child: Column(
        children: [
          AppTextField(label: 'Nombre', controller: _name),
          const SizedBox(height: 10),
          AppTextField(label: 'Correo', controller: _email),
          const SizedBox(height: 10),
          AppTextField(label: 'Objetivo', controller: _goal),
          const SizedBox(height: 16),
          PrimaryButton(
            icon: Icons.person_add,
            label: 'Guardar',
            onPressed: () => Navigator.pop(
              context,
              MemberDraft(
                name: _name.text.trim(),
                email: _email.text.trim(),
                goal: _goal.text.trim(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SingleTextDialog extends StatefulWidget {
  const SingleTextDialog({super.key, required this.title, required this.label});

  final String title;
  final String label;

  @override
  State<SingleTextDialog> createState() => _SingleTextDialogState();
}

class _SingleTextDialogState extends State<SingleTextDialog> {
  final _controller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.title,
      child: Column(
        children: [
          AppTextField(
            label: widget.label,
            controller: _controller,
            minLines: widget.label == 'Nota' ? 4 : 1,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            icon: Icons.check,
            label: 'Guardar',
            onPressed: () => Navigator.pop(context, _controller.text),
          ),
        ],
      ),
    );
  }
}

class ManualItemDraft {
  const ManualItemDraft({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.location,
    required this.category,
  });
  final String name;
  final double quantity;
  final String unit;
  final String location;
  final String category;
}

class MealDraft {
  const MealDraft({
    required this.name,
    required this.items,
    required this.calories,
  });
  final String name;
  final List<String> items;
  final int calories;
}

class MemberDraft {
  const MemberDraft({
    required this.name,
    required this.email,
    required this.goal,
  });
  final String name;
  final String email;
  final String goal;

  Map<String, dynamic> toJson() {
    return {
      'name': name.isEmpty ? 'Miembro' : name,
      'email': email,
      'age': 0,
      'weight_kg': 0,
      'height_cm': 0,
      'gender': '',
      'activity': '',
      'goal': goal.isEmpty ? 'Balanceado' : goal,
      'allergies': <String>[],
      'conditions': <String>[],
      'role': 'member',
    };
  }
}

class AppScroll extends StatelessWidget {
  const AppScroll({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class PanelCard extends StatelessWidget {
  const PanelCard({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: .06)),
      ),
      child: child,
    );
  }
}

class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class UsfqLogo extends StatelessWidget {
  const UsfqLogo({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Image.asset('assets/images/usfq_logo.png', fit: BoxFit.contain),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType,
    this.compact = false,
    this.minLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool compact;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: minLines > 1 ? 6 : 1,
      keyboardType: keyboardType,
      style: const TextStyle(color: AppColors.cream),
      decoration: inputDecoration(label).copyWith(
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 10 : 14,
        ),
      ),
    );
  }
}

InputDecoration inputDecoration(String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: AppColors.muted),
    filled: true,
    fillColor: AppColors.panelSoft,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: .08)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.gold),
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.red,
        foregroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.gold,
        side: const BorderSide(color: AppColors.gold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.cream,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class MacroPill extends StatelessWidget {
  const MacroPill({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 78),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.panelSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.cream,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class AppChip extends StatelessWidget {
  const AppChip({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: color == AppColors.panelSoft ? 1 : .18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .5)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.cream,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class ChecklistLine extends StatelessWidget {
  const ChecklistLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_box_outline_blank,
            size: 20,
            color: AppColors.gold,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(color: AppColors.cream)),
          ),
        ],
      ),
    );
  }
}

class NumberedStep extends StatelessWidget {
  const NumberedStep({super.key, required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.red,
            foregroundColor: AppColors.cream,
            child: Text(index.toString()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: AppColors.cream)),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: AppColors.muted)),
          ),
        ],
      ),
    );
  }
}

String statusLabel(String status) {
  switch (status) {
    case 'missing':
      return 'agotado';
    case 'shopping_needed':
      return 'comprar';
    case 'expired':
      return 'vencido';
    case 'consumed':
      return 'consumido';
    default:
      return 'disponible';
  }
}

String relativeTime(String? iso) {
  if (iso == null || iso.isEmpty) return 'sin escaneo';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return 'recientemente';
  final diff = DateTime.now().difference(parsed.toLocal());
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'hace ${diff.inHours} h';
  return 'hace ${diff.inDays} dias';
}
