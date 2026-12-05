import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/product.dart';
import 'product_repository.dart';

/// Firestore layout, following the household ERD:
///
///   users/{userId}                           Users     user_id, names, email
///   users/{userId}/categories/{categoryId}   Category  category_id, categoryName
///   users/{userId}/products/{productId}      Item      item_id, user_id, category_id,
///                                                      name, location, expirationDate, ...
///
/// Each user gets their own category records, seeded from [ProductCategory]
/// (category_id is the enum name, categoryName is its label), and every
/// product points at one of them. The app code keeps using the enum; the
/// mapping happens here. Behaves like [InMemoryProductRepository]: create,
/// update and delete throw a [StateError] when the id already exists or can't
/// be found.
class FirestoreProductRepository implements ProductRepository {
  FirestoreProductRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  // One seeding run per user, shared by the tabs that all load at once.
  final _categoriesReady = <String, Future<void>>{};

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No user is signed in.');
    return user.uid;
  }

  /// The signed-in user's products, after making sure their categories exist.
  Future<CollectionReference<Map<String, dynamic>>> _products() async {
    final uid = _uid;
    await _categoriesReady.putIfAbsent(uid, () => _seedCategories(uid));
    return _firestore.collection('users').doc(uid).collection('products');
  }

  Future<void> _seedCategories(String uid) async {
    try {
      final categories =
          _firestore.collection('users').doc(uid).collection('categories');
      final have = (await categories.get()).docs.map((d) => d.id).toSet();
      final missing =
          ProductCategory.values.where((c) => !have.contains(c.name));
      if (missing.isEmpty) return;

      final batch = _firestore.batch();
      for (final c in missing) {
        batch.set(categories.doc(c.name), {'categoryName': c.label});
      }
      await batch.commit();
    } catch (_) {
      _categoriesReady.remove(uid); // try again on the next call
      rethrow;
    }
  }

  @override
  Future<List<Product>> getAll() async {
    final snapshot = await (await _products()).get();
    final products = <Product>[];
    for (final doc in snapshot.docs) {
      try {
        products.add(_fromDoc(doc));
      } catch (e) {
        // One malformed document shouldn't hide the rest of the shelf.
        debugPrint('Skipping unreadable product ${doc.id}: $e');
      }
    }
    return List.unmodifiable(products);
  }

  @override
  Future<Product?> getById(String id) async {
    final doc = await (await _products()).doc(id).get();
    return doc.exists ? _fromDoc(doc) : null;
  }

  @override
  Future<Product> create(Product product) async {
    final ref = (await _products()).doc(product.id);
    if ((await ref.get()).exists) {
      throw StateError('A product with id "${product.id}" already exists.');
    }
    await ref.set(_toMap(product, _uid));
    return product;
  }

  @override
  Future<Product> update(Product product) async {
    final ref = (await _products()).doc(product.id);
    if (!(await ref.get()).exists) {
      throw StateError('Product "${product.id}" was not found.');
    }
    await ref.set(_toMap(product, _uid));
    return product;
  }

  @override
  Future<void> delete(String id) async {
    final ref = (await _products()).doc(id);
    if (!(await ref.get()).exists) {
      throw StateError('Product "$id" was not found.');
    }
    await ref.delete();
  }
}

// Dates are stored as "yyyy-MM-dd" text. They're calendar dates, not moments in
// time, so this avoids them shifting a day when read in another time zone.
Map<String, dynamic> _toMap(Product p, String userId) {
  final opened = p.openedAt;
  return {
    'userId': userId,
    'categoryId': p.category.name,
    'name': p.name,
    'brand': p.brand,
    'location': p.location,
    'expirationDate': _dateString(p.expirationDate),
    'openedAt': opened == null ? null : _dateString(opened),
    'paoMonths': p.paoMonths,
    'quantity': p.quantity,
    'price': p.price,
    'notes': p.notes,
    'routineTags': p.routineTags,
  };
}

Product _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
  final openedAt = data['openedAt'] as String?;
  // Products saved before categories became records stored `category`.
  final categoryId = (data['categoryId'] ?? data['category']) as String?;
  return Product(
    id: doc.id,
    name: data['name'] as String,
    brand: data['brand'] as String,
    category:
        ProductCategory.values.asNameMap()[categoryId] ?? ProductCategory.others,
    quantity: (data['quantity'] as num).toInt(),
    price: (data['price'] as num).toDouble(),
    expirationDate: DateTime.parse(data['expirationDate'] as String),
    openedAt: openedAt == null ? null : DateTime.parse(openedAt),
    paoMonths: (data['paoMonths'] as num?)?.toInt(),
    notes: (data['notes'] as String?) ?? '',
    location: (data['location'] as String?) ?? '',
    routineTags: List<String>.from(data['routineTags'] as List? ?? const []),
  );
}

String _dateString(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';