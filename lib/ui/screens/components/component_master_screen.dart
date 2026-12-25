import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/component_master.dart';
import 'component_form_screen.dart';

class ComponentMasterScreen extends StatefulWidget {
  const ComponentMasterScreen({super.key});

  @override
  State<ComponentMasterScreen> createState() => _ComponentMasterScreenState();
}

class _ComponentMasterScreenState extends State<ComponentMasterScreen> {
  final _searchCtrl = TextEditingController();
  List<MasterOption> _categories = [];
  List<SolarComponent> _components = [];
  int? _selectedCategoryId;
  bool _showInactive = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final cats = await db.getCategories();
    final comps = await db.getComponents(
      categoryId: _selectedCategoryId,
      query: _searchCtrl.text,
      includeInactive: _showInactive,
    );
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _components = comps;
      _loading = false;
    });
  }

  Future<void> _openForm([SolarComponent? component]) async {
    final result = await Navigator.of(context).push<SolarComponent>(
      MaterialPageRoute(
        builder: (_) => ComponentFormScreen(
          existingComponent: component,
          initialCategoryId: _selectedCategoryId,
        ),
      ),
    );
    if (result != null) {
      await _load();
    }
  }

  Future<void> _toggleActive(SolarComponent c) async {
    if (c.id == null) return;
    await DatabaseHelper.instance.setComponentActive(c.id!, !c.isActive);
    await _load();
  }

  Future<void> _deleteComponent(SolarComponent c) async {
    if (c.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Component?'),
        content: Text(
          'Delete "${c.componentName}" from Component Master? Saved proposals and invoices will keep their original values.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await DatabaseHelper.instance.deleteComponent(c.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Component Master'),
        actions: [
          IconButton(
            tooltip: _showInactive ? 'Hide Inactive' : 'Show Inactive',
            onPressed: () {
              setState(() => _showInactive = !_showInactive);
              _load();
            },
            icon: Icon(
              _showInactive ? Icons.visibility : Icons.visibility_off_outlined,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Component'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search component, brand, model or spec...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                      )
                    : null,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _selectedCategoryId == null,
                  onSelected: (_) {
                    setState(() => _selectedCategoryId = null);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                ..._categories.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(cat.name),
                      selected: _selectedCategoryId == cat.id,
                      onSelected: (_) {
                        setState(() => _selectedCategoryId = cat.id);
                        _load();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _components.isEmpty
                    ? const Center(
                        child: Text(
                          'No components in this category yet.\nTap "Add Component" to add brands, models & rates.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                          itemCount: _components.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final c = _components[index];
                            final subParts = [
                              if (c.brandName.isNotEmpty) c.brandName,
                              if (c.modelName.isNotEmpty) c.modelName,
                              if (c.specificationName.isNotEmpty)
                                c.specificationName,
                              if (c.wattageCapacity.isNotEmpty)
                                c.wattageCapacity,
                            ];
                            return Card(
                              child: ListTile(
                                onTap: () => _openForm(c),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        c.componentName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: c.isActive
                                              ? AppColors.textPrimary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (!c.isActive)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.cardBorder,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'Inactive',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${c.categoryName}${subParts.isNotEmpty ? ' • ${subParts.join(' | ')}' : ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Sell: ${AppFormatters.currencyCompact(c.sellingRate)} / ${c.unitName}  •  Buy: ${AppFormatters.currencyCompact(c.purchaseRate)}  •  GST ${AppFormatters.quantity(c.gstRate)}%',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.secondaryGreen,
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (action) {
                                    if (action == 'edit') {
                                      _openForm(c);
                                    } else if (action == 'toggle') {
                                      _toggleActive(c);
                                    } else if (action == 'delete') {
                                      _deleteComponent(c);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit'),
                                    ),
                                    PopupMenuItem(
                                      value: 'toggle',
                                      child: Text(
                                        c.isActive ? 'Deactivate' : 'Activate',
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
