import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../bloc/inventory/inventory_cubit.dart';
import '../../../bloc/inventory/inventory_state.dart';
import '../../../models/inventory_item.dart';
import '../../../utils/format_quantity.dart';
import '../../../utils/inventory_unit.dart';
import '../../../utils/parse_decimal_input.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_picker.dart';
import '../../../widgets/app_text_field.dart';

/// Icon assigned to each [ItemCategory] in the UI.
IconData _categoryIcon(ItemCategory cat) {
  switch (cat) {
    case ItemCategory.topliNapitci:
      return Icons.local_cafe;
    case ItemCategory.gaziranoPrice:
      return Icons.local_drink;
    case ItemCategory.negaziranoPrice:
      return Icons.water_drop;
    case ItemCategory.zestokoPrice:
      return Icons.liquor;
    case ItemCategory.alkoholnoPrice:
      return Icons.sports_bar;
    case ItemCategory.ostalo:
      return Icons.inventory_2_outlined;
  }
}

class AddInventoryItemForm extends StatefulWidget {
  final String venueId;
  final bool menuOnly;

  const AddInventoryItemForm({
    super.key,
    required this.venueId,
    this.menuOnly = false,
  });

  @override
  State<AddInventoryItemForm> createState() => _AddInventoryItemFormState();
}

class _AddInventoryItemFormState extends State<AddInventoryItemForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _barQuantityController = TextEditingController();
  final _storageQuantityController = TextEditingController();
  final _priceController = TextEditingController();

  String _unit = 'pcs';
  late InventoryType _inventoryType;
  ItemCategory? _category;
  bool _isLoading = false;

  /// Serving options for liquid sellable items (unit == 'L').
  final List<_ServingOptionDraft> _servingDrafts = [];

  bool get _isMenuMode => widget.menuOnly;

  /// True when the current configuration should use serving options.
  bool get _needsServingOptions =>
      _unit == 'L' && _inventoryType == InventoryType.sellable;

  @override
  void initState() {
    super.initState();
    _inventoryType = _isMenuMode ? InventoryType.recipe : InventoryType.sellable;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _barQuantityController.dispose();
    _storageQuantityController.dispose();
    _priceController.dispose();
    for (final d in _servingDrafts) {
      d.dispose();
    }
    super.dispose();
  }

  void _handleSubmit() {
    if (_formKey.currentState!.validate()) {
      final bool isRecipe = _inventoryType == InventoryType.recipe;

      // Category is required for sellable items; consumable items always use ostalo.
      final ItemCategory? resolvedCategory;
      if (_inventoryType == InventoryType.sellable) {
        if (_category == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Odaberite kategoriju artikla'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        resolvedCategory = _category;
      } else if (_inventoryType == InventoryType.consumable) {
        resolvedCategory = ItemCategory.ostalo;
      } else {
        resolvedCategory = null;
      }

      final double? barQuantity;
      final double? storageQuantity;
      if (isRecipe) {
        barQuantity = null;
        storageQuantity = null;
      } else {
        final parsedBar = tryParseDecimalInput(_barQuantityController.text);
        if (parsedBar == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unesite ispravnu količinu za šank'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        final parsedStorage =
            tryParseDecimalInput(_storageQuantityController.text);
        if (parsedStorage == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unesite ispravnu količinu za skladište'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        barQuantity = parsedBar;
        storageQuantity = parsedStorage;
      }

      // For liquid sellable items with serving options, price is per-serving
      // (stored in serving options), so item-level price is null.
      double? price;
      if (_needsServingOptions) {
        if (_servingDrafts.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Dodajte barem jednu opciju točenja za artikle u litrama'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        // Validate each serving option draft
        for (final d in _servingDrafts) {
          final size = tryParseDecimalInput(d.sizeController.text);
          final p = tryParseDecimalInput(d.priceController.text);
          if (size == null || size <= 0 || p == null || p <= 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Provjerite sve opcije točenja - veličina i cijena moraju biti ispravne'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
        price = null;
      } else if (_inventoryType == InventoryType.sellable ||
          _inventoryType == InventoryType.recipe) {
        final priceValue = _priceController.text.trim();
        if (priceValue.isNotEmpty) {
          price = tryParseDecimalInput(priceValue);
          if (price == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Unesite ispravnu cijenu'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
      }

      List<({String label, double servingSize, double price})>? servingOptions;
      if (_needsServingOptions && _servingDrafts.isNotEmpty) {
        servingOptions = _servingDrafts.map((d) {
          final size = parseDecimalInput(d.sizeController.text);
          final p = parseDecimalInput(d.priceController.text);
          final label = d.labelController.text.trim().isNotEmpty
              ? d.labelController.text.trim()
              : '${formatQuantity(size)} L';
          return (label: label, servingSize: size, price: p);
        }).toList();
      }

      context.read<InventoryCubit>().createItem(
            venueId: widget.venueId,
            name: _nameController.text.trim(),
            barQuantity: barQuantity,
            storageQuantity: storageQuantity,
            unit: isRecipe ? 'pcs' : _unit,
            inventoryType: _inventoryType,
            price: price,
            bottleSize: _needsServingOptions ? barQuantity : null,
            category: resolvedCategory,
            servingOptions: servingOptions,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<InventoryCubit, InventoryState>(
      listener: (context, state) {
        if (state is InventoryCreated) {
          final isRecipe = _inventoryType == InventoryType.recipe;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isRecipe
                    ? 'Stavka je uspješno kreirana!'
                    : 'Artikal je uspješno kreiran na šanku i u skladištu!',
              ),
              backgroundColor: Colors.green,
            ),
          );
          // Reset form
          _formKey.currentState!.reset();
          _nameController.clear();
          _barQuantityController.clear();
          _storageQuantityController.clear();
          _unit = 'pcs';
          _priceController.clear();
          _inventoryType = _isMenuMode ? InventoryType.recipe : InventoryType.sellable;
          _category = null;
          for (final d in _servingDrafts) {
            d.dispose();
          }
          _servingDrafts.clear();
          setState(() {
            _isLoading = false;
          });
        } else if (state is InventoryError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${state.message}'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
          });
        } else if (state is InventoryCreating) {
          setState(() {
            _isLoading = true;
          });
        }
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isMenuMode ? 'Dodaj stavku koja se priprema po narudžbi' : 'Dodaj artikal za inventar',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 24),
              if (!_isMenuMode) ...[
                // Inventory Type picker (only for inventory mode)
                AppPicker<InventoryType>(
                  value: _inventoryType,
                  label: 'Odaberi vrstu',
                  prefixIcon: Icons.category,
                  options: const [
                    AppPickerOption(value: InventoryType.sellable, label: 'Za prodaju (ima cijenu)', icon: Icons.shopping_cart_outlined),
                    AppPickerOption(value: InventoryType.consumable, label: 'Potrošni (bez cijene)', icon: Icons.inventory_2_outlined),
                  ],
                  onChanged: (v) {
                          if (!_isLoading && v != null) {
                            setState(() {
                              _inventoryType = v;
                              if (v == InventoryType.consumable) {
                                _priceController.clear();
                                _category = null;
                              }
                            });
                          }
                        },
                  enabled: !_isLoading,
                ),
                const SizedBox(height: 16),
                // Category picker — required for sellable items only
                if (_inventoryType == InventoryType.sellable) ...[
                  AppPicker<ItemCategory>(
                    value: _category,
                    label: 'Odaberi kategoriju *',
                    prefixIcon: _category != null
                        ? _categoryIcon(_category!)
                        : Icons.label_outline,
                    options: const [
                      AppPickerOption(
                        value: ItemCategory.topliNapitci,
                        label: 'Topli napitci',
                        icon: Icons.local_cafe,
                      ),
                      AppPickerOption(
                        value: ItemCategory.gaziranoPrice,
                        label: 'Gazirano piće',
                        icon: Icons.local_drink,
                      ),
                      AppPickerOption(
                        value: ItemCategory.negaziranoPrice,
                        label: 'Negazirano piće',
                        icon: Icons.water_drop,
                      ),
                      AppPickerOption(
                        value: ItemCategory.zestokoPrice,
                        label: 'Žestoko piće',
                        icon: Icons.liquor,
                      ),
                      AppPickerOption(
                        value: ItemCategory.alkoholnoPrice,
                        label: 'Alkoholno piće',
                        icon: Icons.sports_bar,
                      ),
                    ],
                    onChanged: (v) {
                      if (!_isLoading) setState(() => _category = v);
                    },
                    enabled: !_isLoading,
                  ),
                  const SizedBox(height: 16),
                ],
              ],
              // Name field
              AppTextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Naziv artikla *',
                  hintText: _inventoryType == InventoryType.recipe
                      ? 'npr. Espresso, Mojito, Sendvič'
                      : 'npr. Coca Cola, Mineralna voda',
                  prefixIcon: Icon(_inventoryType == InventoryType.recipe
                      ? Icons.coffee
                      : Icons.inventory_2),
                ),
                enabled: !_isLoading,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Unesite naziv artikla';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Quantity fields per location (hidden for recipe items)
              if (_inventoryType != InventoryType.recipe) ...[
                AppTextField(
                  controller: _barQuantityController,
                  decoration: const InputDecoration(
                    labelText: 'Količina — Šank *',
                    hintText: '0.0',
                    prefixIcon: Icon(Icons.local_bar),
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [DecimalSeparatorInputFormatter()],
                  enabled: !_isLoading,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Obavezno';
                    }
                    if (tryParseDecimalInput(value) == null) {
                      return 'Neispravan broj';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _storageQuantityController,
                  decoration: const InputDecoration(
                    labelText: 'Količina — Skladište *',
                    hintText: '0.0',
                    prefixIcon: Icon(Icons.warehouse),
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [DecimalSeparatorInputFormatter()],
                  enabled: !_isLoading,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Obavezno';
                    }
                    if (tryParseDecimalInput(value) == null) {
                      return 'Neispravan broj';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],
              // Unit picker when there is no price field (consumable or liquid sellable)
              if (_inventoryType != InventoryType.recipe &&
                  (_needsServingOptions ||
                      _inventoryType == InventoryType.consumable)) ...[
                AppPicker<String>(
                  value: _unit,
                  label: 'Odaberi jedinicu',
                  options: inventoryUnitsAllowed
                      .map((unit) => AppPickerOption<String>(
                            value: unit,
                            label: inventoryUnitDisplayLabel(unit),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (!_isLoading && v != null) setState(() => _unit = v);
                  },
                  enabled: !_isLoading,
                ),
                const SizedBox(height: 16),
              ],
              // Serving options section for liquid sellable items
              if (_needsServingOptions) ...[
                _buildServingOptionsSection(),
                const SizedBox(height: 16),
              ],
              // Price and unit row (for non-liquid sellable and recipe items)
              if (!_needsServingOptions &&
                  (_inventoryType == InventoryType.sellable ||
                      _inventoryType == InventoryType.recipe))
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        controller: _priceController,
                        decoration: const InputDecoration(
                          labelText: 'Cijena *',
                          hintText: '0.00',
                          prefixIcon: Icon(Icons.attach_money),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: const [DecimalSeparatorInputFormatter()],
                        enabled: !_isLoading,
                        validator: (value) {
                          if (_inventoryType == InventoryType.recipe) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Cijena je obavezna za artikle po narudžbi';
                            }
                            final parsed = tryParseDecimalInput(value);
                            if (parsed == null || parsed <= 0) {
                              return 'Unesite ispravnu cijenu';
                            }
                          } else if (value != null && value.trim().isNotEmpty) {
                            if (tryParseDecimalInput(value) == null) {
                              return 'Neispravna cijena';
                            }
                          }
                          return null;
                        },
                      ),
                    ),
                    if (_inventoryType != InventoryType.recipe) ...[
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 1,
                        child: AppPicker<String>(
                          value: _unit,
                          label: 'Odaberi jedinicu',
                          options: inventoryUnitsAllowed
                              .map((unit) => AppPickerOption<String>(
                                    value: unit,
                                    label: inventoryUnitDisplayLabel(unit),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (!_isLoading && v != null) {
                              setState(() => _unit = v);
                            }
                          },
                          enabled: !_isLoading,
                        ),
                      ),
                    ],
                  ],
                ),
              if (!_needsServingOptions &&
                  (_inventoryType == InventoryType.sellable ||
                      _inventoryType == InventoryType.recipe))
                const SizedBox(height: 16),
              if (_inventoryType == InventoryType.recipe)
                const SizedBox(height: 8),
              // Submit button
              AppButton(
                label: _isMenuMode ? 'Dodaj stavku' : 'Dodaj stavku',
                icon: Icons.add,
                variant: AppButtonVariant.success,
                onPressed: _handleSubmit,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 16),
              // Info box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.blue,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _needsServingOptions
                            ? 'Artikli u litrama prodaju se po opcijama točenja. Zalihe se prate u litrama, a svaka opcija ima svoju cijenu.'
                            : _inventoryType == InventoryType.sellable
                                ? 'Artikli za prodaju kreiraju se na šanku i u skladištu sa zasebnim početnim količinama i uključeni su u obračun smjene.'
                                : _inventoryType == InventoryType.recipe
                                    ? 'Kreirane stavke u ovom izborniku se pripremaju u ugostitljeskom objektu. Prodaja se bilježi tokom smjene i uključena je u obračun.'
                                    : 'Potrošni artikli kreiraju se na šanku i u skladištu sa zasebnim početnim količinama. Nisu uključeni u obračun smjene i ne zahtijevaju cijenu.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.blue,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServingOptionsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_bar, color: Colors.orange[700], size: 20),
              const SizedBox(width: 8),
              Text(
                'Opcije točenja',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange[700],
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _isLoading
                    ? null
                    : () {
                        setState(() {
                          _servingDrafts.add(_ServingOptionDraft());
                        });
                      },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Dodaj'),
              ),
            ],
          ),
          if (_servingDrafts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Dodajte opcije točenja (npr. 0.03 L, 0.05 L, 0.1 L) sa cijenama.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
            ),
          for (int i = 0; i < _servingDrafts.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _buildServingDraftRow(i),
          ],
        ],
      ),
    );
  }

  Widget _buildServingDraftRow(int index) {
    final draft = _servingDrafts[index];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: AppTextField(
            controller: draft.sizeController,
            decoration: InputDecoration(
              labelText: 'Veličina (L)',
              hintText: '0.03',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 12),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.straighten, size: 18),
              ),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 36, minHeight: 0),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [DecimalSeparatorInputFormatter()],
            enabled: !_isLoading,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: AppTextField(
            controller: draft.priceController,
            decoration: InputDecoration(
              labelText: 'Cijena (KM)',
              hintText: '0.00',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 12),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.attach_money, size: 18),
              ),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 36, minHeight: 0),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [DecimalSeparatorInputFormatter()],
            enabled: !_isLoading,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: Icon(Icons.close, size: 20, color: Colors.red[400]),
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          onPressed: _isLoading
              ? null
              : () {
                  setState(() {
                    _servingDrafts[index].dispose();
                    _servingDrafts.removeAt(index);
                  });
                },
        ),
      ],
    );
  }
}

class _ServingOptionDraft {
  final TextEditingController labelController = TextEditingController();
  final TextEditingController sizeController = TextEditingController();
  final TextEditingController priceController = TextEditingController();

  void dispose() {
    labelController.dispose();
    sizeController.dispose();
    priceController.dispose();
  }
}
