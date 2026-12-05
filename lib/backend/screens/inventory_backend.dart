import '../models/product.dart';
import '../repositories/product_repository.dart';

class InventoryBackend {
  InventoryBackend(this._products);

  final ProductRepository _products;

  Future<List<Product>> loadProducts({
    String searchQuery = '',
    ProductCategory? category,
    ProductShelfStatus? status,
    DateTime? today,
  }) async {
    final query = searchQuery.trim().toLowerCase();
    final products = await _products.getAll();

    return List.unmodifiable(products.where((product) {
      final matchesQuery = query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.brand.toLowerCase().contains(query);
      final matchesCategory = category == null || product.category == category;
      final matchesStatus =
          status == null || product.shelfStatus(today: today) == status;
      return matchesQuery && matchesCategory && matchesStatus;
    }));
  }

  Future<Map<ProductCategory, int>> categoryCounts() async {
    final counts = <ProductCategory, int>{
      for (final category in ProductCategory.values) category: 0,
    };
    for (final product in await _products.getAll()) {
      counts.update(product.category, (count) => count + 1);
    }
    return Map.unmodifiable(counts);
  }

  Future<void> deleteProduct(String id) => _products.delete(id);

  /// Subtracts [amount] units from the stock of the product with [id].
  ///
  /// Throws if [amount] is less than 1, the product doesn't exist, or there
  /// isn't enough stock left. The inventory screen catches this and shows a
  /// "Couldn't update stock." message.
  Future<void> markProductUsed(String id, int amount) async {
    if (amount < 1) {
      throw ArgumentError.value(amount, 'amount', 'Must be at least 1');
    }

    final products = await _products.getAll();
    final product = products.firstWhere(
      (p) => p.id == id,
      orElse: () => throw StateError('No product with id $id'),
    );

    if (amount > product.quantity) {
      throw StateError('Only ${product.quantity} in stock');
    }

    await _products.update(
      product.copyWith(quantity: product.quantity - amount),
    );
  }
}