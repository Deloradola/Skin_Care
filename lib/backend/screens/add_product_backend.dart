import '../models/product.dart';
import '../repositories/product_repository.dart';

/// Validates the "add product" form and saves the new product.
/// Numbers arrive as text, like [SignUpBackend], so all validation lives here.
class AddProductBackend {
  AddProductBackend(this._products);

  final ProductRepository _products;

  Future<Product> addProduct({
    required String name,
    required String brand,
    required ProductCategory? category,
    required String quantity,
    required String price,
    required DateTime? expirationDate,
    DateTime? openedAt,
    String paoMonths = '',
    String location = '',
    String notes = '',
    List<String> routineTags = const [],
  }) async {
    final normalizedName = name.trim();
    final normalizedBrand = brand.trim();
    if (normalizedName.isEmpty || normalizedBrand.isEmpty) {
      throw const FormatException('Product name and brand are required.');
    }
    if (category == null) {
      throw const FormatException('Choose a category.');
    }

    final parsedQuantity = int.tryParse(quantity.trim());
    if (parsedQuantity == null || parsedQuantity < 0) {
      throw const FormatException('Quantity must be a whole number, 0 or more.');
    }
    final parsedPrice = double.tryParse(price.trim().replaceAll(',', '.'));
    if (parsedPrice == null || parsedPrice < 0) {
      throw const FormatException('Enter a valid price.');
    }
    if (expirationDate == null) {
      throw const FormatException('Choose an expiration date.');
    }
    if (openedAt != null && _dateOnly(openedAt).isAfter(_dateOnly(DateTime.now()))) {
      throw const FormatException('The opened date can\'t be in the future.');
    }

    int? parsedPao;
    final paoText = paoMonths.trim();
    if (paoText.isNotEmpty) {
      parsedPao = int.tryParse(paoText);
      if (parsedPao == null || parsedPao <= 0) {
        throw const FormatException(
          'Period after opening must be a whole number of months, 1 or more.',
        );
      }
    }

    return _products.create(
      Product(
        id: createProductId(),
        name: normalizedName,
        brand: normalizedBrand,
        category: category,
        quantity: parsedQuantity,
        price: parsedPrice,
        expirationDate: _dateOnly(expirationDate),
        openedAt: openedAt == null ? null : _dateOnly(openedAt),
        paoMonths: parsedPao,
        location: location.trim(),
        notes: notes.trim(),
        routineTags: List.unmodifiable(routineTags),
      ),
    );
  }
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);