const express = require("express");
const axios = require("axios");
require("dotenv").config();
const { db } = require("../firebase");
const router = express.Router();

// --- Load .env values ---
const consumerKey = process.env.CONSUMER_KEY;
const consumerSecret = process.env.CONSUMER_SECRET;
const shortCode = process.env.SHORT_CODE;
const passkey = process.env.PASSKEY;
const callbackURL = process.env.CALLBACK_URL;

// 🧩 Automatically switch between sandbox and production
const isProduction = process.env.NODE_ENV === "production";
const mpesaBaseURL = isProduction
  ? "https://api.safaricom.co.ke"
  : "https://sandbox.safaricom.co.ke";

// =====================
//  Generate OAuth Token
// =====================
const getAuthToken = async () => {
  const auth = Buffer.from(`${consumerKey}:${consumerSecret}`).toString("base64");
  try {
    const response = await axios.get(
      `${mpesaBaseURL}/oauth/v1/generate?grant_type=client_credentials`,
      { headers: { Authorization: `Basic ${auth}` } }
    );
    return response.data.access_token;
  } catch (err) {
    console.error("❌ Failed to get auth token:", err.response?.data || err.message);
    throw new Error("Failed to get auth token");
  }
};

// =====================
//  STK Push Request
// =====================
router.post("/stkpush", async (req, res) => {
  try {
    let { phone, amount, orderId } = req.body;

    if (!phone || !amount)
      return res.status(400).json({ error: "Phone and amount are required" });

    // Normalize phone number
    phone = phone.toString().trim();
    if (phone.startsWith("0")) phone = "254" + phone.substring(1);
    if (phone.startsWith("+")) phone = phone.substring(1);
    if (!phone.startsWith("254"))
      return res
        .status(400)
        .json({ error: "Invalid phone format. Use 2547XXXXXXXX" });

    // Get access token
    const token = await getAuthToken();

    // Generate timestamp & password
    const timestamp = new Date().toISOString().replace(/[-:TZ.]/g, "").slice(0, 14);
    const password = Buffer.from(shortCode + passkey + timestamp).toString("base64");

    // STK Push Payload
    const stkPushRequest = {
      BusinessShortCode: shortCode,
      Password: password,
      Timestamp: timestamp,
      TransactionType: "CustomerPayBillOnline",
      Amount: parseInt(amount),
      PartyA: phone,
      PartyB: shortCode,
      PhoneNumber: phone,
      CallBackURL: callbackURL,
      AccountReference: orderId || "Order",
      TransactionDesc: "Purchase from Mingals Sneakers Shop",
    };

    console.log("📤 Sending STK Push:", stkPushRequest);

    // Send STK Push Request
    const response = await axios.post(
      `${mpesaBaseURL}/mpesa/stkpush/v1/processrequest`,
      stkPushRequest,
      { headers: { Authorization: `Bearer ${token}` } }
    );

    console.log("✅ M-Pesa API Response:", response.data);

    const checkoutRequestID = response.data.CheckoutRequestID;

    // Save initial payment record
    await db.collection("payments").doc(checkoutRequestID).set({
      orderId: orderId || null,
      phone,
      amount,
      status: "PENDING",
      resultCode: null,
      mpesaReceipt: null,
      timestamp: new Date(),
      businessName: "Mingals Sneakers Shop",
      environment: isProduction ? "LIVE" : "SANDBOX",
    });

    res.json({
      message: `STK Push sent successfully in ${
        isProduction ? "LIVE" : "SANDBOX"
      } mode.`,
      response: response.data,
    });
  } catch (err) {
    console.error("❌ STK Push Error:", err.response?.data || err.message);
    res.status(500).json({
      error: err.response?.data?.errorMessage || err.message,
    });
  }
});

// =====================
//  Callback Endpoint
// =====================
router.post("/callback", async (req, res) => {
  console.log("📩 M-Pesa Callback:", JSON.stringify(req.body, null, 2));

  try {
    const callbackData = req.body.Body.stkCallback;
    const checkoutRequestID = callbackData.CheckoutRequestID;
    const resultCode = callbackData.ResultCode;

    // Extract metadata safely
    const items = callbackData.CallbackMetadata?.Item || [];

    const amount = items.find((i) => i.Name === "Amount")?.Value || null;
    const mpesaReceipt =
      items.find((i) => i.Name === "MpesaReceiptNumber")?.Value || null;
    const phone = items.find((i) => i.Name === "PhoneNumber")?.Value || null;

    // Fetch existing record to preserve orderId
    const existing = await db.collection("payments").doc(checkoutRequestID).get();
    const existingData = existing.data() || {};

    await db.collection("payments").doc(checkoutRequestID).set(
      {
        ...existingData, // keep original data

        // Only overwrite callback fields
        resultCode,
        status: resultCode === 0 ? "SUCCESS" : "FAILED",
        amount: amount || existingData.amount,
        phone: phone || existingData.phone,
        mpesaReceipt: mpesaReceipt || existingData.mpesaReceipt,
        callbackReceivedAt: new Date(),
      },
      { merge: true }
    );

    res.status(200).json({ message: "Callback received successfully" });
  } catch (err) {
    console.error("❌ Callback Error:", err);
    res.status(500).json({ error: err.message });
  }
});

module.exports = router;
