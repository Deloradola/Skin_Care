import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:skin_care/backend/models/product.dart';
import 'package:skin_care/backend/screens/add_product_backend.dart';
import 'package:skin_care/backend/screens/productWidget.dart';

const _routineOptions = ['AM Routine', 'PM Routine'];

/// Form for adding a product. Pops with the saved [Product], or null if the
/// user backs out.
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, required this.backend});

  final AddProductBackend backend;

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _locationController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  final _paoController = TextEditingController();
  final _notesController = TextEditingController();

  ProductCategory? _category;
  DateTime? _expiry;
  DateTime? _opened;
  final _tags = <String>{};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _locationController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _paoController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
      helpText: 'Expiration date',
    );
    if (picked != null && mounted) setState(() => _expiry = picked);
  }

  Future<void> _pickOpened() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _opened ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'Date opened',
    );
    if (picked != null && mounted) setState(() => _opened = picked);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    String? error;
    Product? added;
    try {
      added = await widget.backend.addProduct(
        name: _nameController.text,
        brand: _brandController.text,
        location: _locationController.text,
        category: _category,
        quantity: _quantityController.text,
        price: _priceController.text,
        expirationDate: _expiry,
        openedAt: _opened,
        paoMonths: _paoController.text,
        notes: _notesController.text,
        // Keep AM before PM regardless of the order they were tapped.
        routineTags: [
          for (final t in _routineOptions)
            if (_tags.contains(t)) t,
        ],
      );
    } on FormatException catch (e) {
      error = e.message; // validation errors from AddProductBackend
    } catch (e) {
      // Usually Firestore rules or no connection; the console shows which.
      debugPrint('Add product failed: $e');
      error = 'Couldn\'t save the product. Please try again.';
    }

    if (!mounted) return;
    if (added != null) {
      Navigator.pop(context, added);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Add product')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameController,
                    enabled: !_saving,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Product name'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _brandController,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Brand'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _locationController,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Location (optional)',
                      helperText: 'Where you keep it, e.g. Bathroom shelf',
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Category', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in ProductCategory.values)
                        ChoiceChip(
                          label: Text(c.label),
                          selected: _category == c,
                          onSelected:
                              _saving ? null : (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quantityController,
                          enabled: !_saving,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(labelText: 'Quantity'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _priceController,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                          ],
                          decoration: const InputDecoration(labelText: 'Price'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DateField(
                    label: 'Expiration date',
                    placeholder: 'Choose a date',
                    value: _expiry,
                    enabled: !_saving,
                    onTap: _pickExpiry,
                  ),
                  const SizedBox(height: 16),
                  _DateField(
                    label: 'Date opened (optional)',
                    placeholder: 'Not opened yet',
                    value: _opened,
                    enabled: !_saving,
                    onTap: _pickOpened,
                    onClear: () => setState(() => _opened = null),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _paoController,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Use within, in months (optional)',
                      helperText: 'The period-after-opening symbol on the label',
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Routine (optional)', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _routineOptions)
                        FilterChip(
                          label: Text(t),
                          selected: _tags.contains(t),
                          onSelected: _saving
                              ? null
                              : (on) => setState(() {
                                    on ? _tags.add(t) : _tags.remove(t);
                                  }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _notesController,
                    enabled: !_saving,
                    minLines: 2,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save product'),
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

/// A read-only field that opens a date picker when tapped.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.placeholder,
    required this.value,
    required this.onTap,
    this.onClear,
    this.enabled = true,
  });

  final String label;
  final String placeholder;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear; // shows a clear button when set and a date is chosen
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final date = value;
    final theme = Theme.of(context);

    return InkWell(
      onTap: enabled ? onTap : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: date != null && onClear != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close),
                  onPressed: enabled ? onClear : null,
                )
              : const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(
          date == null ? placeholder : formatDate(date),
          style: date == null
              ? theme.textTheme.bodyLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)
              : theme.textTheme.bodyLarge,
        ),
      ),
    );
  }
}