import 'package:flutter/foundation.dart';
import '../services/firebase_service.dart';
import '../models/product_model.dart';

class WishlistProvider extends ChangeNotifier {
  final FirebaseService _service = FirebaseService();
  List<ProductModel> _items = [];
  bool _loading = false;

  List<ProductModel> get items => _items;
  bool get isLoading => _loading;
  int get count => _items.length;

  WishlistProvider() {
    refresh();
  }

  Future<void> refresh() async {
    _loading = true;
    notifyListeners();
    try {
      final data = await _service.getWishlistItems();
      _items = data
          .map((item) =>
              ProductModel.fromMap(item as Map<String, dynamic>, item['id']))
          .toList();
    } catch (e) {
      _items = [];
    }
    _loading = false;
    notifyListeners();
  }

  /// ✅ Add a ProductModel to wishlist
  Future<void> addItem(ProductModel product) async {
    await _service.addToWishlist(product);
    await refresh();
  }

  /// ✅ Add a product from a Map
  Future<void> addItemFromMap(Map<String, dynamic> productMap) async {
    try {
      final product = ProductModel.fromMap(
        productMap,
        productMap['id'] as String,
      );
      await _service.addToWishlist(product);
    } catch (e) {
      rethrow;
    }
    await refresh();
  }

  Future<void> removeItem(String id) async {
    await _service.removeFromWishlist(id);
    await refresh();
  }
}
