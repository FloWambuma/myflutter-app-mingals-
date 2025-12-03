import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/product_model.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  FirebaseFirestore get firestore => _firestore;
  FirebaseAuth get auth => _auth;

  // ================= USER =================
  Future<void> createUserProfileIfNotExists({String phone = ''}) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final doc = _firestore.collection("users").doc(user.uid);
    final snap = await doc.get();

    if (!snap.exists) {
      await doc.set({
        "uid": user.uid,
        "email": user.email,
        "name": user.email?.split("@")[0] ?? "",
        "phone": phone,
        "role": "Customer",
        "points": 0,
        "createdAt": DateTime.now(),
        "accountOrders": [],
      });
    }
  }

  // ================= PRODUCTS =================
  Future<List<Map<String, dynamic>>> getProducts() async {
    final snapshot = await _firestore.collection('products').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'name': data['name'] ?? '',
        'price': (data['price'] ?? 0).toDouble(),
        'description': data['description'] ?? '',
        'category': data['category'] ?? '',
        'images': List<String>.from(data['images'] ?? []),
        'stock': data['stock'] ?? 0,
        'sizes': List<String>.from(data['sizes'] ?? []),
        'colors': List<String>.from(data['colors'] ?? []),
        'points': data['points'] ?? 0,
      };
    }).toList();
  }

  Future<ProductModel?> getProductById(String id) async {
    final doc = await _firestore.collection('products').doc(id).get();
    if (!doc.exists) return null;
    return ProductModel.fromMap(doc.data()!, doc.id);
  }

  Future<void> deleteProduct(String id) async {
    await _firestore.collection('products').doc(id).delete();
  }

  // ================= WISHLIST =================
  Future<void> addToWishlist(ProductModel product) async {
    final uid = _auth.currentUser!.uid;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wishlist')
        .doc(product.id)
        .set({
      "id": product.id,
      "name": product.name,
      "price": product.price,
      "images": product.images,
      "category": product.category,
      "size": product.sizes.isNotEmpty ? product.sizes[0] : '',
      "color": product.colors,
      "addedAt": DateTime.now(),
    });
  }

  Future<void> removeFromWishlist(String id) async {
    final uid = _auth.currentUser!.uid;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wishlist')
        .doc(id)
        .delete();
  }

  Future<List<Map<String, dynamic>>> getWishlistItems() async {
    final uid = _auth.currentUser!.uid;
    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('wishlist')
        .get();
    return snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data() as Map<String, dynamic>})
        .toList();
  }

  // ================= CART =================
  Future<void> addToCart(
    ProductModel product, {
    String? selectedSize,
    String? selectedColor,
    int qty = 1,
  }) async {
    final uid = _auth.currentUser!.uid;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('cart')
        .doc(product.id)
        .set({
      "id": product.id,
      "name": product.name,
      "price": product.price,
      "images": product.images,
      "category": product.category,
      "qty": qty,
      "selectedSize":
          selectedSize ?? (product.sizes.isNotEmpty ? product.sizes[0] : ''),
      "selectedColor":
          selectedColor ?? (product.colors.isNotEmpty ? product.colors[0] : ''),
      "addedAt": DateTime.now(),
    }, SetOptions(merge: true));
  }

  Future<void> updateCartQty(String id, int qty) async {
    final uid = _auth.currentUser!.uid;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('cart')
        .doc(id)
        .update({"qty": qty});
  }

  Future<void> removeFromCart(String id) async {
    final uid = _auth.currentUser!.uid;
    await _firestore.collection('users').doc(uid).collection('cart').doc(id).delete();
  }

  Future<List<Map<String, dynamic>>> getCartItems() async {
    final uid = _auth.currentUser!.uid;
    final snapshot = await _firestore.collection('users').doc(uid).collection('cart').get();
    return snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data() as Map<String, dynamic>})
        .toList();
  }

  // ================= ORDERS =================
  Future<void> saveOrder({
    required List<Map<String, dynamic>> items,
    required String pickupPoint,
    required String phoneNumber,
    String? userId, // optional userId for admin
    String? orderId, // ✅ optional orderId
  }) async {
    final uid = userId ?? _auth.currentUser!.uid;

    double totalPrice = 0;
    for (var item in items) {
      totalPrice += (item["price"] ?? 0) * (item["qty"] ?? 1);
    }

    final orderData = {
      "userId": uid,
      "items": items,
      "totalPrice": totalPrice,
      "pickupPoint": pickupPoint,
      "phoneNumber": phoneNumber,
      "date": DateTime.now(),
      "status": "Pending",
    };

    // Save in main orders collection
    final orderRef = orderId != null
        ? _firestore.collection('orders').doc(orderId)
        : await _firestore.collection('orders').add(orderData);

    if (orderId != null) {
      await orderRef.set(orderData, SetOptions(merge: true));
    }

    // Also add under user
    await _firestore.collection('users').doc(uid).update({
      "accountOrders": FieldValue.arrayUnion([
        {
          "orderId": orderRef.id,
          ...orderData,
        }
      ])
    });

    // Reward points for customer (skip if admin)
    if (userId == null) {
      int pointsGained = (totalPrice / 100 * 5).round();
      await _firestore.collection('users').doc(uid).update({
        "points": FieldValue.increment(pointsGained),
      });

      // Remove from cart
      for (var item in items) {
        await removeFromCart(item["productId"] ?? item["id"]);
      }
    }
  }

  Future<List<Map<String, dynamic>>> getOrders({String? uid}) async {
    Query query = _firestore.collection('orders');
    if (uid != null) query = query.where('userId', isEqualTo: uid);
    final snapshot = await query.orderBy('date', descending: true).get();
    return snapshot.docs
        .map((doc) => {'id': doc.id, ...doc.data() as Map<String, dynamic>})
        .toList();
  }
}
