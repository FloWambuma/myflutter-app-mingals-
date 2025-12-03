import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import 'payment_screen.dart';
import 'dart:convert'; // for base64Decode


class CheckoutDetailsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> cartItems;

  const CheckoutDetailsScreen({
    super.key,
    required this.cartItems,
  });

  @override
  State<CheckoutDetailsScreen> createState() => _CheckoutDetailsScreenState();
}

class _CheckoutDetailsScreenState extends State<CheckoutDetailsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController pickupController = TextEditingController();
  Map<String, String> selectedSizes = {};
  Map<String, String> selectedColors = {};

  final FirebaseService service = FirebaseService();

  @override
  void dispose() {
    pickupController.dispose();
    super.dispose();
  }

  double calculateTotal() {
    double total = 0;
    for (var item in widget.cartItems) {
      total += (item['price'] ?? 0) * (item['qty'] ?? 1);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Checkout Details"),
        backgroundColor: Colors.black,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: pickupController,
              decoration: const InputDecoration(
                labelText: "Pickup Point",
                border: OutlineInputBorder(),
                hintText: "Enter pickup point",
              ),
              validator: (val) =>
                  val == null || val.isEmpty ? "Pickup point required" : null,
            ),
            const SizedBox(height: 24),
            const Text(
              "Order Items",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...widget.cartItems.map((item) {
              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection("products")
                    .doc(item["id"])
                    .get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Colors.deepOrange,
                        ),
                      ),
                    );
                  }

                  final productData =
                      snapshot.data!.data() as Map<String, dynamic>? ?? {};
                  List<String> sizes =
                      List<String>.from(productData['sizes'] ?? []);
                  List<String> colors = [];
                  if (productData['color'] != null) {
                    colors = productData['color']
                        .toString()
                        .split(',')
                        .map((c) => c.trim())
                        .where((c) => c.isNotEmpty)
                        .toList();
                  }

                  ImageProvider<Object> img;
                  try {
                    if (productData['images'] != null &&
                        (productData['images'] as List).isNotEmpty) {
                      img = MemoryImage(base64Decode(productData['images'][0]));
                    } else {
                      img = const AssetImage("assets/images/no_image.png");
                    }
                  } catch (_) {
                    img = const AssetImage("assets/images/no_image.png");
                  }

                  selectedSizes.putIfAbsent(item["id"], () => "");
                  selectedColors.putIfAbsent(item["id"], () => "");

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 25),
                      Row(
                        children: [
                          Image(
                            image: img,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              productData['name'] ?? "",
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (sizes.isNotEmpty)
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: "Select Size",
                            border: OutlineInputBorder(),
                          ),
                          value: selectedSizes[item['id']]!.isEmpty
                              ? null
                              : selectedSizes[item['id']],
                          validator: (val) => (sizes.isNotEmpty &&
                                  (val == null || val.isEmpty))
                              ? "Size required"
                              : null,
                          items: sizes
                              .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              selectedSizes[item['id']] = val ?? "";
                            });
                          },
                        ),
                      const SizedBox(height: 12),
                      if (colors.isNotEmpty)
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: "Select Color",
                            border: OutlineInputBorder(),
                          ),
                          value: selectedColors[item['id']]!.isEmpty
                              ? null
                              : selectedColors[item['id']],
                          validator: (val) => (colors.isNotEmpty &&
                                  (val == null || val.isEmpty))
                              ? "Color required"
                              : null,
                          items: colors
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              selectedColors[item['id']] = val ?? "";
                            });
                          },
                        ),
                      const Divider(height: 32),
                    ],
                  );
                },
              );
            }).toList(),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: Colors.deepOrange,
              ),
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  showReceiptModal();
                }
              },
              child: const Text(
                "Continue to Payment",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double calculateTotalFromProducts(List<Map<String, dynamic>> products) {
    double total = 0;
    for (var p in products) {
      total += (p['price'] ?? 0) * (p['qty'] ?? 1);
    }
    return total;
  }

  Future<List<Map<String, dynamic>>> fetchCartProducts() async {
    List<Map<String, dynamic>> products = [];
    for (var item in widget.cartItems) {
      final doc = await FirebaseFirestore.instance
          .collection("products")
          .doc(item["id"])
          .get();
      final data = doc.data() as Map<String, dynamic>? ?? {};
      products.add({...data, "id": doc.id, "qty": item['qty'] ?? 1});
    }
    return products;
  }

  void showReceiptModal() async {
    final products = await fetchCartProducts();
    double total = calculateTotalFromProducts(products);

    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Mingals Sneakers Shop",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    fontFamily: 'Courier',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "www.mingalssneakers.com",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'Courier', fontSize: 12),
                ),
                const Divider(thickness: 2),
                ...products.map((p) {
                  final size = selectedSizes[p['id']] ?? '-';
                  final color = selectedColors[p['id']] ?? '-';
                  final qty = p['qty'] ?? 1;
                  final price = p['price'] ?? 0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("${p['name']} x$qty",
                            style: const TextStyle(
                                fontFamily: 'Courier', fontSize: 14)),
                        Text("Size: $size | Color: $color",
                            style: const TextStyle(
                                fontFamily: 'Courier', fontSize: 12)),
                        Text("Ksh ${price * qty}",
                            style: const TextStyle(
                                fontFamily: 'Courier', fontSize: 12)),
                        const Divider(),
                      ],
                    ),
                  );
                }).toList(),
                Text(
                  "TOTAL: Ksh $total",
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontFamily: 'Courier',
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text("Pickup Point: ${pickupController.text.trim()}",
                    style: const TextStyle(
                        fontFamily: 'Courier', fontSize: 12)),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepOrange,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PaymentScreen(
                          cartItems: widget.cartItems,
                          selectedSizes: selectedSizes,
                          selectedColors: selectedColors,
                          pickupPoint: pickupController.text.trim(),
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    "Confirm & Pay",
                    style: TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
