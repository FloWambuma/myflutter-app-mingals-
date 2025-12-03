import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentScreen extends StatefulWidget {
  final List<Map<String, dynamic>> cartItems;
  final Map<String, String> selectedSizes;
  final Map<String, String> selectedColors;
  final String pickupPoint;

  const PaymentScreen({
    super.key,
    required this.cartItems,
    required this.selectedSizes,
    required this.selectedColors,
    required this.pickupPoint,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final FirebaseService service = FirebaseService();
  final TextEditingController phoneController = TextEditingController();
  bool processing = false;

  // Backend URL for STK push (fake or real)
  final String backendUrl = 'https://shelba-unrelieved-maxim.ngrok-free.dev/mpesa/stkpush';

  double get total {
    double sum = 0;
    for (var item in widget.cartItems) {
      sum += (item['price'] ?? 0) * (item['qty'] ?? 1);
    }
    return sum;
  }

  void _showSnack(String message, {bool success = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.deepOrange : Colors.red,
      ),
    );
  }

  Future<void> handlePayment() async {
    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      _showSnack("Enter phone number", success: false);
      return;
    }

    final user = service.auth.currentUser;
    if (user == null) {
      _showSnack("You must be logged in to place an order", success: false);
      return;
    }

    setState(() => processing = true);

    // Prepare items
    List<Map<String, dynamic>> items = widget.cartItems.map((p) {
      return {
        "productId": p["id"],
        "name": p["name"],
        "price": p["price"],
        "qty": p["qty"] ?? 1,
        "size": widget.selectedSizes[p["id"]] ?? "",
        "color": widget.selectedColors[p["id"]] ?? "",
      };
    }).toList();

    try {
      // Step 1: Create order in Firestore (Pending)
      final orderRef = await service.firestore.collection('orders').add({
        "userId": user.uid,
        "items": items,
        "totalPrice": total,
        "pickupPoint": widget.pickupPoint,
        "phoneNumber": phone,
        "date": DateTime.now(),
        "status": "Pending",
      });
      final orderId = orderRef.id;

      // Step 2: Trigger fake STK Push
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "phone": phone,
          "amount": total.toStringAsFixed(0),
          "orderId": orderId,
        }),
      );

      final body = jsonDecode(response.body);

      if (response.statusCode == 200) {
        _showSnack("✅ STK Push simulated! Payment recorded in Firestore.");

        // Step 3: Save order under user's accountOrders
        await service.firestore.collection('users').doc(user.uid).update({
          "accountOrders": FieldValue.arrayUnion([
            {
              "orderId": orderId,
              "items": items,
              "totalPrice": total,
              "pickupPoint": widget.pickupPoint,
              "phoneNumber": phone,
              "date": DateTime.now(),
              "status": "SUCCESS", // mark as successful for fake push
            }
          ])
        });

        // Step 4: Clear cart
        for (var item in items) {
          await service.removeFromCart(item["productId"] ?? item["id"]);
        }
      } else {
        _showSnack(
            "STK Push failed: ${body['errorMessage'] ?? body}", success: false);
      }

      phoneController.clear();
    } catch (e) {
      _showSnack("Payment failed: $e", success: false);
    } finally {
      setState(() => processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Payment"),
        backgroundColor: Colors.black,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Image.asset(
              "assets/images/mpesa.png",
              height: 100,
            ),
            const SizedBox(height: 24),
            Text(
              "Total Amount: Ksh ${total.toStringAsFixed(0)}",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: "Enter Phone Number",
                hintText: "2547XXXXXXXX",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: Colors.deepOrange,
              ),
              onPressed: processing ? null : handlePayment,
              child: processing
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text(
                      "Pay Now",
                      style: TextStyle(fontSize: 18),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
