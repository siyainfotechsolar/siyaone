import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/models/component_master.dart';

class SearchableMasterDropdown extends StatelessWidget {
  const SearchableMasterDropdown({
    super.key,
    required this.label,
    required this.valueText,
    required this.loadOptions,
    required this.onAddNew,
    required this.onSelected,
    this.onEditOption,
    this.onDeactivateOption,
    this.allowClear = true,
    this.onClear,
    this.prefixIcon,
  });

  final String label;
  final String valueText;
  final Future<List<MasterOption>> Function() loadOptions;
  final Future<MasterOption?> Function(String name) onAddNew;
  final ValueChanged<MasterOption> onSelected;
  final Future<MasterOption?> Function(MasterOption option, String newName)?
      onEditOption;
  final Future<void> Function(MasterOption option)? onDeactivateOption;
  final bool allowClear;
  final VoidCallback? onClear;
  final IconData? prefixIcon;

  Future<void> _openPicker(BuildContext context) async {
    final picked = await showModalBottomSheet<MasterOption>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _MasterPickerSheet(
        label: label,
        loadOptions: loadOptions,
        onAddNew: onAddNew,
        onEditOption: onEditOption,
        onDeactivateOption: onDeactivateOption,
      ),
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = valueText.trim().isNotEmpty;
    return InkWell(
      onTap: () => _openPicker(context),
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (allowClear && hasValue && onClear != null)
                IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: onClear,
                ),
              const Padding(
                padding: EdgeInsets.only(right: 10),
                child: Icon(Icons.arrow_drop_down),
              ),
            ],
          ),
        ),
        child: Text(
          hasValue ? valueText : 'Select or Add $label',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: hasValue ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MasterPickerSheet extends StatefulWidget {
  const _MasterPickerSheet({
    required this.label,
    required this.loadOptions,
    required this.onAddNew,
    this.onEditOption,
    this.onDeactivateOption,
  });

  final String label;
  final Future<List<MasterOption>> Function() loadOptions;
  final Future<MasterOption?> Function(String name) onAddNew;
  final Future<MasterOption?> Function(MasterOption option, String newName)?
      onEditOption;
  final Future<void> Function(MasterOption option)? onDeactivateOption;

  @override
  State<_MasterPickerSheet> createState() => _MasterPickerSheetState();
}

class _MasterPickerSheetState extends State<_MasterPickerSheet> {
  final _searchCtrl = TextEditingController();
  List<MasterOption> _all = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final options = await widget.loadOptions();
    if (!mounted) return;
    setState(() {
      _all = options;
      _loading = false;
    });
  }

  Future<void> _promptAddNew() async {
    final ctrl = TextEditingController(text: _searchCtrl.text.trim());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add New ${widget.label}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: '${widget.label} Name *',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save & Select'),
          ),
        ],
      ),
    );

    final text = ctrl.text.trim();
    ctrl.dispose();
    if (confirmed != true || text.isEmpty) return;

    try {
      final created = await widget.onAddNew(text);
      if (created != null && mounted) {
        Navigator.of(context).pop(created);
      } else {
        await _reload();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  Future<void> _promptEdit(MasterOption opt) async {
    if (widget.onEditOption == null) return;
    final ctrl = TextEditingController(text: opt.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${widget.label}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(labelText: '${widget.label} Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    final newName = ctrl.text.trim();
    ctrl.dispose();
    if (confirmed != true || newName.isEmpty) return;
    await widget.onEditOption!(opt, newName);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _all
        : _all.where((e) => e.name.toLowerCase().contains(q)).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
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
                  Expanded(
                    child: Text(
                      'Select ${widget.label}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _promptAddNew,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text('Add ${widget.label}'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.label.toLowerCase()}...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'No matching ${widget.label.toLowerCase()} found.',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _promptAddNew,
                                icon: const Icon(Icons.add),
                                label: Text(
                                  _searchCtrl.text.trim().isNotEmpty
                                      ? '+ Add "${_searchCtrl.text.trim()}"'
                                      : '+ Add New ${widget.label}',
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final item = filtered[index];
                            return ListTile(
                              title: Text(item.name),
                              onTap: () => Navigator.of(context).pop(item),
                              trailing: (widget.onEditOption != null ||
                                      widget.onDeactivateOption != null)
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (widget.onEditOption != null)
                                          IconButton(
                                            tooltip: 'Edit',
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                            ),
                                            onPressed: () => _promptEdit(item),
                                          ),
                                        if (widget.onDeactivateOption != null)
                                          IconButton(
                                            tooltip: 'Deactivate',
                                            icon: const Icon(
                                              Icons.visibility_off_outlined,
                                              size: 18,
                                              color: AppColors.dangerRed,
                                            ),
                                            onPressed: () async {
                                              await widget.onDeactivateOption!(
                                                item,
                                              );
                                              await _reload();
                                            },
                                          ),
                                      ],
                                    )
                                  : null,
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
