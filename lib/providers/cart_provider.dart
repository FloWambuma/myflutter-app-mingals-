import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import '../services/firebase_service.dart';

class CartProvider extends ChangeNotifier {
  final FirebaseService _service = FirebaseService();

  List<ProductModel> _items = [];

  List<ProductModel> get items => _items;

  int get count => _items.length;

  double get totalPrice =>
      _items.fold(0, (sum, item) => sum + (item.price * item.quantity));

  CartProvider() {
    loadCart();
  }

  Future<void> loadCart() async {
    final data = await _service.getCartItems();
    _items = data.map((e) => ProductModel.fromMap(e, e['id'] as String)).toList();
    notifyListeners();
  }

  Future<void> addItem(ProductModel product) async {
    final index = _items.indexWhere((item) => item.id == product.id);
    if (index != -1) {
      _items[index].quantity += product.quantity;
      await _service.updateCartQty(product.id, _items[index].quantity);
    } else {
      _items.add(product);
      await _service.addToCart(product, qty: product.quantity);
    }
    notifyListeners();
  }

  Future<void> removeItem(String id) async {
    _items.removeWhere((element) => element.id == id);
    await _service.removeFromCart(id);
    notifyListeners();
  }

  Future<void> updateItemQuantity(String id, int quantity) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      _items[index].quantity = quantity;
      await _service.updateCartQty(id, quantity);
      notifyListeners();
    }
  }

  Future<void> checkout({
    required String pickupPoint,
    required String phoneNumber,
    required Map<String, String> selectedSizes,
    required Map<String, String> selectedColors,
  }) async {
    List<Map<String, dynamic>> orderItems = _items.map((item) {
      return {
        'productId': item.id,
        'name': item.name,
        'price': item.price,
        'qty': item.quantity,
        'size': selectedSizes[item.id] ?? '',
        'color': selectedColors[item.id] ?? '',
      };
    }).toList();

    await _service.saveOrder(
      items: orderItems,
      pickupPoint: pickupPoint,
      phoneNumber: phoneNumber,
    );

    // Clear cart
    for (var item in _items) {
      await _service.removeFromCart(item.id);
    }
    _items.clear();
    notifyListeners();
  }
}
