import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/db/database_helper.dart';
import '../../data/models/component_master.dart';
import '../screens/components/component_form_screen.dart';

class ComponentPickerSheet extends StatefulWidget {
  const ComponentPickerSheet({super.key, this.initialCategoryName});

  final String? initialCategoryName;

  static Future<SolarComponent?> show(
    BuildContext context, {
    String? initialCategoryName,
  }) {
    return showModalBottomSheet<SolarComponent>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) =>
          ComponentPickerSheet(initialCategoryName: initialCategoryName),
    );
  }

  @override
  State<ComponentPickerSheet> createState() => _ComponentPickerSheetState();
}

class _ComponentPickerSheetState extends State<ComponentPickerSheet> {
  final _searchCtrl = TextEditingController();
  List<MasterOption> _categories = [];
  List<SolarComponent> _components = [];
  int? _categoryId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load(selectInitial: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool selectInitial = false}) async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final cats = await db.getCategories();
    if (selectInitial &&
        _categoryId == null &&
        widget.initialCategoryName != null) {
      final match = cats.where(
        (c) =>
            c.name.trim().toLowerCase() ==
            widget.initialCategoryName!.trim().toLowerCase(),
      );
      if (match.isNotEmpty) {
        _categoryId = match.first.id;
      }
    }
    final comps = await db.getComponents(
      categoryId: _categoryId,
      query: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _components = comps;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Select Component',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      final created =
                          await Navigator.of(context).push<SolarComponent>(
                        MaterialPageRoute(
                          builder: (_) => ComponentFormScreen(
                            initialCategoryId: _categoryId,
                          ),
                        ),
                      );
                      if (created != null && context.mounted) {
                        Navigator.of(context).pop(created);
                      }
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Component'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => _load(),
                decoration: InputDecoration(
                  hintText: 'Search panel, inverter, cable, brand...',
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
                    selected: _categoryId == null,
                    onSelected: (_) {
                      setState(() => _categoryId = null);
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                  ..._categories.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(cat.name),
                        selected: _categoryId == cat.id,
                        onSelected: (_) {
                          setState(() => _categoryId = cat.id);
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
                            'No components saved yet.\nTap "New Component" to add one.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _components.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final c = _components[index];
                            return Card(
                              child: ListTile(
                                onTap: () => Navigator.of(context).pop(c),
                                title: Text(
                                  c.componentName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    c.categoryName,
                                    if (c.brandName.isNotEmpty) c.brandName,
                                    if (c.modelName.isNotEmpty) c.modelName,
                                    if (c.specificationName.isNotEmpty)
                                      c.specificationName,
                                  ].join(' • '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      AppFormatters.currencyCompact(
                                        c.sellingRate,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.secondaryGreen,
                                      ),
                                    ),
                                    Text(
                                      'per ${c.unitName}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }
}
